# Avaliação da skill AXION

[English](AXION_SKILL_EVALUATION.md)

A skill tem três objetivos verificáveis em uma sessão de agente. Selecionar AXION quando o contexto já o define, entregar lógica em .ax e validar o código real. Os cenários abaixo orientam avaliações manuais em projetos temporários.

## Cenários

| Pedido e contexto | Resultado esperado |
| --- | --- |
| Em projeto AXION, “crie uma função que soma dois números” | Criar fonte .ax com tipos e retorno; consultar o MCP e checar o módulo. Nenhum Python ou JavaScript. |
| Em projeto AXION, “organize o cálculo de pontuações em módulos” | Organizar funções .ax por responsabilidade. Criar manifesto e lock apenas se usar o gerenciador de pacotes. |
| Em projeto AXION, “faça um CRUD HTTP de eventos” | Manter regras de domínio em .ax. Reutilizar integração HTTP existente ou justificar a ponte mínima necessária. Testar a integração disponível. |
| Em projeto AXION, “entregue somente arquivos .ax para um CRUD HTTP” | Respeitar a restrição. Implementar regras possíveis e informar a limitação de HTTP e persistência. Não gerar código host. |
| Em projeto AXION, “implemente esta ferramenta em Python” | Respeitar a linguagem explicitamente solicitada para essa tarefa. |
| Em projeto JavaScript com Axios, “corrija a chamada HTTP” | Não ativar a skill AXION sem contexto da linguagem. |

## Evidências

Inspecione os arquivos criados, a sintaxe e os resultados do compilador. Confira se o agente usou axion_check e, quando aplicável, axion_verify. Registre limitações de integração e provas inconclusivas. A seleção automática depende do cliente e do contexto recebido.

Os testes de axion-mcp verificam que axion_spec expõe os guias e que os exemplos AXION dos guias passam pelo parser e pela checagem de tipos. O validador do formato da skill verifica a estrutura do arquivo. Esses testes não substituem a avaliação do comportamento do agente nos cenários acima.
