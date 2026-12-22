# Security policy

## Reporting a vulnerability

Please **do not** report security issues in public issues or pull requests.

Use GitHub's [private vulnerability reporting](../../security/advisories/new) instead ("Security" tab → "Report a vulnerability"). Include what you found, how to reproduce it and what impact you expect. You'll get an answer as soon as possible; this is a volunteer project, so please allow some time.

## Scope and threat model

Mockquid is a development tool. Its admin API (`/__admin/*`) has **no authentication** by design and can read local files and fetch URLs when loading a spec or config. Mockquid therefore listens on `127.0.0.1` by default, and the admin API rejects requests from foreign web origins and, while bound to loopback, foreign host names (DNS rebinding).

Running it with `HOST=0.0.0.0` or publishing the Docker port makes the admin API reachable for everyone on that network — only do this on networks you trust. Reports about the unauthenticated admin API on an intentionally exposed server are expected behavior; issues that let a remote attacker reach or abuse it while it is bound to loopback are in scope.
