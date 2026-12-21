#!/usr/bin/env bash
# Verifica completa di Ferrum Machina AIO: database, pacchetti FMP e test PowerShell.
# Non esegue comandi di manutenzione: i test simulano il sistema.
set -u
cd "$(dirname "$0")/.."
fail=0
step() { printf '\n== %s\n' "$1"; }
run() { "$@" || { fail=1; echo "FALLITO: $*"; }; }

step 'BloatDB';   run python3 BloatDB/tools/build.py --check
step 'StartupDB'; run python3 StartupDB/tools/build.py --check
step 'Pacchetti FMP'; run python3 Arsenal/tools/check_fmp.py
if command -v pwsh >/dev/null 2>&1; then
  for t in Arsenal/tools/*/tests/*.ps1; do
    step "$t"
    out=$(pwsh -NoProfile -File "$t" 2>&1); rc=$?
    printf '%s\n' "$out" | grep -E 'FALLITO|superati' || true
    if [ $rc -ne 0 ] || printf '%s' "$out" | grep -qE 'falliti: [1-9]|FALLITO'; then fail=1; echo "FALLITO: $t"; fi
  done
else
  step 'Test PowerShell'; echo 'pwsh non installato: test PowerShell saltati.'
fi
echo
if [ $fail -eq 0 ]; then echo 'VERIFICA SUPERATA'; else echo 'VERIFICA NON SUPERATA'; fi
exit $fail
