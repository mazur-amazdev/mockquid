<div align="center">

<img src="mockquid_brand_assets/mockquid_icon_256.png" alt="Mockquid logo" width="120" />

# Mockquid

**Mock APIs. Instantly.**

Turn any OpenAPI 3.x spec into a running mock server — with realistic, deterministic data<br/>
and a rule engine for delays, errors and edge cases.

[![CI](../../actions/workflows/ci.yml/badge.svg)](../../actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-2F80FF.svg)](LICENSE)
[![Dart](https://img.shields.io/badge/Dart-3.10+-22E6D8.svg?logo=dart&logoColor=white)](https://dart.dev)
[![Flutter](https://img.shields.io/badge/Flutter-desktop-22E6D8.svg?logo=flutter&logoColor=white)](https://flutter.dev)
![Platforms](https://img.shields.io/badge/platforms-macOS%20%7C%20Linux%20%7C%20Windows-141826.svg)

[Quick start](#-quick-start) · [Rules](#-shape-every-response) · [Desktop app](#-desktop-app) · [Admin API](#-admin-api) · [Docs](DOCUMENTATION.md)

<br/>

<img src="docs/screenshots/home_routes_models.png" alt="Mockquid desktop app showing routes and models" width="820" />

</div>

---

## Why Mockquid?

Your frontend is ready, but the backend isn't. Or it is, but you can't make it return a `500`, a slow response or that one weird edge case on demand. Mockquid reads the spec you already have and gives you a server that behaves the way you need — in seconds, with no code.

|   |   |
|---|---|
| ⚡ **Zero setup** | Point it at a spec (file, URL or raw YAML/JSON) and every route is live. |
| 🎯 **Deterministic data** | The same request always returns the same response. Tests and screenshots stay stable. |
| 🧩 **Schema-aware** | Understands `$ref`, `allOf` / `oneOf` / `anyOf`, enums, formats, patterns and examples. |
| 🎛️ **Rule engine** | Delays, forced status codes, failure rates, weighted responses, fixed bodies — globally or per route. |
| ✏️ **Model overrides** | Pin the fields you care about (`"name": "Ada Lovelace"`) and let Mockquid fill in the rest. |
| 🖥️ **Desktop app** | A native app for macOS, Linux and Windows with the server built in. |
| 🐳 **Headless too** | One small Dart binary or Docker image for CI and shared environments. |
| 🔒 **Local by default** | Listens on `127.0.0.1` unless you explicitly open it up. |

## 🚀 Quick start

You need the [Dart SDK](https://dart.dev/get-dart) 3.10.7 or newer. No Dart? Use [Docker](#-docker).

```bash
git clone https://github.com/mazur-amazdev/mockquid.git && cd mockquid
dart pub get
dart run bin/server.dart          # listens on 127.0.0.1:8080 (set PORT / HOST to change)
```

Save a spec as `api.yaml`:

<details>
<summary><b>api.yaml</b> (click to expand)</summary>

```yaml
openapi: 3.0.3
info: { title: Demo API, version: 1.0.0 }
paths:
  /users/{id}:
    get:
      operationId: getUser
      responses:
        "200":
          description: A user
          content:
            application/json:
              schema: { $ref: "#/components/schemas/User" }
        "404":
          description: Not found
          content:
            application/json:
              schema:
                type: object
                properties: { error: { type: string, enum: [not_found] } }
components:
  schemas:
    User:
      type: object
      properties:
        id:        { type: string, format: uuid }
        name:      { type: string }
        email:     { type: string, format: email }
        role:      { type: string, enum: [admin, member] }
        createdAt: { type: string, format: date-time }
```

</details>

Load it and call your new API:

```bash
curl -X POST localhost:8080/__admin/spec \
  -H 'content-type: application/json' \
  -d "{\"source\": \"file\", \"value\": \"$PWD/api.yaml\"}"

curl localhost:8080/users/42
```

```json
{
  "id": "b6127e22-91ee-4289-900f-246379b131bb",
  "name": "7va4u",
  "email": "user568@example.com",
  "role": "member",
  "createdAt": "2025-01-04T05:10:54.000Z"
}
```

Call it again and you get exactly the same user. Ask for `/users/43` and you get a different one.

> [!TIP]
> `source` can also be `url` (with optional `headers`) or `raw` (the spec as a string).

## 🎛️ Shape every response

**Make the data look real** — override fields of a model, everything else stays generated:

```bash
curl -X PUT localhost:8080/__admin/models/User/override \
  -d '{"name": "Ada Lovelace", "role": "admin"}'
```

```json
{ "id": "b6127e22-…", "name": "Ada Lovelace", "email": "user568@example.com", "role": "admin", … }
```

**Test your loading states** — add latency to one route:

```bash
curl -X PUT localhost:8080/__admin/rules/route/getUser -d '{"fixedDelayMs": 300}'
```

**Test your error handling** — force a status, or let a share of requests fail:

```bash
curl -X PUT localhost:8080/__admin/rules/route/getUser -d '{"forceStatus": 404}'
# → 404 {"error": "not_found"}

curl -X PUT localhost:8080/__admin/rules/route/getUser -d '{"failureRate": 0.5}'
# → 404 404 200 404 200 …
```

Routes are addressed by their `operationId`. Routes without one use `METHOD /path`, URL-encoded (`GET%20%2Fusers%2F%7Bid%7D`). `GET /__admin/routes` lists every key.

Each `PUT` replaces the previous rules of that route; send `{}` to clear them. Use `PUT /__admin/rules/global` to apply rules to every route; per-route rules win.

<details>
<summary><b>All rule options</b></summary>

| Field | Type | Effect |
|---|---|---|
| `fixedDelayMs` | integer | Wait this long before responding |
| `failureRate` | 0 – 1 | Share of requests that return the first declared error status (≥ 400) |
| `forceStatus` | integer | Always respond with this status |
| `statusWeights` | `{"200": 0.9, "500": 0.1}` | Pick the status randomly by weight |
| `fixedBody` | object | Return this body instead of generated data |
| `seedOverride` | integer | Use a fixed seed for data generation |

Rules can also be loaded in one go from a config file via `POST /__admin/config` — handy for checking a scenario into your repo.

</details>

## 🖥️ Desktop app

Prefer clicking over curling? The desktop app manages projects, runs the server for you and lets you edit rules and overrides visually.

<table>
  <tr>
    <td><img src="docs/screenshots/dashboard.png" alt="Project dashboard" /></td>
    <td><img src="docs/screenshots/route_rules_dialog.png" alt="Route rules editor" /></td>
  </tr>
  <tr>
    <td align="center"><sub>Projects with independent servers and ports</sub></td>
    <td align="center"><sub>Per-route rules</sub></td>
  </tr>
  <tr>
    <td><img src="docs/screenshots/model_override_dialog.png" alt="Model override editor" /></td>
    <td><img src="docs/screenshots/home_routes_models.png" alt="Routes and models" /></td>
  </tr>
  <tr>
    <td align="center"><sub>Model overrides generated from your schema</sub></td>
    <td align="center"><sub>Browse and filter routes and models</sub></td>
  </tr>
</table>

Build and run it from source. You need the [Flutter SDK](https://docs.flutter.dev/get-started/install) (with Dart 3.10.7 or newer) set up for desktop development:

```bash
./scripts/build_embedded_server.sh    # Windows: scripts\build_embedded_server.ps1
cd mockquid_frontend
flutter pub get
flutter run -d macos                  # or: linux, windows
```

## 🐳 Docker

```bash
docker build . -t mockquid
docker run -p 8080:8080 mockquid
```

The image sets `HOST=0.0.0.0` so the published port is reachable. The container cannot see your local files, so load specs with `url` or `raw`, or mount them (`-v "$PWD:/specs"`) and load `/specs/api.yaml`.

> [!WARNING]
> The admin API has no authentication and can read local files and fetch URLs when loading specs. That's why Mockquid only listens on `127.0.0.1` by default. Only set `HOST=0.0.0.0` (or publish the Docker port) on networks you trust.

## 📚 Admin API

Everything lives under `/__admin/`. Interactive Swagger docs are served at **`/__admin/docs`**.

| Method | Path | Purpose |
|---|---|---|
| `POST` | `/spec` | Load an OpenAPI spec (`file`, `url` or `raw`) |
| `POST` | `/config` | Load rules and model overrides from a config file |
| `GET` | `/routes` · `/models` · `/state` | Inspect what's loaded |
| `PUT` | `/rules/global` | Rules for every route |
| `PUT` | `/rules/route/{routeKey}` | Rules for one route |
| `PUT` | `/models/{modelName}/override` | Pin fields of a model |
| `POST` | `/server/start` · `/stop` · `/reload` | Pause, resume or rebuild routes |
| `GET` | `/openapi.json` · `/openapi.yaml` | Export the combined spec |

The full reference is in [DOCUMENTATION.md](DOCUMENTATION.md).

## 🏗️ How it works

```mermaid
flowchart LR
    Spec[OpenAPI spec] -->|POST /__admin/spec| Parser
    Parser --> Routes[Route table]
    Req[Your app] -->|GET /users/42| Routes
    Routes --> Rules[Rule engine]
    Rules --> Gen[Data generator<br/>seeded by route + params]
    Gen -->|JSON| Req
```

The server is a small [Shelf](https://pub.dev/packages/shelf) app with a clean domain / application / infrastructure / transport split. See [architecture.md](architecture.md) for a tour.

## 🤝 Contributing

Issues and pull requests are very welcome. Have a spec that Mockquid mocks badly? That's a great bug report.

```bash
dart test                               # server
cd mockquid_frontend && flutter test    # desktop app
```

Read [CONTRIBUTING.md](CONTRIBUTING.md) to get started.

## 📄 License

[MIT](LICENSE) — free for personal and commercial use.
