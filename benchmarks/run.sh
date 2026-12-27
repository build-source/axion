#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
runs=${1:-10}
[[ $runs =~ ^[1-9][0-9]{0,3}$ ]] || { echo "Número inválido" >&2; exit 1; }
axion --version
start=$(date +%s%N)
for ((i=0; i<runs; i++)); do
  axion run examples/dot_f32.ax dot_f32 16 @examples/dot_a.txt @examples/dot_b.txt >/dev/null
done
end=$(date +%s%N)
echo "Execuções: $runs; tempo total em ns: $((end-start))"
