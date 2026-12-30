# AXION v0.6.0

Versão para Linux e Windows x86-64. A preparação local da distribuição inclui
validação de compatibilidade, segurança e recuperação. A publicação exige
aprovação e assinatura oficial.

## Destaques

- WebAssembly core com novas operações de listas escalares.
- Verificação formal de leituras e escritas em listas imutáveis de u64, i64 e bool.
- GPU OpenCL com laços limitados e controle de fluxo no subconjunto suportado.
- Limites agregados de entrada e auditoria para ferramentas PTC.
- Testes locais de migração, recuperação de processos e serviços HTTP.

## Limites conhecidos

A verificação formal cobre o subconjunto documentado. A GPU exige driver OpenCL
compatível e pode ser mais lenta em lotes pequenos. macOS permanece uma evolução
futura. Use isolamento do sistema operacional para código não confiável.

# AXION v0.6.0-rc.1

Candidata para Linux e Windows x86-64. A versão está em validação local e ainda não foi publicada.

## Destaques

- Listas escalares no WebAssembly core com operações de atualização, remoção, concatenação, fatia, reversão e inserção no início.
- Verificação formal de leituras e escritas em listas imutáveis de u64, i64 e bool.
- GPU OpenCL com laços de contagem literal limitados, break e continue no subconjunto suportado.
- Limites agregados de entrada e de registros de auditoria para ferramentas PTC.
- Validação local de compatibilidade de dados, testes de recuperação de processos e medição de memória do serviço HTTP.

## Limites conhecidos

A GPU exige driver OpenCL compatível e o custo de inicialização pode superar o ganho em lotes pequenos. A verificação formal cobre o subconjunto documentado. A revisão local de segurança não substitui auditoria independente. Antes de produção, valide a aplicação e a infraestrutura reais, incluindo restauração de backup. macOS permanece uma evolução futura.

# AXION v0.5.0

[English](RELEASE_NOTES.md)

Versão para Linux e Windows x86-64. Os pacotes incluem manifestos SHA-256 assinados.

## Destaques

- Compilação nativa, SSA, contratos e operações numéricas ampliados.
- GPU OpenCL opt-in para o subconjunto documentado de funções numéricas puras.
- Melhorias de memória sem GC, interoperabilidade e validação de backends.
- Preparação de arquivos e validação de caminhos no AppContainer do Windows.
- Exemplos MCP validados com finais de linha Windows e Unix.

## Limites conhecidos

A verificação formal cobre o subconjunto documentado. A GPU requer driver OpenCL compatível e as transferências podem torná-la mais lenta que a CPU. macOS fica fora do escopo desta versão. Use isolamento do sistema operacional para código não confiável.

## Histórico da candidata

# AXION v0.5.0-rc.1

[English](RELEASE_NOTES.md)

Candidata para Linux e Windows x86-64. A publicação exige CI verde, pacotes assinados e revisão da distribuição pública.

## Destaques

- Compilação nativa, SSA, contratos e operações numéricas ampliados.
- GPU OpenCL opt-in para o subconjunto documentado de funções numéricas puras.
- Melhorias de memória sem GC, interoperabilidade e validação de backends.
- Instaladores verificam manifestos assinados com uma chave pública incorporada.

## Limites conhecidos

A verificação formal cobre o subconjunto documentado. A GPU requer driver OpenCL compatível e as transferências podem torná-la mais lenta que a CPU. macOS permanece fora do escopo desta candidata. Use isolamento do sistema operacional para código não confiável.

## Histórico beta

# AXION v0.5.0-beta.1

> Prerelease beta (SemVer 2.0.0): validada em Linux x86_64 e Windows x86_64 (MinGW-w64) para uso beta/controlado. `P1`–`P8` permanecem `parcial`; macOS e `AX_JSON`/`AX_DB`/`AX_FFI` no Windows seguem pendentes.

## Alterações em desenvolvimento

- SSA, verificação de movimentos e inferência genérica ampliadas.
- Execução nativa sem GC e validação de caminhos de pacotes ampliadas.
- A equivalência completa com Rust permanece em desenvolvimento.

## Histórico da versão 0.4.0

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
