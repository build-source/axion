# Contribuir com AXION

[English](CONTRIBUTING.md)

A comunidade pode relatar problemas, propor melhorias e enviar alterações aos materiais públicos. O proprietário mantém a decisão sobre a integração na branch `main`.

## Onde participar

- [Issues](https://github.com/build-source/axion/issues) são o local para relatar bugs, pedir funcionalidades e discutir propostas de linguagem. Procure uma issue existente antes de abrir outra.
- [Pull requests](https://github.com/build-source/axion/pulls) servem para propor alterações em documentação, exemplos `.ax`, biblioteca padrão, testes, benchmarks e skills. Use um fork e uma branch própria.
- Mudanças no compilador, runtime ou MCP são discutidas nas issues públicas. A implementação desses componentes é mantida no repositório privado do compilador. O proprietário avalia a proposta e pode implementá-la, solicitar detalhes ou encerrar a discussão.

## Relatar um problema

Informe a versão obtida com `axion --version`, o sistema operacional, o comando executado e o resultado esperado e observado. Inclua um exemplo `.ax` mínimo que reproduza o problema. Remova credenciais e dados pessoais antes de publicar logs.

## Propor uma mudança na linguagem

Abra uma issue antes de alterar a especificação. Descreva o problema, o comportamento proposto e um exemplo de código AXION. Indique possíveis efeitos sobre programas existentes, casos de borda e alternativas consideradas. A proposta pode exigir mudanças no compilador privado antes de ser disponibilizada em uma release.

## Enviar uma alteração pública

1. Faça um fork de [axion](https://github.com/build-source/axion) e clone seu fork.
2. Crie uma branch para a alteração, por exemplo `git switch -c docs/minha-melhoria`.
3. Faça a alteração e valide os arquivos aplicáveis com a release instalada. Use `axion check caminho/arquivo.ax` e `axion test tests/axion_app` quando pertinente.
4. Envie a branch ao seu fork e abra um pull request para `build-source/axion:main`. Vincule a issue relacionada e descreva como validar a mudança.
5. Aguarde a revisão do proprietário. Comentários e novas alterações podem ser feitos no próprio pull request.

Consulte a [especificação](docs/AXION_SPEC.pt-BR.md) e a [skill AXION](skills/axion-language/SKILL.pt-BR.md) para seguir a sintaxe e os recursos disponíveis. A branch `main` é protegida e recebe mudanças por pull request com revisão.

## Segurança

Para vulnerabilidades, consulte [SECURITY.md](SECURITY.pt-BR.md). Use o canal privado de segurança do repositório quando estiver disponível. Evite publicar detalhes exploráveis em issues públicas.
