#!/usr/bin/env bash
set -euo pipefail

version=latest
prefix="$HOME/.local"
usage() {
  echo "Uso: bash install.sh [--version vX.Y.Z] [--prefix DIRETORIO]"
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
for command in curl tar sha256sum; do
  command -v "$command" >/dev/null || { echo "Comando necessário: $command" >&2; exit 1; }
done
repo=https://github.com/build-source/axion
if [[ $version == latest ]]; then
  url=$(curl -fsSL -o /dev/null -w '%{url_effective}' "$repo/releases/latest")
  version=${url##*/}
fi
[[ $version =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]] || {
  echo "Versão inválida. Use vX.Y.Z." >&2; exit 2;
}
name="axion-${version#v}-x86_64-unknown-linux-gnu"
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
for asset in "$name.tar.gz" "$name.tar.gz.sha256"; do
  curl -fL --retry 3 "$repo/releases/download/$version/$asset" -o "$tmp/$asset"
done
read -r expected filename < "$tmp/$name.tar.gz.sha256"
[[ $expected =~ ^[0-9a-fA-F]{64}$ && $filename == "$name.tar.gz" ]] || {
  echo "Manifesto SHA-256 inválido." >&2; exit 1;
}
(cd "$tmp" && printf '%s  %s\n' "$expected" "$filename" | sha256sum -c -)
tar -xzf "$tmp/$name.tar.gz" -C "$tmp"
bash "$tmp/$name/install.sh" "$prefix"
echo "Se necessário, adicione $prefix/bin ao PATH no seu shell."
