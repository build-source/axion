# AXION v0.3.0 — Release Notes

[Português (Brasil)](RELEASE_NOTES_0_3_0.pt-BR.md)

AXION v0.3.0 transforms the language into a **standalone complete 100% in `.ax`**, maintaining the high-performance numeric core (Cranelift AVX/FMA, deterministic reductions and formal verification Z3).

Linux x86-64 GNU Package (glibc 2.35 or later). Includes the CLI `axion`, the MCP server `axion-mcp`, the manager `axion-pkg`, the server `axion-lsp`, skill `axion-language`, examples and documentation.

## New features in v0.3.0
- **Application types and builtins:** `str`, `json`, `(list T)` and `(map T)` with complete pure builtins (`str_*`, `json_*`, `list_*`, `map_*`).
- **Flow control and modules:** `(if cond (then ...) (else ...)?)`, `(while cond (inv ...)? ...)`, `(do expr)`, repeatable wildcard variable `(let _ void expr)` and `(import "...")`.
- **Extended arithmetic and comparison:** integer division `idiv`, inequality `ne`, equality `eq` and `select` for numeric, `bool`, `str` and `json`.
- **Algebraic subtyping of effects:** functions `(eff (io))` can call functions `(eff (pure))` or `(eff (io))`; inverse calls continue to be rejected with `E2001`.
- **Standalone I/O (`(eff (io))`):** console (`print`, `println`, `read_line`), process (`env_get`, `args_len`, `args_get`, `time_now_ms`), file system (`fs_*`), persistent JSON database (`db_*`) and embedded HTTP/1.1 server (`http_new`, `http_route`, `http_listen`, `http_dispatch`).
- **New diagnostics:** `E0005` (unfinished string), `E0006` (invalid escape), `E1014` (expected string) and `E6002` (error in import resolution).
- **Updated MCP and Skills:** `axion-mcp` and `axion-language` now instruct agents to generate 100% `.ax` files without host bridges.

## Installation

Download the file `.tar.gz` and its `.sha256` from this release. In the downloads folder:

```bash
sha256sum -c axion-*.tar.gz.sha256
tar -xzf axion-*.tar.gz
cd axion-0.3.0-x86_64-unknown-linux-gnu
./install.sh
export PATH="$HOME/.local/bin:$PATH"
```

To use Z3 for formal verification, install `z3` via the package manager of the distribution.

## Quickstart

```bash
axion --version
axion check "$HOME/.local/share/axion/0.3.0/examples/scalar_native.ax"
axion verify "$HOME/.local/share/axion/0.3.0/examples/event_rules.ax"
axion run app.ax
axion run "$HOME/.local/share/axion/0.3.0/examples/scalar_native.ax" recurrence 10 42
```

## Program with AI

The `install.sh` installs the skill `axion-language` in Codex, Gemini/Antigravity and, when present, Claude Code and Cursor. Configure the AI client to start `axion-mcp` via stdio using the absolute path returned by `command -v axion-mcp`. See `docs/AXION_MCP_GUIDE.md` for details.
