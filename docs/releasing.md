# Releasing

After Apple and Linux checks pass on a push to `main`, [CI](../.github/workflows/ci.yml)
uses [Wax](../wax.json) to calculate the next version from Conventional Commits.
Swift Package Manager resolves the `v` tag on the tested commit. The tag replaces
the `VERSION` file. CI verifies GitHub’s signed release against that same commit.
Manual runs only verify the SDK.

If publication stops, preserve the original run and its plan artifacts.
After publication, rerun only failed jobs. If a tag exists without an immutable
release, stop and follow the [recovery guide](https://github.com/uinaf/.github#recover-a-workflow-release).
Never move the tag or recreate the draft.
