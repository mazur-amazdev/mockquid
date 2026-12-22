# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Repository Overview

Mockquid is a mock API server. It has two main components:

1. **Mockquid Server** (`/`) – A Dart Shelf-based HTTP server that loads an OpenAPI 3.x spec and serves deterministic mock responses with a configurable rule engine.
2. **Mockquid Frontend** (`/mockquid_frontend/`) – A Flutter desktop app that embeds the server binary, manages its lifecycle, and provides a UI for spec upload, route inspection, and rule configuration.

Before running or building the frontend, generate the embedded server binaries with `./scripts/build_embedded_server.sh` (they are not checked in).

## Commands

### Server (Dart)

```bash
# Run
dart run bin/server.dart

# Run tests
dart test

# Run a single test file
dart test test/server_test.dart

# Compile native binary
mkdir -p build && dart compile exe bin/server.dart -o build/mockquid_server

# Build for all platforms + embed into Flutter assets
./scripts/build_embedded_server.sh
```

### Frontend (Flutter)

```bash
cd mockquid_frontend

# Install dependencies
flutter pub get

# Run on desktop
flutter run

# Build
flutter build macos
flutter build linux
flutter build windows
```

### Docker (server only)

```bash
docker build . -t mockquid_server
docker run -p 8080:8080 mockquid_server
```

## Server Architecture

The server follows Clean Architecture with four layers:

- **Domain** (`lib/src/domain/`) — Core models (`OpenApiSpec`, `RouteSpec`, `SchemaSpec`, `MockRuleSet`, `RouteKey`) and route matching engine (`RouteTable`).
- **Application** (`lib/src/application/`) — `controller.dart` handles all admin and catch-all request routing; `use_cases.dart` holds business logic like `BuildRouteTableUseCase`.
- **Infrastructure** (`lib/src/infrastructure/`) — `openapi_repository.dart` parses YAML/JSON specs; `data_generator.dart` generates mock responses; `rules_repository.dart` stores in-memory global/per-route rules.
- **Transport** (`lib/src/transport/`) — `router.dart` wires up the Shelf router; `http.dart` provides middleware and request/response helpers.

### Request Flow

1. `POST /__admin/spec` → `OpenApiSpecRepository` parses spec → `BuildRouteTableUseCase` builds `RouteTable`
2. Incoming mock request → `RouteTable.match()` extracts path params → `DataGenerator` generates JSON using schema + seeded RNG → `MockRuleSet` applies delays/status overrides/failure rates → response returned

### Admin API

All admin routes are under `/__admin/`:
- `POST /spec` — Load OpenAPI spec (URL, file path, or raw YAML/JSON body)
- `GET /routes`, `GET /models`, `GET /state` — Inspect server state
- `PUT /rules/global`, `PUT /rules/route/{routeKey}` — Configure mock rules
- `PUT /models/{modelName}/override` — Override model field values
- `GET /openapi.{json|yaml}`, `GET /docs` — Spec/docs retrieval
- `POST /server/start|stop|reload` — Server lifecycle control

### Key Behaviors

- **Deterministic mock data**: `DataGenerator` uses seeded randomization (route key + path params hash) so the same request always returns the same data.
- **Rule composition**: `MockRuleSet.merge()` combines global rules with per-route overrides; per-route takes precedence.
- **Recursion guard**: `DataGenerator` enforces a depth limit of 6 to handle circular schema references.
- **All state is in-memory**: No persistence layer; restarting the server clears all loaded specs and rules.

## Frontend Architecture

The frontend embeds platform-specific server binaries as Flutter assets and extracts them at runtime:

- `services/embedded_server.dart` — Extracts the correct binary for the current platform from assets; caches the path to avoid re-extraction.
- `services/server_manager.dart` — Manages the server process lifecycle; persists running process info (PID/port) to a JSON file in the app-support directory so the UI can offer to stop leftover servers after a restart.
- `services/server_process.dart` — Handles process I/O.
- `services/mockquid_api.dart` — Typed HTTP client for all admin API endpoints.

To add new admin API functionality: update `controller.dart` + `router.dart` on the server side, then add the corresponding method in `mockquid_api.dart` on the frontend.
