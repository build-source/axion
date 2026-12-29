#!/usr/bin/env bash
set -euo pipefail

version=latest
prefix="$HOME/.local"
usage() {
  echo "Uso: bash install.sh [--version vX.Y.Z[-prerelease]] [--prefix DIRETORIO]"
}
while (($#)); do
  case "$1" in
    --version|--prefix)
      (($# >= 2)) || { usage >&2; exit 2; }
      if [[ $1 == --version ]]; then version=$2; else prefix=$2; fi
      shift 2 ;;
    --help|-h) usage; exit 0 ;;
    *) usage >&2; exit 2 ;;
  esac
done
[[ $(uname -s) == Linux && $(uname -m) == x86_64 ]] || {
  echo "Este instalador requer Linux x86-64." >&2; exit 1;
}
for command in curl tar sha256sum openssl; do
  command -v "$command" >/dev/null || { echo "Comando necessário: $command" >&2; exit 1; }
done
trusted_key='-----BEGIN PUBLIC KEY-----
MIIBojANBgkqhkiG9w0BAQEFAAOCAY8AMIIBigKCAYEAvn9u2aIRDDSl67UmfOB9
xR//NeglN0JQSPJ+ktQNiIODepDt3f/DBR3Rkwd4P6uqaHi9xyYIIacMFJ3a46Dm
LcA1I4tk6vIyUSCSDdaUth1wnKPcuFLMURO6io3SV44wzr2JsngNYdMpUPprC2P3
3sW1YJwmmvtaAVvaRw4nCQsrAWdnPXgAtlnoueTB88vT+7U5Ul32gkwRbDPAzUjc
H50D53fuDSo6Nkq2ir8cuhkqj3u5Q1PPhw7J48ud3v/91QNfGGiM3MWw3l3Rx4XU
Qf1BZtO/NbXQuRzggcMxn/n+qwtje15gOXl5eErXw2AhqpB/SfC4bTuq/E2nK6i9
+4e4CxPuvGt9rs8V6q5bqwaRm2wDnt8v21Iizs8AF1REYf48JlWu3nBeYqac96fQ
DTxx8NnEQTIXU2xTfOjXK4JUDFq+w11RfojVAwOx1M5526QHOLSa+D/GJ4IKtFX5
jU1xg7osSoZTZOzLK0N51iYUr9vGq5Wdw9h7FeP9NfJvAgMBAAE=
-----END PUBLIC KEY-----'
[[ $trusted_key == '-----BEGIN PUBLIC KEY-----'* ]] || {
  echo "Chave pública de assinatura ausente neste instalador." >&2; exit 1;
}
repo=https://github.com/build-source/axion
if [[ $version == latest ]]; then
  url=$(curl -fsSL -o /dev/null -w '%{url_effective}' "$repo/releases/latest")
  version=${url##*/}
fi
[[ $version =~ ^v[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z-]+(\.[0-9A-Za-z-]+)*)?$ ]] || {
  echo "Versão inválida. Use vX.Y.Z ou vX.Y.Z-prerelease." >&2; exit 2;
}
name="axion-${version#v}-x86_64-unknown-linux-gnu"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
printf '%s\n' "$trusted_key" > "$tmp/trusted-public.pem"
for asset in "$name.tar.gz" "$name.tar.gz.sha256" "$name.tar.gz.sha256.sig"; do
  curl -fL --retry 3 "$repo/releases/download/$version/$asset" -o "$tmp/$asset"
done
openssl dgst -sha256 -verify "$tmp/trusted-public.pem" \
  -signature "$tmp/$name.tar.gz.sha256.sig" "$tmp/$name.tar.gz.sha256" >/dev/null || {
  echo "Assinatura do manifesto inválida." >&2; exit 1;
}
read -r expected filename < "$tmp/$name.tar.gz.sha256"
[[ $expected =~ ^[0-9a-fA-F]{64}$ && $filename == "$name.tar.gz" ]] || {
  echo "Manifesto SHA-256 inválido." >&2; exit 1;
}
(cd "$tmp" && printf '%s  %s\n' "$expected" "$filename" | sha256sum -c -)
tar -xzf "$tmp/$name.tar.gz" -C "$tmp"
bash "$tmp/$name/install.sh" "$prefix"
echo "Se necessário, adicione $prefix/bin ao PATH no seu shell."
