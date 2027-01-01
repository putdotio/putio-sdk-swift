.PHONY: verify verify-linux format markdown-format markdown-check verify-concurrency verify-spm verify-platforms coverage-check sendable-audit transport-isolation-check simulator-destination-check live-test print-simulator-destination clean

# package.json pins oxfmt so Renovate can bump it; needs Node on PATH.
OXFMT = npx --yes oxfmt@$(shell node -p "require('./package.json').devDependencies.oxfmt")
SWIFT_FORMAT_PATHS = Package.swift PutioSDK Tests Example/PutioSDK Example/Tests scripts

# IsolatedConformances is an error here, not in Package.swift: Xcode 26 passes a
# manifest treatWarning to consumers next to -suppress-warnings and fails their build.
verify:
	swift format lint --strict --recursive --parallel $(SWIFT_FORMAT_PATHS)
	$(OXFMT) --check '**/*.md'
	./scripts/check-sendable-audit.sh
	./scripts/check-transport-isolation.sh
	./scripts/check-platform-simulator-destination.sh
	swift test --enable-code-coverage --filter PutioSDKTests --filter PutioSDKStrictConcurrencyTests
	./scripts/check-spm-coverage.sh 90
	swift build -Xswiftc -Werror -Xswiftc IsolatedConformances
	@destination="$$(./scripts/xcode-iphone-simulator-destination.sh --project Example/PutioSDK.xcodeproj --scheme PutioSDK-Example 2>/dev/null || true)"; \
	if [ -n "$$destination" ]; then \
		echo "Using Xcode iPhone simulator destination: $$destination"; \
		xcodebuild -project Example/PutioSDK.xcodeproj -scheme PutioSDK-Example -configuration Debug -destination "$$destination" build CODE_SIGNING_ALLOWED=NO; \
	else \
		echo "No Xcode-advertised iPhone simulator destination at the Package.swift iOS minimum. Falling back to a generic iOS Simulator destination."; \
		xcodebuild -project Example/PutioSDK.xcodeproj -scheme PutioSDK-Example -destination "generic/platform=iOS Simulator" -configuration Debug build CODE_SIGNING_ALLOWED=NO; \
	fi

# Focused lane for the strict-concurrency consumer proof only. `verify` above already
# runs this same filter together with PutioSDKTests in one combined `swift test`
# invocation, so use this target for a quicker concurrency-only check during iteration.
verify-concurrency:
	swift test --filter PutioSDKStrictConcurrencyTests

format:
	swift format --in-place --recursive --parallel $(SWIFT_FORMAT_PATHS)

markdown-format:
	$(OXFMT) '**/*.md'

markdown-check:
	$(OXFMT) --check '**/*.md'

verify-spm:
	swift build

verify-linux:
	swift build --build-tests
	swift test --skip-build --filter PutioSDKTests --filter PutioSDKStrictConcurrencyTests

# tvOS and watchOS unit-test runs (each builds the library for its platform first).
verify-platforms:
	@set -e; for platform in tvOS watchOS; do \
		destination="$$(swift ./scripts/platform-simulator-destination.swift $$platform)"; \
		echo "Testing PutioSDK on the newest $$platform simulator ($$destination)"; \
		xcodebuild -scheme PutioSDK -only-testing:PutioSDKTests -destination "$$destination" test CODE_SIGNING_ALLOWED=NO; \
	done

coverage-check:
	./scripts/check-spm-coverage.sh 90

sendable-audit:
	./scripts/check-sendable-audit.sh

transport-isolation-check:
	./scripts/check-transport-isolation.sh

simulator-destination-check:
	./scripts/check-platform-simulator-destination.sh

.PHONY: putemu-test
putemu-test:
	@min="$$(tr -d '[:space:]' < .putemu-version)"; \
	[ -n "$$min" ] || { echo ".putemu-version is empty" >&2; exit 1; }; \
	output="$$(putemu --version 2>&1)" || { echo "putemu $$min or newer required: $${output:-putemu not found}" >&2; exit 1; }; \
	version="$${output#putemu }"; \
	if [ "$$output" = "$$version" ] || ! awk -v min="$$min" -v found="$$version" 'BEGIN { if (found !~ /^[0-9]+\.[0-9]+\.[0-9]+$$/) exit 1; split(min, m, "."); split(found, v, "."); exit !(v[1]+0 > m[1]+0 || (v[1]+0 == m[1]+0 && (v[2]+0 > m[2]+0 || (v[2]+0 == m[2]+0 && v[3]+0 >= m[3]+0)))) }'; then \
		echo "putemu $$min or newer required; found $${output:-nothing}" >&2; exit 1; \
	fi
	python3 scripts/putemu-test.py

live-test:
	swift test --filter 'PutioSDKLiveTests/'

print-simulator-destination:
	@./scripts/xcode-iphone-simulator-destination.sh --project Example/PutioSDK.xcodeproj --scheme PutioSDK-Example

clean:
	rm -rf .build Package.resolved
