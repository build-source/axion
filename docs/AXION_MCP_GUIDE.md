# AXION MCP Server Guide (`axion-mcp`)

[Português (Brasil)](AXION_MCP_GUIDE.pt-BR.md)

The `axion-mcp` exposes the AXION v0.5 compiler via **Model Context Protocol (JSON-RPC 2.0 over stdio)** so that AI agents can consult the specification and validate complete applications in `.ax` before saving or committing.

## Available Tools
1. `axion_parse` — Receives `code` (string) and returns AST JSON + BLAKE3 hashes or structured diagnostics.
2. `axion_check` — Executes parsing **and** static verification (`axion-typeck`: scopes, fractional permissions, alignment, effects, algebraic subtyping and `http_route` routes).
3. `axion_verify` — Receives `code` and optional `logic` (`QF_BV` or `QF_LIA`), executes SMT verification and returns diagnostics and counterexamples. Requires `z3` in `PATH`.
4. `axion_spec` — Returns the EBNF LL(1) grammar v0.5 and the official builtins to guide code generation.

The result also contains `development_guidance`, `language_guide`, `architecture_guide` and `http_crud_guide`. To get the full specification, call `axion_spec` with `{"include_spec": true}`. The MCP tests check that the skill contains the same specification as `docs/AXION_SPEC.md` and that all Lisp code blocks in the guides pass `parse_module` and `check_module`.

## Messages
Each line of the input is a JSON-RPC message. A line that is not valid JSON receives the error `-32700`, and a line that is not an object receives `-32600`, both with `id` null. The server continues to accept the following messages. The text of the responses is JSON without indentation.

## Installation

Install the official release package and confirm that `axion-mcp` is in the PATH.

## Configuration in Gemini CLI / Antigravity (`~/.gemini/settings.json` or `.gemini/settings.json`)
```json
{
  "mcpServers": {
    "axion": {
      "command": "/home/usuario/.local/bin/axion-mcp",
      "args": []
    }
  }
}
```

## Configuration in Codex

After installing the package, register the executable in the terminal.

```bash
codex mcp add axion -- "$HOME/.local/bin/axion-mcp"
codex mcp list
```

It is also possible to add a section with the absolute path of the executable to `~/.codex/config.toml`.

```toml
[mcp_servers.axion]
command = "/home/usuario/.local/bin/axion-mcp"
```

## Configuration in the Cursor

In `.cursor/mcp.json`, replace the path with the result of `command -v axion-mcp`.

```json
{
  "mcpServers": {
    "axion": {
      "command": "/home/usuario/.local/bin/axion-mcp",
      "args": []
    }
  }
}
```

## Configuration in VS Code

In `.vscode/mcp.json`, use the absolute path of the executable.

```json
{
  "servers": {
    "axion": {
      "type": "stdio",
      "command": "/home/usuario/.local/bin/axion-mcp",
      "args": []
    }
  }
}
```

## First AI Program

1. Install the release and configure the server on the AI client.
2. Install Z3 and ensure that `z3` is in the `PATH` of the client to use `axion_verify`.
3. Restart or reload the client and check if the four AXION tools appear.
4. Ask the AI to create an application `.ax`, consult `axion_spec`, execute `axion_check`, and for pure rules, `axion_verify`.
5. Execute directly with `axion run main.ax` and test with `axion test`.

Example of request:

> Use AXION to create a CRUD HTTP for events with five endpoints and a persistent JSON database. Write 100% in files `.ax`, consult `axion_spec`, validate with `axion_check`, check the pure rules with `axion_verify`, and show how to run with `axion run`.

## Skill `axion-language`

The Linux package includes the skill `axion-language`. The skill `install.sh` installs automatically in:
- Codex: `${CODEX_HOME:-$HOME/.codex}/skills/axion-language`
- Gemini / Antigravity: `$HOME/.gemini/skills/axion-language`
- Claude Code (when `$HOME/.claude` exists): `$HOME/.claude/skills/axion-language`
- Cursor (when `$HOME/.cursor` exists): `$HOME/.cursor/skills/axion-language`

The skill explicitly states that AXION v0.5 is a complete standalone language and prohibits creating host bridges in Python/JS/TS/Go/Rust when the request is an application or HTTP CRUD in AXION.

```bash
axion --version
axion check "$HOME/.local/share/axion/0.5.0-beta.1/examples/scalar_native.ax"
axion run app.ax
axion test tests/axion_app
```
