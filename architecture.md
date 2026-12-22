# Mockquid Architecture

The project is split into two independent but tightly coupled components:

## 1. Mockquid Server (Dart)
- **Framework**: Shelf + shelf_router
- **Core responsibilities**:
  * Load an OpenAPI 3.x spec (YAML/JSON) via `OpenApiSpecRepository`.
  * Build a route table (`RouteTable`) from the spec.
  * Serve mock responses using `DataGenerator` and apply `MockRuleSet` rules.
  * Expose an admin API (`/__admin/*`) for configuration and introspection.
- **Key modules**:
  * `controller.dart` – request handlers for admin and catch‑all routes.
  * `openapi_repository.dart` – YAML/JSON parsing into domain models.
  * `rules_repository.dart` – in‑memory storage of global/route rules.
  * `router.dart` – builds the Shelf router with admin and catch‑all routes.

## 2. Mockquid Frontend (Flutter)
- **Platform**: Flutter desktop (Linux, macOS, Windows)
- **Core responsibilities**:
  * Start the server binary as a background process (`server_manager.dart`).
  * Provide UI for uploading specs, viewing routes/models, and editing rules.
  * Consume the server’s admin API via `mockquid_api.dart`.
- **Key modules**:
  * `services/embedded_server.dart` – extracts the server binary from the app assets.
  * `services/server_manager.dart` – starts and stops one server process per project.
  * `services/mockquid_api.dart` – typed HTTP client for admin endpoints.
  * UI widgets in `ui/` – dashboard, rule editor, etc.

## Interaction Flow
1. The frontend starts the server binary.
2. User uploads an OpenAPI spec via `/__admin/spec`.
3. The server parses the spec, builds routes, and stores them in memory.
4. Subsequent requests to any path are matched against the route table and served with mock data.
5. Admin endpoints allow runtime configuration of rules, model overrides, and server state.

## Extensibility
- **Adding new admin endpoints**: Update `controller.dart` and routing in `router.dart`.
- **Extending rule logic**: Modify `MockRuleSet` or add new rule types.
- **UI enhancements**: Create new Flutter widgets following the existing pattern.
