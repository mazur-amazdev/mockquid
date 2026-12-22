# Contributing to Mockquid

Thanks for your interest! Bug reports, feature ideas and pull requests are welcome.

## Getting started

```bash
# Server
dart pub get
dart test

# Desktop app (needs the embedded server binaries first)
./scripts/build_embedded_server.sh
cd mockquid_frontend
flutter pub get
flutter test
flutter run
```

## Pull requests

- Keep changes focused; one topic per pull request.
- Add or update tests for behavior changes.
- Run `dart format .`, `dart analyze lib bin test` and `dart test` (server) and `flutter test` (frontend) before opening a PR.
- New admin API endpoints go into `lib/src/application/controller.dart` and `lib/src/transport/router.dart`, with a matching client method in `mockquid_frontend/lib/src/services/mockquid_api.dart`.

## Reporting security issues

Please don't open public issues for vulnerabilities — see [SECURITY.md](SECURITY.md).

## Reporting bugs

Please include the OpenAPI snippet (or a minimal spec) that triggers the problem, the request you sent, and what you expected to happen.

By contributing you agree that your contributions are licensed under the [MIT License](LICENSE).
