# Instalação do AXION

[English](INSTALLATION.md)

Os instaladores baixam uma release oficial de [build-source/axion](https://github.com/build-source/axion/releases) e conferem o SHA-256 do pacote antes de extrair. O checksum verifica a integridade em relação ao manifesto da release. Para verificar a origem de forma independente, use uma assinatura validada com uma chave pública confiável quando ela estiver disponível.

## Linux x86-64

Baixe e examine o instalador antes de executá-lo.

~~~bash
curl -fsSL https://raw.githubusercontent.com/build-source/axion/main/install.sh -o axion-install.sh
bash axion-install.sh
export PATH="$HOME/.local/bin:$PATH"
axion --version
~~~

Por padrão, o destino é ~/.local. Para uma versão específica (incluindo prereleases, já que `latest` aponta para releases estáveis) ou outro destino

~~~bash
bash axion-install.sh --version v0.5.0-beta.1 --prefix "$HOME/.local"
~~~

O instalador não altera os arquivos de inicialização do shell. Para manter o PATH em novas sessões, adicione a linha de exportação ao arquivo de configuração do seu shell.

## Windows x86-64

No PowerShell, baixe e examine o instalador antes de executá-lo.

~~~powershell
Invoke-WebRequest -UseBasicParsing -Uri https://raw.githubusercontent.com/build-source/axion/main/install.ps1 -OutFile axion-install.ps1
.\axion-install.ps1
axion --version
~~~

Para escolher uma versão que tenha pacote Windows (passe `-Version` explicitamente para prereleases) ou outro destino

~~~powershell
.\axion-install.ps1 -Version v0.5.0-beta.1 -Prefix "$env:LOCALAPPDATA\AXION"
~~~

O destino padrão é %LOCALAPPDATA%\AXION. O instalador adiciona a pasta bin ao PATH do usuário e à sessão atual. Abra um novo terminal se outro aplicativo ainda não reconhecer o comando. Se a política local bloquear scripts, consulte o administrador do sistema antes de alterar a política.

## Ferramentas e requisitos

Os pacotes incluem axion, axion-mcp, axion-pkg, axion-lsp, documentação, exemplos, biblioteca padrão e a skill. A skill é instalada nos diretórios de Codex e Gemini e, quando presentes, Claude e Cursor. Configure o servidor conforme o [guia MCP](AXION_MCP_GUIDE.pt-BR.md). A verificação formal requer Z3 instalado e disponível no PATH.

O pacote Windows está disponível nas releases que incluem o arquivo x86_64-pc-windows-msvc.zip. Releases anteriores podem oferecer apenas Linux. Recursos de geração de executáveis nativos e empacotamento de programas AXION têm limitações específicas de plataforma descritas na [especificação](AXION_SPEC.pt-BR.md).
