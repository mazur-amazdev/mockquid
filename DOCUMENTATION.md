# Mockquid — Developer Documentation

## Table of Contents

1. [Project Overview](#1-project-overview)
2. [Repository Structure](#2-repository-structure)
3. [Getting Started](#3-getting-started)
4. [Server — Architecture](#4-server--architecture)
   - 4.1 [Domain Layer](#41-domain-layer)
   - 4.2 [Application Layer](#42-application-layer)
   - 4.3 [Infrastructure Layer](#43-infrastructure-layer)
   - 4.4 [Transport Layer](#44-transport-layer)
5. [Server — Admin API Reference](#5-server--admin-api-reference)
6. [Server — Mock Response Lifecycle](#6-server--mock-response-lifecycle)
7. [Server — Rule Engine](#7-server--rule-engine)
8. [Server — Data Generator](#8-server--data-generator)
9. [Frontend — Architecture](#9-frontend--architecture)
   - 9.1 [Services](#91-services)
   - 9.2 [Models](#92-models)
   - 9.3 [UI](#93-ui)
10. [Frontend — Project Persistence](#10-frontend--project-persistence)
11. [Build & Deployment](#11-build--deployment)
12. [Testing](#12-testing)
13. [Extending Mockquid](#13-extending-mockquid)

---

## 1. Project Overview

Mockquid is a mock API server. Given an OpenAPI 3.x specification, it instantly serves deterministic, schema-driven HTTP mock responses with a configurable rule engine that supports delays, forced status codes, failure rates, field overrides, and more.

The project has two shippable components:

| Component | Technology | Purpose |
|---|---|---|
| **Mockquid Server** | Dart, Shelf | Headless HTTP server — load a spec, serve mocks |
| **Mockquid Frontend** | Flutter (desktop) | GUI that embeds the server and provides spec upload, route inspection, and rule editing |

---

## 2. Repository Structure

```
mockquid_server/             ← Dart server package
├── bin/
│   └── server.dart          ← Entry point
├── lib/
│   ├── mockquid_server.dart ← Public library exports
│   └── src/
│       ├── domain/          ← Core models and route matching
│       │   ├── models.dart
│       │   └── route_table.dart
│       ├── application/     ← Request handlers and use cases
│       │   ├── controller.dart
│       │   └── use_cases.dart
│       ├── infrastructure/  ← Parsing, generation, storage
│       │   ├── openapi_repository.dart
│       │   ├── data_generator.dart
│       │   ├── rules_repository.dart
│       │   ├── config_repository.dart
│       │   └── logger.dart
│       └── transport/       ← Shelf routing and HTTP helpers
│           ├── router.dart
│           ├── http.dart
│           └── bind_address.dart
├── test/
│   ├── server_test.dart
│   ├── mock_behavior_test.dart
│   └── bind_address_test.dart
├── scripts/
│   ├── build_embedded_server.sh   ← Compiles server for all platforms
│   └── build_embedded_server.ps1  ← Windows variant
├── Dockerfile
└── pubspec.yaml

mockquid_frontend/           ← Flutter desktop app
├── lib/
│   └── src/
│       ├── app.dart         ← Theme, start page
│       ├── services/
│       │   ├── embedded_server.dart
│       │   ├── server_manager.dart
│       │   ├── server_process.dart
│       │   ├── mockquid_api.dart
│       │   └── project_store.dart
│       ├── models/
│       │   ├── project.dart
│       │   ├── route_spec.dart
│       │   └── model_spec.dart
│       └── ui/
│           ├── dashboard_page.dart
│           ├── home_page.dart
│           ├── rule_editor_dialog.dart
│           └── model_override_dialog.dart
└── assets/
    └── server/
        ├── macos/mockquid_server
        ├── linux/mockquid_server
        └── windows/mockquid_server.exe
```

---

## 3. Getting Started

### Server (standalone)

```bash
# Run in development
dart run bin/server.dart

# Run on a custom port
PORT=9090 dart run bin/server.dart

# Listen on all interfaces (default is 127.0.0.1 only — the admin API has no auth)
HOST=0.0.0.0 dart run bin/server.dart

# Compile a native binary
mkdir -p build && dart compile exe bin/server.dart -o build/mockquid_server

# Run with Docker
docker build . -t mockquid_server
docker run -p 8080:8080 mockquid_server

# Run tests
dart test
dart test test/server_test.dart   # single file
```

### Frontend (desktop app)

The server binaries are not checked in, so build them first.

```bash
./scripts/build_embedded_server.sh   # Windows: scripts\build_embedded_server.ps1
cd mockquid_frontend
flutter pub get
flutter run -d macos     # or: linux, windows
flutter build macos
flutter build linux
flutter build windows
```

### Build server binaries for embedding into Flutter

```bash
./scripts/build_embedded_server.sh
# Outputs to mockquid_frontend/assets/server/{macos,linux,windows}/
```

---

## 4. Server — Architecture

The server follows Clean Architecture. Dependencies only flow inward: Transport → Application → Domain ← Infrastructure.

```
Transport (Shelf router, HTTP helpers)
    │
    ▼
Application (Controller, UseCases)
    │
    ▼
Domain (Models, RouteTable)
    ▲
    │
Infrastructure (Repositories, DataGenerator, Logger)
```

### 4.1 Domain Layer

**`lib/src/domain/models.dart`**

The domain layer is pure Dart — no I/O, no framework dependencies.

#### `OpenApiSpec`

Container for a fully parsed OpenAPI document.

| Field | Type | Description |
|---|---|---|
| `title` | `String` | Value from `info.title` |
| `version` | `String` | Value from `info.version` |
| `routes` | `List<RouteSpec>` | All parsed endpoints |
| `models` | `Map<String, SchemaSpec>` | Named component schemas (`#/components/schemas/*`) |

#### `RouteSpec`

Represents a single API endpoint.

| Field | Type | Description |
|---|---|---|
| `key` | `RouteKey` | Unique identifier (operationId, or `"METHOD /path"` fallback) |
| `method` | `String` | HTTP method in uppercase (`GET`, `POST`, …) |
| `pathTemplate` | `String` | URI template, e.g. `/users/{id}` |
| `pathParams` | `Map<String, SchemaSpec>` | Path parameter schemas |
| `queryParams` | `Map<String, SchemaSpec>` | Query parameter schemas |
| `requestBody` | `SchemaSpec?` | Request body schema |
| `responses` | `Map<int, SchemaSpec?>` | Response schemas keyed by HTTP status code; `null` for responses without a body (e.g. `204`) |

#### `SchemaSpec`

A recursive representation of a JSON Schema node.

| Field | Type | Description |
|---|---|---|
| `type` | `String` | `string`, `integer`, `number`, `boolean`, `array`, `object` (default) |
| `format` | `String?` | `uuid`, `date-time`, `email`, `uri`, `int32`, `int64`, … |
| `enumValues` | `List?` | Allowed values |
| `pattern` | `String?` | Regex constraint |
| `minLength` / `maxLength` | `int?` | String length bounds |
| `minimum` / `maximum` | `num?` | Numeric bounds |
| `minItems` / `maxItems` | `int?` | Array length bounds |
| `nullable` | `bool?` | Whether `null` is allowed (parsed, not used by the generator yet) |
| `requiredKeys` | `List<String>?` | Required property names (object type) |
| `properties` | `Map<String, SchemaSpec>?` | Named child schemas (object type) |
| `items` | `SchemaSpec?` | Item schema (array type) |
| `oneOf` / `anyOf` / `allOf` | `List<SchemaSpec>?` | Composition schemas |
| `name` | `String?` | Resolved schema name (used for override lookup) |
| `example` / `examples` | `dynamic` / `List?` | Example values (used to guide string generation) |

#### `MockRuleSet`

Controls how mock responses are generated and shaped.

| Field | Type | Description |
|---|---|---|
| `fixedDelay` | `Duration?` | Sleep before responding |
| `failureRate` | `double?` | 0.0–1.0 probability of returning the first declared error status (≥ 400) |
| `forceStatus` | `int?` | Always respond with this status code |
| `statusWeights` | `Map<int, double>?` | Weighted random status selection |
| `fixedBody` | `Map<String, dynamic>?` | Skip generation; always return this JSON object |
| `seedOverride` | `int?` | Force a specific RNG seed |

`MockRuleSet.merge(global, route, routeKey: …)` combines two rule sets; per-route values take precedence over global values.

#### `MockResponse`

Generated response container.

| Field | Type | Description |
|---|---|---|
| `status` | `int` | HTTP status code |
| `headers` | `Map<String, String>` | Response headers |
| `body` | `dynamic` | JSON-serializable response body |

---

**`lib/src/domain/route_table.dart`**

#### `RouteTable`

In-memory lookup of routes from an `OpenApiSpec`.

```dart
final table = RouteTable(spec.routes);
final match = table.match('GET', '/users/42');
// match.route      → RouteSpec for GET /users/{id}
// match.pathParams → {'id': '42'}
```

`match()` tries routes from most to least specific, so `/users/me` wins over `/users/{id}`. `_matchTemplate()` splits template and path on `/` and compares them segment by segment; `{paramName}` segments match any value and are captured. Returns `null` if no route matches.

`RouteMatch` holds the matching `RouteSpec` and the extracted `pathParams` map.

---

### 4.2 Application Layer

**`lib/src/application/controller.dart`**

#### `MockServerController`

The single handler wired into the Shelf router. It owns a `MockServerSession` (in-memory state) and references to all infrastructure dependencies.

**Constructor dependencies:**

```dart
MockServerController(
  specRepository: OpenApiSpecRepository(),
  rules: RuleRepositoryInMemory(),
  generator: DataGenerator(),
  logger: Logger(),
  configRepository: MockConfigRepository(), // optional
)
```

**`MockServerSession` (inner state)**

| Field | Type | Description |
|---|---|---|
| `spec` | `OpenApiSpec?` | Currently loaded spec |
| `routeTable` | `RouteTable` | Compiled route table (empty until a spec is loaded) |
| `running` | `bool` | Whether mock serving is active |
| `loadedAt` | `DateTime?` | When the spec was loaded |
| `modelOverrides` | `Map<String, Map>` | Per-model field overrides |

**`handleRequest(Request)`** — the catch-all handler:

1. Returns `503` if `session.running` is `false`.
2. Calls `routeTable.match()`. Returns `404` if no match.
3. Merges `rules.getGlobal()` with `rules.getRoute(key)`.
4. Applies `fixedDelay` via `Future.delayed`.
5. Builds a `RequestContext` from the request and the route match.
6. Calls `generator.generate()` to produce a `MockResponse`.
7. Returns the Shelf response.

---

**`lib/src/application/use_cases.dart`**

#### `BuildRouteTableUseCase`

Thin wrapper that constructs a `RouteTable` from an `OpenApiSpec`.

```dart
final useCase = BuildRouteTableUseCase();
final routeTable = useCase.execute(spec);
```

---

### 4.3 Infrastructure Layer

**`lib/src/infrastructure/openapi_repository.dart`**

#### `OpenApiSpecRepository`

Loads an OpenAPI 3.x document (YAML or JSON) from three sources and returns an `OpenApiSpec`.

```dart
final spec = await repo.load(
  source: 'url',    // 'url' | 'file' | 'raw'
  value: 'https://example.com/openapi.yaml',
  headers: {'Authorization': 'Bearer token'},
);
```

**Parsing pipeline:**

```
raw string
  → _parseYamlOrJson()    ← tries JSON, falls back to YAML
  → extract info.title, info.version
  → _parseComponentSchemas()  ← builds a ref lookup table
  → _parseRoutes()             ← iterates paths → methods
      → _parseParameters()     ← path + query params
      → _parseResponses()      ← status → schema
          → _parseSchema()     ← recursive, handles $ref, composition
```

**`_parseSchema()` details:**

- Resolves `$ref: '#/components/schemas/ModelName'` against the pre-built component map.
- Tracks a reference stack to cut off circular references (does not recurse infinitely).
- Handles `oneOf`, `anyOf`, `allOf` by recursively parsing each sub-schema.
- Reads these keywords: `type`, `title`, `format`, `enum`, `nullable`, `pattern`, `minLength`, `maxLength`, `minimum`, `maximum`, `minItems`, `maxItems`, `required`, `properties`, `items`, `example`, `examples`.
- Sets `schema.name` for later override lookup: the schema's `title` if it has one, otherwise the `$ref` component name.

---

**`lib/src/infrastructure/data_generator.dart`**

#### `DataGenerator`

Generates a `MockResponse` from a `RouteSpec` + `MockRuleSet`. See [§8](#8-server--data-generator) for full detail.

---

**`lib/src/infrastructure/rules_repository.dart`**

#### `RuleRepository` (abstract interface)

```dart
abstract class RuleRepository {
  MockRuleSet? getGlobal();
  MockRuleSet? getRoute(String routeKey);
  Map<String, dynamic>? getModelOverride(String modelName);

  void setGlobal(MockRuleSet rules);
  void setRoute(String routeKey, MockRuleSet rules);
  void setModelOverride(String modelName, Map<String, dynamic> values);
}
```

#### `RuleRepositoryInMemory`

Default in-memory implementation backed by a single `MockRuleSet` field, a `Map<String, MockRuleSet>` for routes, and a `Map<String, Map>` for model overrides. All operations are O(1).

---

**`lib/src/infrastructure/config_repository.dart`**

#### `MockConfig`

A serializable bundle of all rule state.

```json
{
  "globalRules": { "fixedDelayMs": 200 },
  "routeRules": {
    "getUser": { "forceStatus": 404 }
  },
  "modelOverrides": {
    "User": { "role": "admin" }
  }
}
```

#### `MockConfigRepository`

Loads a `MockConfig` from a URL, file, or raw JSON string. The controller calls this on `POST /__admin/config`.

---

**`lib/src/infrastructure/logger.dart`**

#### `Logger`

Minimal logging to standard streams.

```dart
logger.info('Server started on :8080');
logger.error('Failed to parse spec: ...');
```

`info` writes to `stdout`, `error` writes to `stderr`.

---

### 4.4 Transport Layer

**`lib/src/transport/router.dart`**

`buildRouter(controller)` creates the top-level Shelf `Router`:

- Mounts the admin sub-router from `buildAdminRouter()` at `/__admin`.
- Registers a catch-all `/<path|.*>` route that forwards every other request to `controller.handleRequest`.

`buildAdminRouter(controller)` maps all HTTP method + path combinations to the corresponding controller handler:

```
POST  /spec               → loadSpecHandler
POST  /config             → loadConfigHandler
GET   /routes             → routesHandler
GET   /models             → modelsHandler
GET   /state              → stateHandler
PUT   /rules/global       → setGlobalRulesHandler
PUT   /rules/route/:key   → setRouteRulesHandler
PUT   /models/:name/override → setModelOverrideHandler
POST  /server/start       → startHandler
POST  /server/stop        → stopHandler
POST  /server/reload      → reloadHandler
GET   /openapi.json       → openApiHandler
GET   /openapi.yaml       → openApiYamlHandler
GET   /openapi.admin.json → openApiAdminHandler
GET   /openapi.spec.json  → openApiSpecHandler
GET   /openapi.admin.yaml → openApiAdminYamlHandler
GET   /openapi.spec.yaml  → openApiSpecYamlHandler
GET   /docs               → docsHandler
GET   /docs/combined      → docsCombinedHandler
GET   /docs/admin         → docsAdminHandler
GET   /docs/spec          → docsSpecHandler
```

---

**`lib/src/transport/http.dart`**

| Symbol | Type | Description |
|---|---|---|
| `jsonContentType()` | Middleware | Adds `content-type: application/json` if not already set |
| `readJson(Request)` | Function | Reads and JSON-decodes request body; returns `{}` for an empty or non-object body, throws `FormatException` on invalid JSON |
| `badRequestOnFormatError()` | Middleware | Turns a `FormatException` in an admin handler into HTTP 400 |
| `rejectForeignRequests(loopbackOnly: …)` | Middleware | Answers admin requests from foreign origins or host names with HTTP 403 |
| `badRequest(message)` | Function | Returns HTTP 400 `{"error": message}` |
| `serverError(message)` | Function | Returns HTTP 500 `{"error": message}` |
| `RequestContext` | Class | Extracts `pathParams`, `queryParams`, `headers`, `body` from a Shelf `Request` + `RouteMatch` |

---

## 5. Server — Admin API Reference

All admin endpoints are under `/__admin/`. The server responds with JSON (`content-type: application/json`) unless otherwise noted.

The admin API has no authentication, but it rejects requests from web pages with `403`: a foreign `Origin` header is never accepted, and while the server is bound to loopback, neither is a `Host` other than `localhost` or a loopback address.

### Spec Management

#### `POST /__admin/spec`

Load an OpenAPI 3.x specification. Rebuilds the route table on success.

**Request body:**

```json
{
  "source": "url",
  "value": "https://example.com/openapi.yaml",
  "headers": {
    "Authorization": "Bearer token"
  }
}
```

`source` is one of:
- `"url"` — fetch from a remote URL (optional `headers`)
- `"file"` — read from a filesystem path
- `"raw"` — parse the YAML/JSON string in `value` directly

**Responses:**
- `200` — `{"status": "ok"}`
- `400` — missing fields or invalid spec
- `500` — file or URL could not be read, or unknown `source`

---

#### `POST /__admin/config`

Load a `MockConfig` (rules + overrides bundle). Rules and overrides that the config does not mention stay as they are.

**Request body:** same `{source, value, headers}` shape as `/spec`. The config itself must be JSON.

---

### Inspection

#### `GET /__admin/routes`

Returns all routes from the loaded spec.

**Response:**

```json
{
  "routes": [
    {
      "key": "getUser",
      "method": "GET",
      "pathTemplate": "/users/{id}",
      "pathParams": ["id"],
      "queryParams": [],
      "responses": [200, 404],
      "responseSchemas": { "200": { "type": "object", ... } }
    }
  ]
}
```

---

#### `GET /__admin/models`

Returns all named component schemas with current override values.

**Response:**

```json
{
  "models": [
    {
      "name": "User",
      "schema": { "type": "object", "properties": { ... } },
      "override": { "role": "admin" }
    }
  ]
}
```

---

#### `GET /__admin/state`

Returns server status.

**Response:**

```json
{
  "running": true,
  "loadedAt": "2024-01-15T10:30:00.000Z",
  "spec": {
    "title": "My API",
    "version": "1.0.0",
    "routeCount": 42
  }
}
```

---

### Rule Configuration

#### `PUT /__admin/rules/global`

Set the global `MockRuleSet` applied to all routes. Replaces the previous global rules; send `{}` to clear them.

**Request body:**

```json
{
  "fixedDelayMs": 300,
  "failureRate": 0.1,
  "forceStatus": null,
  "statusWeights": { "200": 0.8, "503": 0.2 },
  "fixedBody": null,
  "seedOverride": null
}
```

---

#### `PUT /__admin/rules/route/{routeKey}`

Set per-route rules. Overrides global rules for the specified route. `routeKey` is the `operationId` from the spec (or `"METHOD /path"`, URL-encoded, if the route has none). Replaces the previous rules of that route; send `{}` to clear them.

---

#### `PUT /__admin/models/{modelName}/override`

Override specific fields in all generated instances of a named schema component.

**Request body:**

```json
{
  "role": "admin",
  "verified": true
}
```

---

### Server Lifecycle

#### `POST /__admin/server/start`
Marks the server as accepting mock requests. No-op if already running.

#### `POST /__admin/server/stop`
Marks the server as stopped. All mock requests return `503` until restarted.

#### `POST /__admin/server/reload`
Rebuilds the route table from the spec in memory. It does not read the source again; to pick up changes in a spec file, `POST /__admin/spec` again. Rule and override changes apply immediately and need no reload.

---

### OpenAPI / Docs

| Endpoint | Description |
|---|---|
| `GET /__admin/openapi.json` | Combined spec (admin routes + loaded spec routes) |
| `GET /__admin/openapi.yaml` | Same as above in YAML |
| `GET /__admin/openapi.admin.json` | Admin routes only |
| `GET /__admin/openapi.spec.json` | Loaded spec routes only |
| `GET /__admin/openapi.admin.yaml`, `openapi.spec.yaml` | The two above in YAML |
| `GET /__admin/docs` | Index of documentation links |
| `GET /__admin/docs/combined` | Swagger UI for admin API and loaded spec |
| `GET /__admin/docs/admin` | Swagger UI for admin API |
| `GET /__admin/docs/spec` | Swagger UI for the loaded spec |

The Swagger UI pages load their scripts from unpkg.com, so they need internet access.

---

## 6. Server — Mock Response Lifecycle

```
Incoming request (any method + path)
        │
        ▼
MockServerController.handleRequest()
        │
        ├─ session.running == false? → 503
        │
        ├─ routeTable.match(method, path)
        │       │
        │       └─ null? → 404
        │
        ├─ Merge global rules + route rules (MockRuleSet.merge)
        │
        ├─ fixedDelay? → await Future.delayed(delay)
        │
        ├─ Build RequestContext from request + match.pathParams
        │
        ▼
DataGenerator.generate(route, rules, context, modelOverrides)
        │
        ├─ fixedBody set? → return it with the picked status
        │
        ├─ forceStatus, else _pickStatus(route, rules)
        │       ├─ statusWeights? → weighted random selection
        │       ├─ rng < failureRate? → first declared status ≥ 400
        │       └─ else: 200 → 201 → first available
        │
        ├─ Get SchemaSpec for chosen status
        │
        ├─ Derive seed from routeKey + pathParams hash
        │       └─ Same request → same seed → same data (status picks stay random)
        │
        ▼
DataGenerator._generate(schema, seed, depth, modelOverrides)
        │
        ├─ depth > 6? → null (recursion guard)
        ├─ schema.name in modelOverrides? → merge overrides
        ├─ oneOf / anyOf? → generate one variant
        ├─ enum? → rng.nextInt(values.length)
        ├─ type == 'object'? → merge allOf parts, recurse per property
        ├─ type == 'array'?  → generate 1–3 items
        ├─ type == 'string'? → format / pattern / example
        ├─ type == 'integer'? → bounded random int
        ├─ type == 'number'?  → bounded random double
        └─ type == 'boolean'? → random bool
        │
        ▼
MockResponse { status, headers, body }
        │
        ▼
HTTP Response to client
```

---

## 7. Server — Rule Engine

Rules are stored in `RuleRepository` and applied at request time. There are two levels:

- **Global rules** — apply to every mock request.
- **Route rules** — apply only to a specific route (identified by `routeKey`).

`MockRuleSet.merge(global, route)` produces the effective rule set. Any non-null field in `route` wins over `global`.

### Rule Fields

#### `fixedDelayMs` (int)

Delays the response by a fixed number of milliseconds. Useful for simulating slow APIs.

```json
{ "fixedDelayMs": 500 }
```

#### `failureRate` (double, 0.0–1.0)

Probability of returning an error response. On each request, a random float is drawn; if it is less than `failureRate`, the generator returns the first declared error status (≥ 400). Has no effect on routes that declare none.

```json
{ "failureRate": 0.15 }
```

#### `forceStatus` (int)

Always return this status code, regardless of what the spec defines. If the spec does not declare it, the body is generated from the first response that has a schema.

```json
{ "forceStatus": 404 }
```

#### `statusWeights` (Map\<int, double\>)

Weighted selection among status codes. Weights do not need to sum to 1.0; they are normalised internally.

```json
{
  "statusWeights": {
    "200": 0.7,
    "429": 0.2,
    "500": 0.1
  }
}
```

#### `fixedBody` (JSON object)

Skip schema-driven generation entirely. The given object is returned as the response body verbatim.

```json
{ "fixedBody": { "error": "not found" } }
```

#### `seedOverride` (int)

Pin the RNG seed, producing the same body on every call, whatever the path parameters are. Useful for snapshot testing.

```json
{ "seedOverride": 12345 }
```

### Model Overrides

Model overrides are stored separately (not inside `MockRuleSet`) and are keyed by schema component name. They are merged deeply into every generated object with that name.

```json
PUT /__admin/models/User/override
{ "role": "admin", "verified": true }
```

Every generated `User` has `role` and `verified` set to those values, whether it is the response itself, a nested property or an array item. If the schema has a `title`, use the title as the name.

---

## 8. Server — Data Generator

`DataGenerator` (`lib/src/infrastructure/data_generator.dart`) is the core of mock data production.

### Determinism

The seed is derived from the route key and the path parameter values. Two requests to `GET /users/42` will always produce identical responses. `GET /users/99` returns different but equally stable data. Query parameters, headers and the request body do not affect it.

Status codes picked by `failureRate` or `statusWeights` are random on every request.

Override the seed with `MockRuleSet.seedOverride` to pin output completely.

### String Generation

String generation follows a priority chain:

1. **`enum`** — randomly select one of the allowed values.
2. **`pattern`** — generate a string matching the pattern (see below).
3. **`example`** — generate a string of the same shape as the example, or return the example itself if it contains punctuation such as `.` (emails, URLs).
4. **`format`** — use a format-aware generator:
   - `uuid` → random v4-style UUID
   - `date-time` → ISO 8601 timestamp within the two years from 2024-01-01 UTC
   - `date` → date in the same range
   - `email` → `user123@example.com`
   - `uri` → `https://example.com/123`
5. **Fallback** — a lowercase alphanumeric string respecting `minLength`/`maxLength` (defaults: 3 and 12).

**Pattern generation** supports a small regex subset:
- Classes: `\d`, `\w`, `\s`, `.`
- Character sets and ranges: `[a-z]`, `[A-Z0-9]`
- Negated sets: `[^a-z]`
- Quantifiers: `{n}`, `{n,m}`, `{n,}`, `+`, `*`, `?` (open-ended ones add at most 7 repetitions)
- Literals, escaped punctuation such as `\.`, and the anchors `^` and `$`

Not supported: groups, alternation, lookarounds and escapes such as `\b` or `\D`. Such patterns fall back to the next step of the chain. `minLength`/`maxLength` are not applied to pattern results.

### Numeric Generation

- `integer` — random integer from `minimum` to `maximum`, both inclusive (defaults: `min=0`, `max=min+100`)
- `number` — `Random.nextDouble() * (max - min) + min` (defaults: `min=0`, `max=min+100`)

### Array Generation

Arrays produce between 1 and 3 items, adjusted to `minItems`/`maxItems` when those require more or fewer. Each item is generated independently by recursing into the `items` schema.

### Object Generation

All properties listed in `properties` are generated. `required` is noted but all properties are always included in mocks (the generator does not omit optional fields).

### Recursion Guard

`_generate()` tracks call depth. At depth > 6, it returns `null` and stops recursing. This prevents infinite loops from circular schema references (e.g. `Node.children: [Node]`).

---

## 9. Frontend — Architecture

The Flutter desktop app wraps the server binary and provides a project-oriented GUI. Each "project" stores a spec + port + rules, and each running project has its own server process.

```
┌─────────────────────────────────────┐
│            Flutter UI               │
│  DashboardPage → HomePage           │
│       ├─ Spec upload                │
│       ├─ Route list + rules editor  │
│       └─ Model list + overrides     │
└──────────┬──────────────────────────┘
           │ HTTP (localhost:port)
           ▼
┌──────────────────────────┐
│  ServerManager           │   manages N processes
│  EmbeddedServer          │   extracts binary from assets
│  MockquidApi             │   typed HTTP client
└──────────────────────────┘
           │ stdio / process
           ▼
┌──────────────────────────┐
│  mockquid_server binary  │   (embedded in Flutter assets)
└──────────────────────────┘
```

---

### 9.1 Services

#### `EmbeddedServer` (`services/embedded_server.dart`)

Extracts the platform-specific server binary from Flutter assets to a temporary directory at first use.

```dart
final binaryPath = await EmbeddedServer.extract();
```

- Reads the asset from `assets/server/{macos|linux|windows}/mockquid_server[.exe]`.
- Writes to a temp dir (prefix: `mockquid_server_`).
- Marks the file executable on macOS/Linux (`chmod +x`).
- Caches the path in a static field — subsequent calls are instant.

---

#### `ServerManager` (`services/server_manager.dart`)

Singleton that owns all running server processes. It saves process info to disk so the app can find servers left over from an earlier run.

```dart
final manager = ServerManager.instance;

// Start a server for a project
await manager.start(
  projectId: projectId,
  port: port,
  onStdout: (line) => ...,
  onStderr: (line) => ...,
  onExit: (code) => ...,
);

// Stop one
manager.stop(projectId);

// Stop all
manager.stopAll();
```

**Process persistence:**

Running process info (PID + port per project) is saved to `mockquid_running.json` in the [app-support directory](#10-frontend--project-persistence). `loadPersisted()` reads it on startup; `terminatePersisted()` stops leftover servers with `SIGTERM`, then `SIGKILL`. It only touches processes that are still a `mockquid_server`, in case the PID was reused. On Windows processes are ended directly.

**`RunningProcessInfo`** fields: `projectId`, `pid`, `port`.

---

#### `MockquidApi` (`services/mockquid_api.dart`)

Typed HTTP client. One instance per project, constructed with `baseUrl = "http://localhost:{port}"`.

| Method | Endpoint | Returns |
|---|---|---|
| `loadSpec(payload)` | `POST /__admin/spec` | `void` |
| `fetchRoutes()` | `GET /__admin/routes` | `List<RouteSpec>` |
| `fetchState()` | `GET /__admin/state` | `String` (raw JSON) |
| `fetchModels()` | `GET /__admin/models` | `List<ModelSpec>` |
| `updateRouteRules(key, payload)` | `PUT /__admin/rules/route/{key}` | `void` |
| `updateModelOverride(name, payload)` | `PUT /__admin/models/{name}/override` | `void` |

---

#### `ProjectStore` (`services/project_store.dart`)

Loads and saves the list of projects (and the active project ID) to `mockquid_projects.json` in the [app-support directory](#10-frontend--project-persistence).

```dart
final state = await ProjectStore().load();
await ProjectStore().save(state);
```

**`ProjectStoreState`** fields: `projects`, `activeProjectId`, `runningProjectIds`.

---

### 9.2 Models

#### `ProjectModel` (`models/project.dart`)

Serializable per-project configuration stored by `ProjectStore`.

| Field | Type | Description |
|---|---|---|
| `id` | `String` | UUID |
| `name` | `String` | Display name |
| `createdAt` | `String` | ISO 8601 |
| `port` | `String` | Server port |
| `specSource` | `String` | `"file"`, `"raw"`, `"url"` |
| `specValue` | `String` | Spec content, file path, or URL |
| `urlHeaders` | `Map<String, String>` | Headers for URL-based spec loading |
| `globalRules` | `Map<String, dynamic>` | Serialized `MockRuleSet` |
| `routeRules` | `Map<String, Map>` | Per-route rules (keyed by routeKey) |
| `modelOverrides` | `Map<String, Map>` | Per-model overrides |
| `configRepoPath` | `String` | Local git repository used for config sharing |
| `configRemoteUrl` | `String` | URL of its `origin` remote |

#### `RouteSpec` (`models/route_spec.dart`)

Frontend representation of a route.

| Field | Type |
|---|---|
| `key` | `String` |
| `method` | `String` |
| `pathTemplate` | `String` |
| `responses` | `List<dynamic>` (status codes) |
| `responseSchemas` | `Map<String, dynamic>` |

#### `ModelSpec` (`models/model_spec.dart`)

Frontend representation of a component schema.

| Field | Type |
|---|---|
| `name` | `String` |
| `schema` | `Map<String, dynamic>` |
| `overrideValues` | `Map<String, dynamic>` |

---

### 9.3 UI

#### `MockquidApp` (`app.dart`)

Sets up the `MaterialApp` with:
- **Color scheme:** Dark background (`#0B0F1A`), surface (`#141826`), primary blue (`#2F80FF`), accent teal (`#22E6D8`).
- **Typography:** Space Grotesk (via `google_fonts`).
- **Routing:** `StartPage` opens the `DashboardPage` (screenshot builds can jump to a specific page).

#### `DashboardPage` (`ui/dashboard_page.dart`)

The project list screen. Shows all saved projects with server status indicators (running/stopped). Provides controls for creating, deleting, and selecting projects. On startup it offers to stop servers left over from an earlier run.

#### `HomePage` (`ui/home_page.dart`)

The main editor for a selected project. Sections:

- **Port** — configure the port the server will listen on.
- **Spec upload** — choose source (file / raw / URL), paste or browse, add custom headers for URL sources.
- **Routes list** — filterable list of all routes from the loaded spec. Each row expands to show response schemas and a rule editor button.
- **Models list** — filterable list of named schemas with current overrides. Each row expands to show the full schema and an override editor button.
- **Config sharing** (app bar) — fetch, pull and push the project configuration through a git repository.

Server output is written to the debug console (`debugPrint`); the UI does not show it.

#### `RuleEditorDialog` (`ui/rule_editor_dialog.dart`)

Modal form for editing the rules of one route (delay, failure rate, force status, etc.). Global rules can only be set through the admin API.

#### `ModelOverrideDialog` (`ui/model_override_dialog.dart`)

Modal form for editing per-model field overrides. Allows setting arbitrary key-value pairs that will be merged into any generated instance of that schema.

---

## 10. Frontend — Project Persistence

All project data is stored as JSON in the user's app-support directory:

| File | Content |
|---|---|
| `mockquid_projects.json` | `ProjectStoreState` — all projects, active project, running project IDs |
| `mockquid_running.json` | `List<RunningProcessInfo>` — PIDs/ports of currently running servers |

**Paths by platform:**
- **macOS:** `~/Library/Application Support/mockquid.amazdev/`
- **Linux:** `~/.local/share/mockquid.amazdev/`
- **Windows:** `%APPDATA%\The Mockquid Authors\Mockquid\`

On app startup:
1. `ProjectStore.load()` reads saved projects.
2. `ServerManager.loadPersisted()` reads running process info.
3. If entries from an earlier run exist, the dashboard lists them and offers to stop those processes. The app does not reconnect to them.

---

## 11. Build & Deployment

### Server — Docker

The Dockerfile uses a two-stage build:

```
Stage 1 (dart:stable)
  → dart pub get
  → dart compile exe bin/server.dart → /app/bin/server   (AOT binary)

Stage 2 (scratch)
  → Copy Dart runtime libraries from /runtime/
  → Copy compiled binary
  → EXPOSE 8080
  → CMD ["/app/bin/server"]
```

The image contains only the Dart runtime files and the compiled server. Configure the port with the `PORT` environment variable. The image sets `HOST=0.0.0.0` so the published port is reachable; outside containers the server binds to `127.0.0.1` unless `HOST` says otherwise.

```bash
docker build . -t mockquid_server
docker run -p 9090:9090 -e PORT=9090 mockquid_server
```

### Embedding Server in Flutter

`scripts/build_embedded_server.sh` (macOS/Linux) and `scripts/build_embedded_server.ps1` (Windows) compile the server into the Flutter assets directory (`mockquid_frontend/assets/server/{macos,linux,windows}/`). The binaries are generated, not checked in.

Dart can only cross-compile to Linux, so each script builds a native binary for the current OS plus a Linux x64 binary. Platforms that cannot be built on the current machine get a small `MOCKQUID_PLACEHOLDER` file so Flutter can still bundle the assets; `EmbeddedServer.extract()` refuses to run a placeholder and the app shows an error. To ship a release for every platform, build on each OS (e.g. in a CI matrix).

Each binary is about 8 MB. `EmbeddedServer.extract()` picks the correct one at runtime based on the current platform.

**Important:** Run this script before `flutter build` whenever server code changes.

```bash
./scripts/build_embedded_server.sh && cd mockquid_frontend && flutter build macos
```

---

## 12. Testing

Server tests live in `test/`:

| File | What it covers |
|---|---|
| `server_test.dart` | Starts a real server process (`dart run bin/server.dart`) and checks spec loading, config loading and rules over HTTP |
| `mock_behavior_test.dart` | Calls the router in-process: route matching, schema composition, `204` responses, stable dates, invalid admin input, docs pages |
| `bind_address_test.dart` | `HOST` handling and the loopback default |

Frontend tests live in `mockquid_frontend/test/` and cover models, services and dialogs.

### Running Tests

```bash
dart test                          # all tests
dart test test/server_test.dart    # specific file
cd mockquid_frontend && flutter test
```

`server_test.dart` cleans up after itself by killing the spawned server process on `tearDown`.

---

## 13. Extending Mockquid

### Add a new admin endpoint

1. Add a handler method to `MockServerController` in `lib/src/application/controller.dart`.
2. Register the route in `buildAdminRouter()` in `lib/src/transport/router.dart`.
3. Add the corresponding method to `MockquidApi` in `mockquid_frontend/lib/src/services/mockquid_api.dart`.
4. Wire the new API call into the relevant UI widget.

### Add a new rule type

1. Add a field to `MockRuleSet` in `lib/src/domain/models.dart`.
2. Update `MockRuleSet.fromJson()` / `toJson()` and `merge()`.
3. Apply the rule inside `DataGenerator.generate()` or `MockServerController.handleRequest()` depending on where it fits.
4. Add a corresponding form field to `RuleEditorDialog` in the frontend.

### Add a new schema format

In `DataGenerator._stringValue()` (`lib/src/infrastructure/data_generator.dart`), add a new `case` to the `switch (schema.format)` block and return an appropriate generated string.

### Support a new platform in the frontend

1. Enable the platform in `mockquid_frontend/` via `flutter create --platforms=<platform> .`.
2. Add the server binary asset path to `pubspec.yaml` under `flutter.assets`.
3. Update `EmbeddedServer._assetPathForPlatform()` and `_fileNameForPlatform()` to handle the new platform.
4. Add a corresponding compile step to `scripts/build_embedded_server.sh`.
