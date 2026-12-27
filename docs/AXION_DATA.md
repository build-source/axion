# Data in AXION

[Português (Brasil)](AXION_DATA.pt-BR.md)

The interoperable model is JSON. Typed schemas validate the data, CBOR is
recommended for new binary flows and compact text satisfies the communication
with models that know the schema. MCP continues to use JSON-RPC. The data
format must be explicitly agreed upon between the ends.

## Schemas

A schema declares `name`, `version` and `fields`. Each field declares `name`,
`type` and optionally `optional` (default false).

~~~json
{"name":"Evento","version":1,"fields":[
  {"name":"id","type":"u64"},
  {"name":"nome","type":"str"},
  {"name":"ativo","type":"bool"},
  {"name":"local","type":"str","optional":true}
]}
~~~

Scalar types are `str`, `bool`, `u64`, `i64`, `f64` and `bytes`.
Lists use `{"list":"u64"}` and structures use `{"fields":[...]}`.
Bytes are JSON arrays of integers between 0 and 255. Integers in fields f64
need to be representable exactly in f64. Unknown fields and
absence or null in required fields are rejected. Optional fields
preserve the distinction between absence and null.

## Identity and binary format

The typed CBOR envelope is `[nome, versão, fingerprint, mapa]`. The fingerprint
is a 32-byte CBOR byte string. The map uses integer field positions starting
from zero, inclusive in nested structures. The byte type uses CBOR major type 2.
Optional missing fields are omitted. The decoder requires name, version,
fingerprint and corresponding canonical encoding.

The fingerprint is BLAKE3 of `AXION-SCHEMA-1`, a zero byte and the deterministic CBOR
encoding of the normalized schema. Normalization includes `optional:false`
in all fields where it was omitted, also in nested fields. The order
of the fields is preserved. The schema map uses deterministic CBOR
key ordering. The fingerprint identifies the contract and does not authenticate the
origin of the data. Use transport authentication or signature when necessary.

The generic CBOR converts only values representable in JSON. Tags, byte strings,
non-textual keys, duplicated keys and infinite numbers are
rejected. For native bytes, use the typed schema. The encoder uses the resources
of CBOR RFC 8949 for minimal integers and deterministic maps.

## Compact text

The record starts with `Nome@versão#fingerprint:`, followed by the fields in
the order of the schema, separated by `|`. The fingerprint is the same binary hash,
encoded in base64url without padding. Booleans use `1` and `0`, null
uses `~` and absence uses `!`. The characters `\`, `|`, `~` and `!` receive
a backslash. Line feed, carriage return and tabulation use
`\n`, `\r` and `\t`. Lists and structures use JSON compactly escaped.

The batch format transmits the prefix once, followed by a
line break and records without prefix, each ended by a line break.
A line break inside a field is escaped. An empty batch contains only
the prefix and the line break. The batch is limited to 10,000 records and 16 MiB.
The total number of values in the batch is limited to 1,000,000 nodes.

## Migration and old data

`schema_migrate` validates the source record and the result in the schema of
destination. Requires the same name and distinct versions. Field reordering and
optional field additions are allowed. Changes to type and removal of
existing values are rejected. New required fields must be
present in the result. Migration does not invent default values.

The old version of the envelope used `[nome, versão, mapa]` and the text started
with `Nome@versão:`. These data do not contain a fingerprint and are rejected
by the current decoders. Use `schema-upgrade` or `compact-upgrade`
only with the original reliable scheme. It is not possible to verify by
the old registry if the original order of fields was expected. Preserve a
copy of the files and check the values after conversion.

## AXION Operations

All return `(result T json)`. The error contains `code`, `message` and `span`
When available. Use `try_let` in compatible functions.

| Operation | Inputs | T |
| --- | --- | --- |
| `json_to_cbor` | json | list u64 |
| `cbor_to_json` | list u64 | json |
| `schema_validate` | json schema, json data | json |
| `schema_info` | json schema | json |
| `schema_encode` | json schema, json data | list u64 |
| `schema_decode` | json schema, list u64 | json |
| `schema_migrate` | json source, json destination, json data | json |
| `compact_encode` | json schema, json data | str |
| `compact_decode` | json schema, text str | json |
| `compact_encode_batch` | json schema, records list json | str |
| `compact_decode_batch` | json schema, text str | json |

See [roundtrip.ax](../examples/data/roundtrip.ax). In the Rust API, create a
`CompiledSchema` once and reuse its methods for validation, encoding,
decoding and migration. Free functions compile the schema each call.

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

The CLI requires new output files to avoid overwriting. The MCP exposes
the operations through the resource `axion_data`, with bytes as arrays of integers.
For migration, specify `from_schema`, `to_schema` and `data`.

## Limits and diagnostics

Input JSON and individual values have a limit of 1 MiB, 48 levels and
100,000 nodes. Accepted structures can have up to 1,024 fields. The JSON parser rejects
duplicate keys, including in nested objects. `json_parse` and `json_valid` use
this validation. Integer literals outside the range of i64/u64 are rejected
to avoid silent rounding. Numbers with decimal points or exponents
use f64 with round-trip reading. MCP messages have a limit of 1 MiB per line. The reader
`CborSequenceReader<R: Read>` reads sequences RFC 8742 incrementally,
with item limits and interruption on the first error. A single document
is decoded in memory.

## Measurement and interoperability

The `axion data` commands allow inspection and conversion of formats. The performance results depend on the dataset and the equipment. See the published benchmarks with the compiler for reproducible measurements.
