# AXION v0.6.0

Linux and Windows x86-64. Local distribution preparation covers compatibility,
security and recovery validation. Publication requires approval and official signing.

## Highlights

- New scalar list operations in WebAssembly core.
- Formal verification of reads and writes in immutable u64, i64 and bool lists.
- OpenCL bounded loops and control flow in the supported subset.
- Aggregate input and audit limits for PTC tools.
- Local migration, process recovery and HTTP service tests.

## Known limits

Formal verification covers the documented subset. GPU execution requires a
compatible OpenCL driver and may be slower for small batches. macOS remains a
future enhancement. Use operating-system isolation for untrusted code.

# AXION v0.6.0-rc.1

Release candidate for Linux and Windows x86-64. Local validation is in progress. This version has not been published.

## Highlights

- Scalar lists in WebAssembly core support update, removal, concatenation, slicing, reversal and prepend.
- Formal verification tracks reads and writes for immutable u64, i64 and bool lists.
- OpenCL GPU support includes bounded literal-count loops, break and continue in the supported subset.
- PTC tools enforce aggregate input limits and bound audit names.
- Local validation covers data compatibility, process recovery and HTTP service memory sampling.

## Known limits

GPU execution requires a compatible OpenCL driver. Initialization costs can outweigh gains for small batches. Formal verification covers the documented subset. Local security review does not replace an independent audit. Validate the real application and infrastructure, including backup restoration, before production. macOS remains a future enhancement.

# AXION v0.5.0

[Português (Brasil)](RELEASE_NOTES.pt-BR.md)

Release for Linux and Windows x86-64. Packages include signed SHA-256 manifests.

## Highlights

- Expanded native compilation, SSA, contracts and numerical operations.
- Opt-in OpenCL execution for the documented subset of pure numerical functions.
- Improved GC-free memory, interoperability and backend validation.
- Windows AppContainer staging and module path validation.
- MCP examples are validated with Windows and Unix line endings.

## Known limits

Formal verification covers the documented subset. GPU execution requires a compatible OpenCL driver and transfer costs can make it slower than CPU. macOS is outside this release's scope. Use operating-system isolation for untrusted code.

## Release candidate history

# AXION v0.5.0-rc.1

[Português (Brasil)](RELEASE_NOTES.pt-BR.md)

Release candidate for Linux and Windows x86-64. Publication requires successful CI, signed packages and review of the public distribution.

## Highlights

- Expanded native compilation, SSA, contracts and numerical operations.
- Opt-in OpenCL GPU execution for the documented subset of pure numerical functions.
- Improvements to GC-free memory, interoperability and backend validation.
- Installers verify signed manifests using an embedded public key.

## Known limits

Formal verification covers the documented subset. GPU execution requires a compatible OpenCL driver and transfer costs can make it slower than CPU. macOS remains outside this candidate's scope. Use operating-system isolation for untrusted code.

## Beta history

# AXION v0.5.0-beta.1

> Beta prerelease (SemVer 2.0.0): validated on Linux x86_64 and Windows x86_64 (MinGW-w64) for beta/controlled use. `P1`–`P8` remain `parcial`; macOS and Windows `AX_JSON`/`AX_DB`/`AX_FFI` remain pending.

## Changes in development

- Expanded scalar SSA lowering, ownership checks and generic inference.
- Extended GC-free native execution and package path validation.
- The full Rust equivalence objective remains in development.

## Version 0.4.0 history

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
