#!/usr/bin/env python3
"""Genera Windows/Diagnostica/FM_Report_Finale.fmp.

Uso: python3 tools/report/build_fmp.py  (poi tools/setup e tools/tagliando, che lo includono). Risultato deterministico.
"""
import json
import pathlib
import sys

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
ENGINE = HERE / "FM_Report.ps1"
OUT = ROOT / "Windows" / "Diagnostica" / "FM_Report_Finale.fmp"
VERSION = "1.0.0"


def main():
    script = ENGINE.read_text(encoding="utf-8").replace("\r\n", "\n").rstrip("\n")
    if "{{" in script:
        sys.exit("il comando contiene '{{': incompatibile con i segnaposto FM")
    if any(q in script for q in "\u2018\u2019\u201c\u201d"):
        sys.exit("virgolette tipografiche nel motore: PowerShell le tratta come apici")
    if f"$FMVersion = '{VERSION}'" not in script:
        sys.exit("versione del motore diversa da VERSION")
    command = {
        "id": "fm-win-final-report",
        "title": "Report finale - un solo foglio per tutta la lavorazione",
        "description": (
            "Ultimo passo di Preparazione PC nuovo e Tagliando PC. Nessuna domanda: riunisce i report degli altri moduli degli "
            "ultimi 7 giorni in un solo foglio sul Desktop, con verdetto (PRONTO, DA COMPLETARE, NON PRONTO), cosa resta da fare, "
            "consigli e lavori eseguiti. Segnala i passi saltati e il riavvio in sospeso. I report singoli vengono spostati, "
            "non cancellati, in ProgramData\\FerrumMachina\\Report. Si può rilanciare dopo aver sistemato qualcosa. "
            "Windows PowerShell 5.1."
        ),
        "category": "diagnostic",
        "command": script,
        "terminal": "powershell",
        "os_family": "Windows",
        "os_versions": ["10", "11"],
        "prerequisites": ["interpreter"],
        "requires_admin": True,
        "requires_internet": False,
        "risk": False,
        "keywords": ["report", "report finale", "fine lavorazione", "riepilogo", "consegna", "foglio cliente", "PDF"],
        "symptoms": ["troppi report sul Desktop", "riepilogo per il cliente", "PC da consegnare"],
        "parameters": [],
    }
    text = json.dumps({"format": "ferrum-machina-package", "schema": 1, "name": "FM Report finale",
                       "version": VERSION, "commands": [command], "procedures": []}, ensure_ascii=False, indent=2) + "\n"
    OUT.write_text(text, encoding="utf-8")
    print(f"OK: {OUT.relative_to(ROOT)} - {len(text.encode('utf-8')) // 1024} KiB")


if __name__ == "__main__":
    main()
