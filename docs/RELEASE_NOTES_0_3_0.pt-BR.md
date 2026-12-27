# AXION v0.3.0 — Notas da Release

[English](RELEASE_NOTES_0_3_0.md)

AXION v0.3.0 transforma a linguagem em uma plataforma **standalone completa 100% em `.ax`**, mantendo o núcleo numérico de alto desempenho (Cranelift AVX/FMA, reduções determinísticas e verificação formal Z3).

Pacote para Linux x86-64 GNU (glibc 2.35 ou posterior). Inclui a CLI `axion`, o servidor MCP `axion-mcp`, o gerenciador `axion-pkg`, o servidor `axion-lsp`, skill `axion-language`, exemplos e documentação.

## Novidades da v0.3.0
- **Tipos e builtins de aplicação:** `str`, `json`, `(list T)` e `(map T)` com builtins puros completos (`str_*`, `json_*`, `list_*`, `map_*`).
- **Controle de fluxo e módulos:** `(if cond (then ...) (else ...)?)`, `(while cond (inv ...)? ...)`, `(do expr)`, variável curinga repetível `(let _ void expr)` e `(import "...")`.
- **Aritmética e comparação estendidas:** divisão inteira `idiv`, desigualdade `ne`, igualdade `eq` e `select` para numéricos, `bool`, `str` e `json`.
- **Subtipagem algébrica de efeitos:** funções `(eff (io))` podem chamar funções `(eff (pure))` ou `(eff (io))`; chamadas inversas continuam rejeitadas com `E2001`.
- **I/O standalone (`(eff (io))`):** console (`print`, `println`, `read_line`), processo (`env_get`, `args_len`, `args_get`, `time_now_ms`), sistema de arquivos (`fs_*`), banco JSON persistente (`db_*`) e servidor HTTP/1.1 embutido (`http_new`, `http_route`, `http_listen`, `http_dispatch`).
- **Novos diagnósticos:** `E0005` (string não terminada), `E0006` (escape inválido), `E1014` (string esperada) e `E6002` (erro na resolução de imports).
- **MCP e Skills atualizados:** `axion-mcp` e `axion-language` agora instruem agentes a gerar 100% arquivos `.ax` sem pontes host.

## Instalação

Baixe o arquivo `.tar.gz` e seu `.sha256` desta release. Na pasta dos downloads:

```bash
sha256sum -c axion-*.tar.gz.sha256
tar -xzf axion-*.tar.gz
cd axion-0.3.0-x86_64-unknown-linux-gnu
./install.sh
export PATH="$HOME/.local/bin:$PATH"
```

Para usar Z3 na verificação formal, instale `z3` pelo gerenciador de pacotes da distribuição.

## Quickstart

```bash
axion --version
axion check "$HOME/.local/share/axion/0.3.0/examples/scalar_native.ax"
axion verify "$HOME/.local/share/axion/0.3.0/examples/event_rules.ax"
axion run app.ax
axion run "$HOME/.local/share/axion/0.3.0/examples/scalar_native.ax" recurrence 10 42
```

## Programar com IA

O `install.sh` instala a skill `axion-language` em Codex, Gemini/Antigravity e, quando presentes, Claude Code e Cursor. Configure o cliente de IA para iniciar `axion-mcp` via stdio usando o caminho absoluto retornado por `command -v axion-mcp`. Consulte `docs/AXION_MCP_GUIDE.md` para detalhes.
