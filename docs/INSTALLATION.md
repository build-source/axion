# AXION Installation

[Português (Brasil)](INSTALLATION.pt-BR.md)

Installers download an official release from [build-source/axion](https://github.com/build-source/axion/releases) and check the SHA-256 of the package before extracting. The checksum verifies the integrity relative to the release manifest. To verify the source independently, use a validated signature with a reliable public key when it is available.

## Linux x86-64

Download and examine the installer before running it.

~~~bash
curl -fsSL https://raw.githubusercontent.com/build-source/axion/main/install.sh -o axion-install.sh
bash axion-install.sh
export PATH="$HOME/.local/bin:$PATH"
axion --version
~~~

By default, the destination is ~/.local. For a specific version (including prereleases, since `latest` targets stable releases) or destination

~~~bash
bash axion-install.sh --version v0.5.0-beta.1 --prefix "$HOME/.local"
~~~

The installer does not modify the shell's initialization files. To maintain PATH in new sessions, add the export line to your shell's configuration file.

## Windows x86-64

In PowerShell, download and examine the installer before running it.

~~~powershell
Invoke-WebRequest -UseBasicParsing -Uri https://raw.githubusercontent.com/build-source/axion/main/install.ps1 -OutFile axion-install.ps1
.\axion-install.ps1
axion --version
~~~

To choose a version that has a Windows package (pass `-Version` explicitly for prereleases) or another destination

~~~powershell
.\axion-install.ps1 -Version v0.5.0-beta.1 -Prefix "$env:LOCALAPPDATA\AXION"
~~~

The default destination is %LOCALAPPDATA%\AXION. The installer adds the bin folder to the user's PATH and the current session. Open a new terminal if another application still does not recognize the command. If the local policy blocks scripts, consult the system administrator before changing the policy.

## Tools and requirements

The packages include axion, axion-mcp, axion-pkg, axion-lsp, documentation, examples, standard library, and the skill. The skill is installed in the Codex and Gemini directories and, when present, in Claude and Cursor. Configure the server according to the [MCP guide](AXION_MCP_GUIDE.md). Formal verification requires Z3 installed and available in the PATH.

The Windows package is available in releases that include the x86_64-pc-windows-msvc.zip file. Previous releases may only offer Linux. Native executable generation resources and AXION program packaging have specific platform limitations described in the [specification](AXION_SPEC.md).
