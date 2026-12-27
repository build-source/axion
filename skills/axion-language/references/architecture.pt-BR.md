# Arquitetura AI-first com AXION (v0.3)

[English](architecture.md)

Defina contratos legíveis por máquinas antes de distribuir a implementação. Registre entradas, saídas, efeitos (`pure` vs. `io`), dimensões, permissões, limites numéricos e comportamento de falha. Nomeie funções por responsabilidade e mantenha dependências explícitas. Prefira poucos módulos `.ax` coesos e testes com casos normais, limites e entradas inválidas.

## Organização sugerida (100% `.ax`)

```text
projeto/
  axion.json        # opcional, para pacotes locais axion-pkg
  axion.lock        # opcional, gerado por axion-pkg lock
  src/
    rules.ax        # regras de domínio puras (verificáveis com Z3)
    handlers.ax     # handlers HTTP e validação JSON (eff (io))
    main.ax         # ponto de entrada, rotas HTTP e servidor (eff (io))
  tests/
    axion_app/
      app.test.ax   # testes automatizados 100% .ax (incluindo http_dispatch)
  README.md
```

Para uma aplicação simples ou script CLI, um único arquivo `main.ax` é suficiente. Para dividir responsabilidades entre arquivos, use `(import "rules.ax")` no topo do módulo `.ax` que depende das funções declaradas no arquivo importado.

## Pacotes locais (`axion-pkg`)

Quando o projeto tiver manifesto `axion.json`, ele declara `name`, `version`, `sources` e dependências locais com versão exata. O lock registra hashes BLAKE3. Funções no bundle compartilham um namespace e nomes duplicados são rejeitados.

```json
{
  "name": "eventos",
  "version": "0.3.0",
  "sources": ["src/rules.ax", "src/handlers.ax", "src/main.ax"],
  "dependencies": {}
}
```

Execute `axion-pkg lock .` e `axion-pkg check .`. Gere o bundle com `axion-pkg bundle . > bundle.ax` ou execute diretamente o módulo principal com `axion run src/main.ax`.

## Separação de efeitos e ausência de pontes host

AXION v0.3 é uma linguagem standalone completa: **não é necessário criar projetos host em Python, JavaScript, TypeScript, Go ou Rust** para strings, JSON, coleções, arquivos, persistência local ou HTTP/1.1.

Mantenha a arquitetura em duas camadas claras dentro do próprio AXION:
- **Núcleo puro (`(eff (pure))`):** regras de negócio, cálculos numéricos, kernels SIMD, manipulação de `str`/`json`/`list`/`map` e builders de resposta HTTP (`http_json`, `http_text`, `http_status`).
- **Camada de efeitos (`(eff (io))`):** console, argumentos de CLI, variáveis de ambiente, sistema de arquivos (`fs_*`), banco JSON persistente (`db_*`) e servidor/roteador HTTP (`http_new`, `http_route`, `http_listen`, `http_dispatch`).

Pela subtipagem algébrica de efeitos, funções `(eff (io))` podem chamar funções `(eff (pure))`, mas funções `(eff (pure))` nunca podem chamar funções `(eff (io))` (`E2001`).

Quando a integração nativa embutida com uma aplicação Rust/C existente for explicitamente solicitada, a CLI também gera objetos nativos com `axion build` seguindo a ABI documentada no `README.md`.

## Validação

1. Use `axion_check` (MCP) ou `axion check main.ax` para validar sintaxe, tipos, efeitos e assinaturas de handlers `http_route`.
2. Use `axion_verify` (MCP) ou `axion verify src/rules.ax` para provar contratos puros (`u64`/`i64`/`bool`, limites de memória, laços).
3. Use `axion test tests/axion_app` para testar toda a aplicação — incluindo fluxos CRUD completos em memória com `http_dispatch`.
4. Use `axion run src/main.ax` para executar a CLI ou subir o servidor HTTP/1.1 real.
