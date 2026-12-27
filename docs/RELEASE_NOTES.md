# AXION v0.4.0

[Português (Brasil)](RELEASE_NOTES.pt-BR.md)

Release for Linux x86-64 GNU with CLI, MCP, package manager, LSP, examples, documentation and skill.

## New Features

- Typed data with deterministic CBOR, schema identification via BLAKE3, strict JSON validation, explicit migration and compact text in batch.
- Extended support for domain types, generics, collections, functions and system operations.
- Development tools for linting, property testing, fuzzing, native compilation and WASI.
- BuildDB database and runtime integrations documented in the specification.
- MCP and skill updated to guide the creation of AXION programs.

## Compatibility

The typed CBOR and compact text include a schema fingerprint. Data produced in the previous format requires explicit conversion with the original reliable schema. See [Data in AXION](AXION_DATA.md). JSON reading rejects duplicate keys and integers outside the supported range.

## Installation

Download the tar.gz file and the SHA-256 of the release. In the downloads folder execute

~~~bash
sha256sum -c axion-0.4.0-x86_64-unknown-linux-gnu.tar.gz.sha256
tar -xzf axion-0.4.0-x86_64-unknown-linux-gnu.tar.gz
cd axion-0.4.0-x86_64-unknown-linux-gnu
./install.sh
export PATH="$HOME/.local/bin:$PATH"
axion --version
~~~

The installer configures the skill on the available clients. For formal verification, install Z3. Configure the MCP with the absolute path of axion-mcp as described in [the MCP guide](AXION_MCP_GUIDE.md).

## First Steps

~~~bash
axion run "$HOME/.local/share/axion/0.4.0/examples/data/roundtrip.ax"
axion data validate "$HOME/.local/share/axion/0.4.0/examples/data/event.schema.json" "$HOME/.local/share/axion/0.4.0/examples/data/event.json"
~~~
