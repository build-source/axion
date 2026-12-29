#requires -Version 5.1
[CmdletBinding()]
param(
    [string]$Version = 'latest',
    [string]$Prefix = (Join-Path $env:LOCALAPPDATA 'AXION')
)
$ErrorActionPreference = 'Stop'
$trustedKeyXml = '<RSAKeyValue><Modulus>vn9u2aIRDDSl67UmfOB9xR//NeglN0JQSPJ+ktQNiIODepDt3f/DBR3Rkwd4P6uqaHi9xyYIIacMFJ3a46DmLcA1I4tk6vIyUSCSDdaUth1wnKPcuFLMURO6io3SV44wzr2JsngNYdMpUPprC2P33sW1YJwmmvtaAVvaRw4nCQsrAWdnPXgAtlnoueTB88vT+7U5Ul32gkwRbDPAzUjcH50D53fuDSo6Nkq2ir8cuhkqj3u5Q1PPhw7J48ud3v/91QNfGGiM3MWw3l3Rx4XUQf1BZtO/NbXQuRzggcMxn/n+qwtje15gOXl5eErXw2AhqpB/SfC4bTuq/E2nK6i9+4e4CxPuvGt9rs8V6q5bqwaRm2wDnt8v21Iizs8AF1REYf48JlWu3nBeYqac96fQDTxx8NnEQTIXU2xTfOjXK4JUDFq+w11RfojVAwOx1M5526QHOLSa+D/GJ4IKtFX5jU1xg7osSoZTZOzLK0N51iYUr9vGq5Wdw9h7FeP9NfJv</Modulus><Exponent>AQAB</Exponent></RSAKeyValue>'
if (-not $trustedKeyXml.StartsWith('<RSAKeyValue>')) {
    throw 'Chave pública de assinatura ausente neste instalador.'
}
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
if ($Version -notmatch '^v[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?$') {
    throw 'Versão inválida. Use vX.Y.Z ou vX.Y.Z-prerelease.'
}
$name = 'axion-' + $Version.Substring(1) + '-x86_64-pc-windows-msvc'
$temp = Join-Path ([IO.Path]::GetTempPath()) ('axion-install-' + [Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $temp | Out-Null
try {
    foreach ($asset in @("$name.zip", "$name.zip.sha256", "$name.zip.sha256.sig")) {
        Invoke-WebRequest -UseBasicParsing -Uri "$repo/releases/download/$Version/$asset" -OutFile (Join-Path $temp $asset)
    }
    $manifestPath = Join-Path $temp "$name.zip.sha256"
    $signaturePath = Join-Path $temp "$name.zip.sha256.sig"
    $csp = New-Object System.Security.Cryptography.CspParameters(24)
    $rsa = New-Object System.Security.Cryptography.RSACryptoServiceProvider($csp)
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $rsa.PersistKeyInCsp = $false
        $rsa.FromXmlString($trustedKeyXml)
        $hash = $sha.ComputeHash([IO.File]::ReadAllBytes($manifestPath))
        $oid = [System.Security.Cryptography.CryptoConfig]::MapNameToOID('SHA256')
        if (-not $rsa.VerifyHash($hash, $oid, [IO.File]::ReadAllBytes($signaturePath))) {
            throw 'Assinatura do manifesto inválida.'
        }
    } finally {
        $sha.Dispose()
        $rsa.Dispose()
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
