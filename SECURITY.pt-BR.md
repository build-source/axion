# Segurança

[English](SECURITY.md)

AXION 0.2 é experimental. Execute código não confiável em um processo isolado
com limites de CPU, memória e tempo. A ABI C exige ponteiros válidos fornecidos
pelo chamador. Checagens de alinhamento e limites não validam o mapeamento de
memória do processo.

Para relatar uma vulnerabilidade, use o canal privado de segurança do
repositório, se habilitado. Caso esteja indisponível, procure os mantenedores
por um canal privado já estabelecido. Evite publicar entradas exploráveis em
issues públicas.

Inclua a versão, plataforma, comando de reprodução e impacto observado.
Preserve os dados sensíveis e compartilhe reproduções mínimas.

## Revisão local de chamadas mutáveis

Foi revisado o caminho de checagem de tipos, passagem de ponteiros, validação
de intervalos da ABI e verificação de pré-condições. Chamadas com parâmetros
exclusivos são rejeitadas em contratos, limites de laços e termos de redução.
Isso evita que uma observação altere a memória durante sua avaliação.

Os testes cobrem empréstimos conflitantes, dimensões incompatíveis,
pré-condições falsas e sobreposição de intervalos em uma chamada C. O teste
de sobreposição confere que o resultado e a memória permanecem intactos
quando a entrada é rejeitada. Falhas durante a execução podem deixar escritas
anteriores visíveis.

Esta revisão local não substitui uma auditoria independente. A validade dos
endereços fornecidos pela ABI e a segurança do código gerado permanecem
pontos de revisão externa.
