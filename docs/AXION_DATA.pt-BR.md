# Dados no AXION

[English](AXION_DATA.md)

O modelo interoperável é JSON. Esquemas tipados validam os dados, CBOR é
recomendado para novos fluxos binários e texto compacto atende à comunicação
com modelos que conhecem o esquema. MCP continua usando JSON-RPC. O formato
dos dados deve ser acordado explicitamente entre as pontas.

## Esquemas

Um esquema declara `name`, `version` e `fields`. Cada campo declara `name`,
`type` e opcionalmente `optional` (padrão falso).

~~~json
{"name":"Evento","version":1,"fields":[
  {"name":"id","type":"u64"},
  {"name":"nome","type":"str"},
  {"name":"ativo","type":"bool"},
  {"name":"local","type":"str","optional":true}
]}
~~~

Tipos escalares são `str`, `bool`, `u64`, `i64`, `f64` e `bytes`.
Listas usam `{"list":"u64"}` e estruturas usam `{"fields":[...]}`.
Bytes são arrays JSON de inteiros entre 0 e 255. Inteiros em campos f64
precisam ser representáveis exatamente em f64. Campos desconhecidos e
ausência ou nulo em campos obrigatórios são rejeitados. Campos opcionais
preservam a distinção entre ausência e nulo.

## Identidade e formato binário

O envelope CBOR tipado é `[nome, versão, fingerprint, mapa]`. O fingerprint
é uma string CBOR de 32 bytes. O mapa usa posições de campos inteiras a partir
de zero, inclusive em estruturas aninhadas. O tipo bytes usa o tipo maior 2.
Campos opcionais ausentes são omitidos. O decodificador exige nome, versão,
fingerprint e codificação canônica correspondentes.

O fingerprint é BLAKE3 de `AXION-SCHEMA-1`, um byte zero e a codificação CBOR
determinística do esquema normalizado. A normalização inclui `optional:false`
em todos os campos em que foi omitido, também nos campos aninhados. A ordem
dos campos é preservada. O mapa do esquema usa ordenação determinística de
chaves CBOR. O fingerprint identifica o contrato e não autentica a origem dos
dados. Use autenticação do transporte ou assinatura quando necessário.

O CBOR genérico converte apenas valores representáveis em JSON. Tags, strings
de bytes, chaves não textuais, chaves duplicadas e números não finitos são
rejeitados. Para bytes nativos, use o esquema tipado. O encoder usa os recursos
do CBOR RFC 8949 para inteiros mínimos e mapas determinísticos.

## Texto compacto

O registro começa com `Nome@versão#fingerprint:`, seguido dos campos na
ordem do esquema, separados por `|`. O fingerprint é o mesmo hash binário,
codificado em base64url sem preenchimento. Booleanos usam `1` e `0`, nulo
usa `~` e ausência usa `!`. Os caracteres `\`, `|`, `~` e `!` recebem
uma barra invertida. Quebra de linha, retorno de carro e tabulação usam
`\n`, `\r` e `\t`. Listas e estruturas usam JSON compacto escapado.

O formato em lote transmite o prefixo uma única vez, seguido de uma quebra
de linha e de registros sem prefixo, cada um terminado por quebra de linha.
Uma quebra de linha dentro de um campo é escapada. Um lote vazio contém só
o prefixo e a quebra de linha. O lote é limitado a 10.000 registros e 16 MiB.
O total de valores do lote é limitado a 1.000.000 de nós.

## Migração e dados antigos

`schema_migrate` valida o registro de origem e o resultado no esquema de
destino. Exige o mesmo nome e versões distintas. Reordenação de campos e
adição de campos opcionais são permitidas. Mudanças de tipo e remoção de
valores presentes são rejeitadas. Campos obrigatórios novos precisam estar
presentes no resultado. A migração não inventa valores padrão.

A versão antiga do envelope usava `[nome, versão, mapa]` e o texto começava
com `Nome@versão:`. Esses dados não contêm fingerprint e são rejeitados
pelos decodificadores atuais. Use `schema-upgrade` ou `compact-upgrade`
somente com o esquema original confiável. Não é possível verificar pelo
registro antigo se a ordem original dos campos era a esperada. Preserve uma
cópia dos arquivos e confira os valores após a conversão.

## Operações AXION

Todas retornam `(result T json)`. O erro contém `code`, `message` e `span`
quando disponível. Use `try_let` em funções compatíveis.

| Operação | Entradas | T |
| --- | --- | --- |
| `json_to_cbor` | json | list u64 |
| `cbor_to_json` | list u64 | json |
| `schema_validate` | esquema json, dado json | json |
| `schema_info` | esquema json | json |
| `schema_encode` | esquema json, dado json | list u64 |
| `schema_decode` | esquema json, list u64 | json |
| `schema_migrate` | origem json, destino json, dado json | json |
| `compact_encode` | esquema json, dado json | str |
| `compact_decode` | esquema json, texto str | json |
| `compact_encode_batch` | esquema json, registros list json | str |
| `compact_decode_batch` | esquema json, texto str | json |

Veja [roundtrip.ax](../examples/data/roundtrip.ax). Na API Rust, crie um
`CompiledSchema` uma vez e reutilize seus métodos para validar, codificar,
decodificar e migrar. As funções livres compilam o esquema a cada chamada.

## CLI

~~~bash
axion run examples/data/roundtrip.ax
axion data validate examples/data/event.schema.json examples/data/event.json
axion data schema-info examples/data/event.schema.json
axion data schema-encode examples/data/event.schema.json examples/data/event.json /tmp/evento-novo.cbor
axion data schema-decode examples/data/event.schema.json /tmp/evento-novo.cbor /tmp/evento-novo.json
axion data json-to-cbor entrada.json saida.cbor
axion data cbor-to-json entrada.cbor saida.json
axion data compact-encode esquema.json evento.json evento.txt
axion data compact-decode esquema.json evento.txt restaurado.json
axion data compact-batch-encode esquema.json registros.json lote.txt
axion data compact-batch-decode esquema.json lote.txt registros-restaurados.json
axion data schema-migrate origem.json destino.json evento.json migrado.json
axion data schema-upgrade esquema-original.json antigo.cbor novo.cbor
axion data compact-upgrade esquema-original.json antigo.txt novo.txt
~~~

A CLI exige arquivos de saída novos para evitar sobrescrita. O MCP expõe
as operações pelo recurso `axion_data`, com bytes como arrays de inteiros.
Para migração, informe `from_schema`, `to_schema` e `data`.

## Limites e diagnósticos

JSON de entrada e valores individuais têm limite de 1 MiB, 48 níveis e
100.000 nós. Estruturas aceitam até 1.024 campos. O parser JSON rejeita chaves
duplicadas, inclusive em objetos aninhados. `json_parse` e `json_valid` usam
essa validação. Literais inteiros fora do intervalo de i64/u64 são rejeitados
para evitar arredondamento silencioso. Números com ponto decimal ou expoente
usam f64 com leitura de ida e volta. Mensagens MCP têm limite de 1 MiB por linha. O leitor
`CborSequenceReader<R: Read>` lê sequências RFC 8742 incrementalmente,
com limites por item e interrupção no primeiro erro. Um documento individual
é decodificado em memória.

## Medição e interoperabilidade

Os comandos `axion data` permitem inspecionar e converter os formatos. Os resultados de desempenho dependem do conjunto de dados e do equipamento. Consulte os benchmarks publicados com o compilador para medições reproduzíveis.
