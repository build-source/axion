#requires -Version 5.1
[CmdletBinding()]
param(
    [string]$Version = 'latest',
    [string]$Prefix = (Join-Path $env:LOCALAPPDATA 'AXION')
)
$ErrorActionPreference = 'Stop'
if (-not [Environment]::Is64BitOperatingSystem -or
    [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString() -ne 'X64') {
    throw 'Este instalador requer Windows x86-64.'
}
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$repo = 'https://github.com/build-source/axion'
if ($Version -eq 'latest') {
    $release = Invoke-RestMethod -Uri 'https://api.github.com/repos/build-source/axion/releases/latest' -Headers @{ 'User-Agent' = 'AXION-Installer' }
    $Version = $release.tag_name
}
if ($Version -notmatch '^v[0-9]+\.[0-9]+\.[0-9]+$') {
    throw 'Versão inválida. Use vX.Y.Z.'
}
$name = 'axion-' + $Version.Substring(1) + '-x86_64-pc-windows-msvc'
$temp = Join-Path ([IO.Path]::GetTempPath()) ('axion-install-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $temp | Out-Null
try {
    foreach ($asset in @("$name.zip", "$name.zip.sha256")) {
        Invoke-WebRequest -UseBasicParsing -Uri "$repo/releases/download/$Version/$asset" -OutFile (Join-Path $temp $asset)
    }
    $manifest = (Get-Content -Raw (Join-Path $temp "$name.zip.sha256")).Trim()
    if ($manifest -notmatch '^([0-9a-fA-F]{64})\s+\*?([^ \r\n]+)$') { throw 'Manifesto SHA-256 inválido.' }
    $expected = $Matches[1]
    if ($Matches[2] -ne "$name.zip") { throw 'Nome incorreto no manifesto SHA-256.' }
    $archive = Join-Path $temp "$name.zip"
    if ((Get-FileHash -Algorithm SHA256 $archive).Hash -ne $expected) { throw 'SHA-256 do pacote não confere.' }
    Expand-Archive -Path $archive -DestinationPath $temp
    & (Join-Path (Join-Path $temp $name) 'install.ps1') -Prefix $Prefix
} finally {
    Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $temp
}
