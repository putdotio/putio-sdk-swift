# Contributing

## Setup

Requires Xcode 26 or newer (Swift 6.2) on macOS, or Swift 6.2+ on Linux for
`make verify-linux`, plus Node from [`.node-version`](./.node-version) for the
Markdown check. The [example app](./Example/README.md) links the package from
this checkout.

## Validation

```bash
make verify               # the gate: format, audits, tests, coverage, example build
make verify-platforms     # tvOS and watchOS simulators
make verify-linux         # Linux build and tests
make verify-concurrency   # strict-concurrency consumer proof only
make format               # fix Swift formatting findings
make markdown-format      # fix Markdown formatting findings
make markdown-check       # Markdown format only
```

The [Makefile](./Makefile) lists what each target runs.

## Offline API tests

Install [putemu](https://github.com/putdotio/putio-emulator)
(`brew install putdotio/tap/putemu`), then run `make putemu-test` with Python 3
on `PATH`. The [Makefile](./Makefile) checks the minimum in
[.putemu-version](./.putemu-version). It starts a disposable server on loopback
and needs no account.
It checks account info, token validation, public shares, Trash restore, pagination,
search results and invalid cursors. It runs separately from `make verify`.

## Live Environment

`make live-test` runs `PutioSDKLiveTests` against a real put.io test account.
It is opt-in and outside `make verify`.

Pass credentials through the environment or copy [.env.example](./.env.example)
to the gitignored `.env.local`, then run `make live-test`.

### Safety Rules

The live account is shared and real.

Allowed in `make live-test`:

- read-only account and transfer probes
- reversible playback-resume mutations with cleanup
- disposable file and trash flows with cleanup

Excluded:

- destructive account mutations
- trash emptying
- any mutation without cleanup

## Pull Requests

Complete the [PR template](./.github/pull_request_template.md) checklists before
opening a PR: run `make verify` (plus `make live-test` or the example app smoke
when behavior or auth changes), document public API changes, and keep boundary
models typed with actionable error guidance.
