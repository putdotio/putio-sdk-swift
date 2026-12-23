# Releasing

Merging to `main` publishes via [semantic-release](../.releaserc.json) using
Conventional Commits; the commit type decides the version bump. To recover a tag
without its GitHub Release, dispatch [CI](../.github/workflows/ci.yml) with
`recover_version`.

Keep the `release` Environment's deployment policy restricted to `main`. It is
the secret boundary for the `putio-ci` app key; the workflow guard is only
defense in depth.
