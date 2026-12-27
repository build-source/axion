# Aplicações HTTP e CRUD 100% em AXION (v0.3)

[English](http-crud.md)

AXION v0.3 possui **servidor HTTP/1.1 embutido, JSON nativo, strings nativas, banco JSON persistente e controle de fluxo (`if`, `while`, `do`)**.

Ao receber um pedido para criar uma API ou CRUD HTTP em AXION:
- Escreva **100% da aplicação em arquivos `.ax`**.
- **NÃO** crie arquivos host, pontes ou wrappers em Python, JavaScript, TypeScript, Go ou Rust.
- Use `axion_check` (MCP) ou `axion check` para validar todos os módulos, `axion_verify` (Z3) para provar regras de domínio puras, `axion test` para testar os endpoints via `http_dispatch` e `axion run main.ax` para subir o servidor HTTP/1.1 real.

## Contrato dos Handlers HTTP

Toda função registrada com `(http_route router method pattern "handler")` deve:
1. Ter assinatura `(params (req json))` e retorno `(ret json)`.
2. Estar declarada no mesmo módulo (ou importada via `(import "...")` quando compilada pela CLI).
3. Ter todos os seus efeitos não-`pure` declarados na função que chama `http_route`.

O objeto `req` (`json`) contém os campos de requisição (`method`, `path`, `body`, `params`, `query`, `headers`). Use os builders puros `http_json(status, body)`, `http_text(status, body)` e `http_status(status)` para construir a resposta JSON padronizada.

## Exemplo Completo: CRUD de Eventos com 5 Endpoints (100% `.ax`)

| Método e rota | Handler | Responsabilidade |
| --- | --- | --- |
| `POST /events` | `create_event` | Valida JSON e horário (`start < end`), grava no DB e retorna `201` |
| `GET /events` | `list_events` | Lista todos os eventos persistidos e retorna `200` |
| `GET /events/{id}` | `get_event` | Busca um evento por `id` (`200` ou `404`) |
| `PUT /events/{id}` | `update_event` | Valida e atualiza evento existente (`200`, `400` ou `404`) |
| `DELETE /events/{id}` | `delete_event` | Remove evento existente (`200` ou `404`) |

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

## Testes de Integração em Memória com `http_dispatch`

`http_dispatch` permite testar toda a lógica de roteamento, validação, persistência e status HTTP diretamente em um teste `test_*` em `.ax`, sem precisar abrir sockets TCP.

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

## Boas Práticas

- **Separe regras puras:** mantenha invariantes como `event_time_valid` com `(eff (pure))` para permitir verificação formal Z3 (`axion_verify` / `axion verify`).
- **Valide antes de gravar:** cheque `json_valid`, campos obrigatórios e regras de domínio antes de chamar `db_insert` ou `db_update`.
- **Use códigos HTTP corretos:** `201` para criação, `200` para consulta/atualização/exclusão, `400` para JSON ou dados inválidos, `404` quando `db_has` retornar `false`.
- **Configure via ambiente:** use `env_get` para endereço (`AXION_ADDR`) e caminho do arquivo de banco (`AXION_DB_PATH`).
