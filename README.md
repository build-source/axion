# AXION — AI-first programming language

[Português (Brasil)](README.pt-BR.md)

AXION is a programming language designed for AI-assisted development, with canonical syntax, static types, effects, and verifiable contracts. This repository contains the public specification, standard library, examples, tests, and tools for working with AXION.


## Install

The installers download an official release and verify its SHA-256 checksum. Packages include the CLI, MCP server, language server, package manager, and AI skill. Formal verification requires Z3.

### Linux x86-64

~~~bash
curl -fsSL https://raw.githubusercontent.com/build-source/axion/main/install.sh -o axion-install.sh
bash axion-install.sh
export PATH="$HOME/.local/bin:$PATH"
axion --version
~~~

### Windows x86-64 (PowerShell)

~~~powershell
Invoke-WebRequest -UseBasicParsing -Uri https://raw.githubusercontent.com/build-source/axion/main/install.ps1 -OutFile axion-install.ps1
.\axion-install.ps1
axion --version
~~~

The Windows installer requires a release containing a Windows package. Earlier releases may provide Linux only. See [Releases](https://github.com/build-source/axion/releases) and the [installation guide](docs/INSTALLATION.md) for options and requirements. Review the scripts before running them.

## Your first program

Save this as `main.ax`.

~~~lisp
(fn main
  (params)
  (eff (io))
  (ret void)
  (body
    (do (println "Hello, world!"))
    (return void)))
~~~

~~~bash
axion check main.ax
axion run main.ax
axion test tests/axion_app
~~~

## Explore

- [Language specification](docs/AXION_SPEC.md) and [data formats](docs/AXION_DATA.md)
- [Examples](examples/) and [standard library](stdlib/)
- [Tests](tests/) and [benchmarks](benchmarks/)
- [AI skill](skills/axion-language/) and [MCP guide](docs/AXION_MCP_GUIDE.md)
- [Projects and editor](docs/AXION_PROJECTS.md)

## Contributing

Report bugs and propose features in [Issues](https://github.com/build-source/axion/issues). To improve documentation, examples, or other public materials, open a pull request. See the [contribution guide](CONTRIBUTING.md) for review and compiler proposal guidelines.

## Support AXION ☕

If AXION is useful to you, you can support its development voluntarily. Brazilian supporters can contribute via Pix, and international supporters can use Wise.

[Support via PIX](https://nubank.com.br/cobrar/5w6zr/6b3130bd-aed9-43d2-9000-539f5e5eeb20)

[Support via Wise](https://wise.com/pay/me/claudineid57)

Or copy the random Pix key

~~~text
4615319d-c7e4-4d3d-a35a-adaff6cdb2f2
~~~

Thank you for supporting the project.
