---
name: axion-language
description: Develop, organize, review, and test complete AXION v0.5 programs and applications, including CLIs, HTTP CRUD APIs, persistent JSON databases, numerical kernels, and Z3-verifiable rules. Use when the context already identifies AXION, even if the request does not mention .ax.
---

[Português (Brasil)](SKILL.pt-BR.md)

# AXION Development (v0.5)

AXION v0.5 is a standalone programming language with native strings (`str`), JSON (`json`), typed collections (`(list T)`, `(map T)`), control flow (`if`, `while`, `do`), modules through `import`, persistent JSON databases (`db_*`), file and console I/O (`fs_*`, `print`, `println`, `env_get`, `args_*`), an embedded HTTP/1.1 server (`http_new`, `http_route`, `http_listen`, `http_dispatch`), SIMD numerical kernels, and SMT verification with Z3.

## Application files

In an AXION project or conversation, implement the application in `.ax` files. The user does not need to specify the extension. Axios is an unrelated JavaScript HTTP library.

- Keep application logic, HTTP routes, validation, JSON persistence, and tests in `.ax` files.
- Use a single `.ax` file for small tasks and separate modules connected by `(import "path.ax")` when responsibilities warrant it.
- Create host-language wrappers or other configuration files only when the user explicitly requests an external integration or specific configuration, such as `axion.json` for packages.
- Respect an explicit request to use another language. Do not apply this skill to projects without AXION context.

## Architecture

Identify inputs, outputs, invariants, effects (`(eff (pure))` versus `(eff (io))`), and failure cases.

- Keep domain rules and numerical calculations in pure functions so Z3 can verify supported contracts.
- Keep I/O, JSON database access (`db_*`), console operations, and HTTP handlers in functions with `io` effects. Effect subtyping allows an `io` function to call a pure function.
- For multiple modules, consult [architecture](references/architecture.md).
- For complete HTTP APIs and CRUD applications, consult [HTTP and CRUD applications](references/http-crud.md).

## Implementation and validation

1. Inspect existing sources and configuration. Call `axion_spec` through MCP for the v0.5 grammar and guides. Read the [programming guide](references/language.md) and [full specification](references/specification.md) for syntax and semantics.
2. Write canonical forms with typed parameters, effects, and return types. Use `let` for intermediate steps (ANF), `(let _ void ...)` or `(do ...)` to sequence effects, and `(if cond (then ...) (else ...))` or `(while cond ...)` for control flow.
3. Send each complete module to `axion_check` with `{"code": "<AXION source>"}`. Fix structured diagnostics and repeat until `"ok": true`.
4. For pure domain rules and numerical kernels, use `axion_verify` with `{"code": "<source>", "logic": "QF_BV"}`. Inspect `ok`, diagnostics, and counterexamples. `QF_LIA` restricts multiplication and modulo. Do not claim a proof when Z3 is unavailable or the result is inconclusive.
5. Run the CLI when available.
   - `axion check main.ax` checks syntax and types.
   - `axion verify rules.ax` verifies supported pure rules with Z3.
   - `axion run main.ax` runs the application.
   - `axion test tests/axion_app` runs application tests, including HTTP tests via `http_dispatch`.
6. Report the delivered `.ax` files, commands actually run, and their results in the user's language.

Never invent syntax or builtins outside the official v0.5 specification.
