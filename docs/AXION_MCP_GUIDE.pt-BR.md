# Guia do Servidor MCP da Linguagem AXION (`axion-mcp`)

[English](AXION_MCP_GUIDE.md)

O `axion-mcp` expõe o compilador AXION v0.5 via **Model Context Protocol (JSON-RPC 2.0 sobre stdio)** para que agentes de IA consultem a especificação e validem aplicações completas em `.ax` antes mesmo de salvar ou commitar.

## Tools Disponíveis
1. `axion_parse` — Recebe `code` (string) e retorna AST JSON + hashes BLAKE3 ou diagnóstico estruturado.
2. `axion_check` — Executa parse **e** verificação estática (`axion-typeck`: escopos, permissões fracionárias, alinhamento, efeitos, subtipagem algébrica e rotas `http_route`).
3. `axion_verify` — Recebe `code` e `logic` opcional (`QF_BV` ou `QF_LIA`), executa a verificação SMT e retorna diagnósticos e contraexemplos. Requer `z3` no `PATH`.
4. `axion_spec` — Retorna a gramática EBNF LL(1) v0.5 e os builtins oficiais para guiar a geração de código.

O resultado também contém `development_guidance`, `language_guide`, `architecture_guide` e `http_crud_guide`. Para obter a especificação completa, chame `axion_spec` com `{"include_spec": true}`. Os testes do MCP conferem se a cópia incluída na skill corresponde a `docs/AXION_SPEC.md` e se **todos** os exemplos ```` ```lisp ```` dos guias passam em `parse_module` e `check_module`.

## Mensagens
Cada linha da entrada é uma mensagem JSON-RPC. Uma linha que não é JSON válido recebe o erro `-32700`, e uma que não é um objeto recebe `-32600`, ambos com `id` nulo. O servidor continua atendendo as mensagens seguintes. O texto das respostas é JSON sem indentação.

## Instalação

Instale o pacote oficial da release e confirme que `axion-mcp` está no PATH.

## Configuração no Gemini CLI / Antigravity (`~/.gemini/settings.json` ou `.gemini/settings.json`)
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

## Configuração no Codex

Após instalar o pacote, registre o executável no terminal.

```bash
codex mcp add axion -- "$HOME/.local/bin/axion-mcp"
codex mcp list
```

Também é possível adicionar ao `~/.codex/config.toml` uma seção com o caminho absoluto do executável.

```toml
[mcp_servers.axion]
command = "/home/usuario/.local/bin/axion-mcp"
```

## Configuração no Cursor

Em `.cursor/mcp.json`, substitua o caminho pelo resultado de `command -v axion-mcp`.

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

## Configuração no VS Code

Em `.vscode/mcp.json`, use o caminho absoluto do executável.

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

## Primeiro programa com IA

1. Instale a release e configure o servidor no cliente de IA.
2. Instale Z3 e garanta que `z3` esteja no `PATH` do cliente para usar `axion_verify`.
3. Reinicie ou recarregue o cliente e confira se as quatro ferramentas AXION aparecem.
4. Peça à IA para criar uma aplicação `.ax`, consultar `axion_spec`, executar `axion_check` e, para regras puras, `axion_verify`.
5. Execute diretamente com `axion run main.ax` e teste com `axion test`.

Exemplo de pedido:

> Use AXION para criar um CRUD HTTP de eventos com cinco endpoints e banco JSON persistente. Escreva 100% em arquivos `.ax`, consulte `axion_spec`, valide com `axion_check`, verifique as regras puras com `axion_verify` e mostre como rodar com `axion run`.

## Skill `axion-language`

O pacote Linux inclui a skill `axion-language`. O `install.sh` instala a skill automaticamente em:
- Codex: `${CODEX_HOME:-$HOME/.codex}/skills/axion-language`
- Gemini / Antigravity: `$HOME/.gemini/skills/axion-language`
- Claude Code (quando `$HOME/.claude` existe): `$HOME/.claude/skills/axion-language`
- Cursor (quando `$HOME/.cursor` existe): `$HOME/.cursor/skills/axion-language`

A skill deixa explícito que AXION v0.5 é uma linguagem standalone completa e proíbe criar pontes host em Python/JS/TS/Go/Rust quando o pedido for uma aplicação ou CRUD HTTP em AXION.

```bash
axion --version
axion check "$HOME/.local/share/axion/0.5.0-beta.1/examples/scalar_native.ax"
axion run app.ax
axion test tests/axion_app
```
