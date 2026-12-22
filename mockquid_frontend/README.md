# Mockquid desktop app

Flutter desktop app (macOS, Linux, Windows) that embeds the Mockquid server and gives you a UI to:

- create projects, each with its own server and port,
- load an OpenAPI spec from a file, URL or raw text,
- browse routes and models, and edit per-route rules and model overrides,
- share a project's mock configuration through a git repository.

## Run from source

The server binaries are generated, not checked in. Build them once from the repository root (and again whenever server code changes):

```bash
./scripts/build_embedded_server.sh      # Windows: scripts\build_embedded_server.ps1
cd mockquid_frontend
flutter pub get
flutter run -d macos                    # or: linux, windows
```

## Build a release

```bash
flutter build macos     # build/macos/Build/Products/Release/Mockquid.app
flutter build linux     # build/linux/x64/release/bundle/
flutter build windows   # build\windows\x64\runner\Release\
```

Each platform has to be built on that OS. `scripts/build_local_macos.sh` and `scripts/build_local_windows.ps1` build the server and the app and create a zip archive.

macOS builds are signed ad-hoc ("Sign to Run Locally"). To distribute them, set your own team and identity in `macos/Runner/Configs/Signing-*.xcconfig` and notarize the app.

## Tests

```bash
flutter test
```

See [DOCUMENTATION.md](../DOCUMENTATION.md) for the architecture of the app.
