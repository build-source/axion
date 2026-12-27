# AXION v0.4.0

[English](RELEASE_NOTES.md)

Release para Linux x86-64 GNU com CLI, MCP, gerenciador de pacotes, LSP, exemplos, documentação e skill.

## Novidades

- Dados tipados com CBOR determinístico, identificação de esquemas por BLAKE3, validação JSON estrita, migração explícita e texto compacto em lote.
- Suporte ampliado a tipos de domínio, genéricos, coleções, funções e operações de sistema.
- Ferramentas de desenvolvimento para lint, testes de propriedades, fuzzing, compilação nativa e WASI.
- Banco BuildDB e integrações de runtime documentados na especificação.
- MCP e skill atualizados para orientar a criação de programas AXION.

## Compatibilidade

O CBOR tipado e o texto compacto incluem um fingerprint de esquema. Dados produzidos no formato anterior exigem conversão explícita com o esquema original confiável. Consulte [Dados no AXION](AXION_DATA.pt-BR.md). A leitura JSON rejeita chaves duplicadas e inteiros fora do intervalo suportado.

## Instalação

Baixe o arquivo tar.gz e o SHA-256 da release. Na pasta dos downloads execute

~~~bash
sha256sum -c axion-0.4.0-x86_64-unknown-linux-gnu.tar.gz.sha256
tar -xzf axion-0.4.0-x86_64-unknown-linux-gnu.tar.gz
cd axion-0.4.0-x86_64-unknown-linux-gnu
./install.sh
export PATH="$HOME/.local/bin:$PATH"
axion --version
~~~

O instalador configura a skill nos clientes disponíveis. Para verificação formal, instale Z3. Configure o MCP com o caminho absoluto de axion-mcp conforme [o guia MCP](AXION_MCP_GUIDE.pt-BR.md).

## Primeiros passos

~~~bash
axion run "$HOME/.local/share/axion/0.4.0/examples/data/roundtrip.ax"
axion data validate "$HOME/.local/share/axion/0.4.0/examples/data/event.schema.json" "$HOME/.local/share/axion/0.4.0/examples/data/event.json"
~~~
