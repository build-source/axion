# HTTP Applications and CRUD 100% in AXION (v0.3)

[Português (Brasil)](http-crud.pt-BR.md)

AXION v0.3 has **built-in HTTP/1.1 server, native JSON, native strings, persistent JSON database and flow control (`if`, `while`, `do`)**.

When receiving a request to create an HTTP API or CRUD in AXION:
- Write **100% of the application in `.ax` files**.
- **DO NOT** create host files, bridges or wrappers in Python, JavaScript, TypeScript, Go or Rust.
- Use `axion_check` (MCP) or `axion check` to validate all modules, `axion_verify` (Z3) to prove pure domain rules, `axion test` to test the endpoints via `http_dispatch` and `axion run main.ax` to deploy the real HTTP/1.1 server.

## HTTP Handler Contracts

Every function registered with `(http_route router method pattern "handler")` must:
1. Have the signature `(params (req json))` and return `(ret json)`.
2. Be declared in the same module (or imported via `(import "...")` when compiled by the CLI).
3. Have all its non-`pure` effects declared in the function that calls `http_route`.

The object `req` (`json`) contains the request fields (`method`, `path`, `body`, `params`, `query`, `headers`). Use the pure builders `http_json(status, body)`, `http_text(status, body)` and `http_status(status)` to build the standardized JSON response.

## Complete Example: Event CRUD with 5 Endpoints (100% `.ax`)

| Method and route | Handler | Responsibility |
| --- | --- | --- |
| `POST /events` | `create_event` | Validate JSON and time (`start < end`), save to DB and return `201` |
| `GET /events` | `list_events` | List all persisted events and return `200` |
| `GET /events/{id}` | `get_event` | Search an event by `id` (`200` or `404`) |
| `PUT /events/{id}` | `update_event` | Validate and update existing event (`200`, `400` or `404`) |
| `DELETE /events/{id}` | `delete_event` | Remove existing event (`200` or `404`) |

```lisp
(fn event_time_valid
  (params (start u64) (end u64))
  (eff (pure))
  (ret bool)
  (body
    (return (lt start end))))

(fn err_response
  (params (status u64) (msg str))
  (eff (pure))
  (ret json)
  (body
    (let obj json (json_set (json_obj) "error" (json_from_str msg)))
    (return (http_json status obj))))

(fn validate_event
  (params (payload json))
  (eff (pure))
  (ret str)
  (body
    (if (not (json_has payload "title"))
      (then (return "missing title")))
    (let title str (str_trim (json_as_str (json_get payload "title"))))
    (if (eq (str_len title) 0)
      (then (return "empty title")))
    (if (or (not (json_has payload "start")) (not (json_has payload "end")))
      (then (return "missing start or end")))
    (let start u64 (json_as_u64 (json_get payload "start")))
    (let end u64 (json_as_u64 (json_get payload "end")))
    (if (not (event_time_valid start end))
      (then (return "end must be greater than start")))
    (return "")))

(fn db_path
  (params)
  (eff (io))
  (ret str)
  (body
    (return (env_get "AXION_DB_PATH" "events_db.json"))))

(fn create_event
  (params (req json))
  (eff (io))
  (ret json)
  (body
    (let raw str (json_as_str (json_get req "body")))
    (if (not (json_valid raw))
      (then (return (err_response 400 "invalid json"))))
    (let payload json (json_parse raw))
    (let verr str (validate_event payload))
    (if (ne verr "")
      (then (return (err_response 400 verr))))
    (let db str (db_open (db_path)))
    (let saved json (db_insert db "events" payload))
    (return (http_json 201 saved))))

(fn list_events
  (params (req json))
  (eff (io))
  (ret json)
  (body
    (let _ str (json_as_str (json_get req "path")))
    (let db str (db_open (db_path)))
    (let items json (db_list db "events"))
    (return (http_json 200 items))))

(fn get_event
  (params (req json))
  (eff (io))
  (ret json)
  (body
    (let id str (json_as_str (json_get (json_get req "params") "id")))
    (let db str (db_open (db_path)))
    (if (not (db_has db "events" id))
      (then (return (err_response 404 "event not found"))))
    (let item json (db_get db "events" id))
    (return (http_json 200 item))))

(fn update_event
  (params (req json))
  (eff (io))
  (ret json)
  (body
    (let id str (json_as_str (json_get (json_get req "params") "id")))
    (let db str (db_open (db_path)))
    (if (not (db_has db "events" id))
      (then (return (err_response 404 "event not found"))))
    (let raw str (json_as_str (json_get req "body")))
    (if (not (json_valid raw))
      (then (return (err_response 400 "invalid json"))))
    (let payload json (json_parse raw))
    (let verr str (validate_event payload))
    (if (ne verr "")
      (then (return (err_response 400 verr))))
    (let updated json (db_update db "events" id payload))
    (return (http_json 200 updated))))

(fn delete_event
  (params (req json))
  (eff (io))
  (ret json)
  (body
    (let id str (json_as_str (json_get (json_get req "params") "id")))
    (let db str (db_open (db_path)))
    (if (not (db_has db "events" id))
      (then (return (err_response 404 "event not found"))))
    (let _ bool (db_delete db "events" id))
    (let ok json (json_set (json_obj) "deleted" (json_from_bool true)))
    (return (http_json 200 ok))))

(fn build_router
  (params)
  (eff (io))
  (ret str)
  (body
    (let r str (http_new))
    (let _ void (http_route r "POST" "/events" "create_event"))
    (let _ void (http_route r "GET" "/events" "list_events"))
    (let _ void (http_route r "GET" "/events/{id}" "get_event"))
    (let _ void (http_route r "PUT" "/events/{id}" "update_event"))
    (let _ void (http_route r "DELETE" "/events/{id}" "delete_event"))
    (return r)))

(fn main
  (params)
  (eff (io))
  (ret void)
  (body
    (let addr str (env_get "AXION_ADDR" "127.0.0.1:8080"))
    (let r str (build_router))
    (do (println (str_concat "Listening on http://" addr)))
    (do (http_listen r addr))))
```

## Integration Tests in Memory with `http_dispatch`

`http_dispatch` allows testing the entire routing, validation, persistence and HTTP status logic directly in a test `test_*` in `.ax`, without needing to open TCP sockets.

```lisp
(fn ping
  (params (req json))
  (eff (pure))
  (ret json)
  (body
    (let path str (json_as_str (json_get req "path")))
    (let res json (json_set (json_obj) "path" (json_from_str path)))
    (return (http_json 200 res))))

(fn test_ping_route
  (params)
  (eff (io))
  (ret bool)
  (body
    (let r str (http_new))
    (do (http_route r "GET" "/ping" "ping"))
    (let resp json (http_dispatch r "GET" "/ping" ""))
    (let status u64 (json_as_u64 (json_get resp "status")))
    (return (eq status 200))))
```

## Best Practices

- **Separate pure rules:** keep invariants as `event_time_valid` with `(eff (pure))` to allow formal verification with Z3 (`axion_verify` / `axion verify`).
- **Validate before saving:** check `json_valid`, required fields and domain rules before calling `db_insert` or `db_update`.
- **Use correct HTTP codes:** `201` for creation, `200` for query/update/deletion, `400` for invalid JSON or data, `404` when `db_has` returns `false`.
- **Configure via environment:** use `env_get` for address (`AXION_ADDR`) and file path of the database (`AXION_DB_PATH`).
