---
name: axion-language
description: Desenvolve, organiza, revisa e testa programas e aplicações completas em AXION v0.5 (CLIs, APIs HTTP CRUD, banco JSON persistente, kernels numéricos e regras verificáveis com Z3). Use também em pedidos de funcionalidades sem menção a .ax quando o contexto já for AXION.
---

[English](SKILL.md)

# Desenvolvimento AXION (v0.5)

**AXION v0.5 é uma linguagem de programação standalone completa.** Ela possui strings nativas (`str`), JSON nativo (`json`), coleções tipadas (`(list T)`, `(map T)`), controle de fluxo (`if`, `while`, `do`), módulos via `import`, banco JSON persistente (`db_*`), I/O de arquivos e console (`fs_*`, `print`, `println`, `env_get`, `args_*`) e servidor HTTP/1.1 embutido (`http_new`, `http_route`, `http_listen`, `http_dispatch`), além de kernels numéricos de alto desempenho com SIMD e verificação formal SMT (Z3).

Em um projeto ou conversa AXION, implemente **100% da aplicação em arquivos `.ax`**. O usuário não precisa pedir a extensão `.ax`. Axios é uma biblioteca HTTP de JavaScript distinta e não tem relação com AXION.

## Regra Obrigatória: Somente `.ax`

- **NÃO crie arquivos host, pontes ou wrappers em Python, JavaScript, TypeScript, Go ou Rust** quando o pedido for criar uma aplicação, CLI, API ou CRUD HTTP em AXION.
- Escreva **100% da lógica, rotas HTTP, validação, persistência JSON e testes em arquivos `.ax`**.
- Use um único arquivo `.ax` para tarefas pequenas e vários arquivos `.ax` conectados por `(import "caminho.ax")` quando a organização justificar.
- Só crie arquivos de outra extensão quando o usuário solicitar explicitamente uma integração externa com outra linguagem ou configuração específica (como `axion.json` para pacotes).
- Preserve outra linguagem apenas se o usuário pedi-la explicitamente para aquela tarefa. Não aplique esta skill a projetos sem contexto AXION.

## Arquitetura

Identifique entradas, saídas, invariantes, efeitos (`(eff (pure))` vs. `(eff (io))`) e falhas.
- Mantenha regras de domínio e cálculos numéricos em funções `(eff (pure))`, fáceis de provar com Z3 (`axion_verify`).
- Mantenha I/O, banco JSON (`db_*`), console e handlers HTTP em funções `(eff (io))`. Pela subtipagem algébrica de efeitos, funções `(eff (io))` podem chamar funções `(eff (pure))`.
- Para vários módulos, consulte [arquitetura](references/architecture.pt-BR.md).
- Para APIs HTTP e CRUD completos em `.ax`, consulte [aplicações HTTP e CRUD](references/http-crud.pt-BR.md).

## Implementação e validação

1. Examine os fontes e a configuração existentes. Consulte `axion_spec` no MCP para obter a gramática v0.5 e os guias. Antes de gerar código, leia [guia de programação](references/language.pt-BR.md) e consulte [especificação completa](references/specification.md) para detalhes de sintaxe e semântica.
2. Escreva formas canônicas com parâmetros, efeitos e retorno tipados. Use `let` para passos intermediários (ANF), `(let _ void ...)` ou `(do ...)` para sequenciar efeitos e `(if cond (then ...) (else ...))` / `(while cond ...)` para controle de fluxo.
3. Envie cada módulo completo a `axion_check` com `{"code": "<fonte AXION>"}`. Corrija todos os diagnósticos estruturados e repita a checagem até retornar `"ok": true`.
4. Para funções de regras de domínio e kernels numéricos puros, use `axion_verify` com `{"code": "<fonte>", "logic": "QF_BV"}`. Examine `ok`, diagnósticos e contraexemplos. `QF_LIA` tem restrições de multiplicação e módulo. Sem Z3 ou com resposta inconclusiva, não declare prova concluída.
5. Execute diretamente com a CLI v0.5:
   - `axion check main.ax` — valida sintaxe e tipos.
   - `axion verify rules.ax` — verifica regras puras com Z3.
   - `axion run main.ax` — executa a aplicação `.ax` (incluindo servidor HTTP, DB JSON e CLI).
   - `axion test tests/axion_app` — executa a suíte de testes `.ax` (incluindo testes HTTP via `http_dispatch`).
6. Informe os arquivos `.ax` entregues, os comandos de execução/teste realizados e o resultado real.

Nunca invente sintaxe ou builtins fora da especificação oficial v0.5.
