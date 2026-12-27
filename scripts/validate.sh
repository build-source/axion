#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ ${1:-} == --structure ]]; then
  python3 - <<'PYTHON'
from pathlib import Path
bad = [str(p) for p in Path('.').rglob('*') if p.is_file() and
       (p.suffix == '.rs' or p.name in ('Cargo.toml', 'Cargo.lock')) and '.git' not in p.parts]
if bad:
    raise SystemExit("Arquivos de implementação encontrados: " + ", ".join(bad))
for p in Path('stdlib').rglob('*.ax'):
    if not p.is_file():
        raise SystemExit("Fonte ausente")
print("Estrutura pública válida")
PYTHON
  exit
fi
axion test tests/axion
axion test tests/axion_app
axion-pkg check stdlib
