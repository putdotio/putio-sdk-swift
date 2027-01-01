# Releasing

Agents release only when asked. To release everything since the last release, push a
release commit to `main`:

```sh
git switch main && git pull --ff-only
git commit --allow-empty -m "release: putio-sdk-swift"
git push origin main
```

A pull request whose squash title starts with `release:` does the same.
[CI](../.github/workflows/ci.yml) skips every other push. It uses
[Wax](../wax.json) to calculate the next version from Conventional Commits,
verifies that commit on Apple platforms and Linux, and publishes only if the
checks pass.

Swift Package Manager resolves the `v` tag on the tested commit. The tag replaces
the `VERSION` file. CI verifies GitHub’s signed release against that same commit.

If publication stops, preserve the original run and its plan artifacts.
After publication, rerun only failed jobs. If a tag exists without an immutable
release, stop and follow the [recovery guide](https://github.com/uinaf/.github#recover-a-workflow-release).
Never move the tag or recreate the draft.
