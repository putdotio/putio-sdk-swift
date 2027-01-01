# Agent Guide

Public Swift SDK for the put.io API; its first-party consumer is
[putio-ios](https://github.com/putdotio/putio-ios). Read
[Contributing](./CONTRIBUTING.md) for the check lanes and the live environment.

## Boundaries

- The package is open source: keep first-party client identifiers, callback URLs,
  and token-scope details out of code, docs, and the example app, and use
  placeholders such as `<your-client-id>`.
- Live-test credentials can be passed via environment variables or an ignored
  `.env.local`; remove any local `.env` or `.env.local` before removing a
  worktree.
- Public `Sendable` conformances are API. Never add `@unchecked Sendable` to a
  type that is not thread-safe. Making the `open` class models `Sendable` breaks
  the API and needs a major release.

## Proof

- Docs only: `make markdown-check`; CI checks relative links and anchors, so
  check web links and commands yourself.
- Source: `make verify`, which also builds the example app.
- Platform-conditional code: `make verify` and `make verify-platforms`. Pull
  request CI runs on Linux only, so an Apple platform break otherwise surfaces
  only when someone releases, and blocks that release.
- Request or auth-flow behavior: the [example app](./Example/README.md) sign-in
  smoke in an iPhone simulator, and `make live-test` when real API behavior
  matters. The live account is shared and real; stay inside the
  [safety rules](./CONTRIBUTING.md#safety-rules).
