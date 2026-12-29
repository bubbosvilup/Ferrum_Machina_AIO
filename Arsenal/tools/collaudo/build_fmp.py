#!/usr/bin/env python3
"""Genera Windows/Diagnostica/FM_Collaudo_Rapido.fmp.

Uso: python3 tools/collaudo/build_fmp.py  (poi tools/setup/build_fmp.py, che lo include). Risultato deterministico.
"""
import json
import pathlib
import sys

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
ENGINE = HERE / "FM_Collaudo.ps1"
OUT = ROOT / "Windows" / "Diagnostica" / "FM_Collaudo_Rapido.fmp"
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
        "id": "fm-win-quick-test",
        "title": "Collaudo rapido - prova del PC prima della consegna, circa 6 minuti",
        "description": (
            "Nessuna domanda e nessuna modifica al PC. Controlla dischi, driver, Internet, attivazione, antivirus ed errori "
            "recenti; poi mette sotto sforzo il processore per 3 minuti e parte della memoria per 2, verificando che i "
            "risultati siano esatti e che la velocità non crolli. Verdetto finale e report sul Desktop, riscritto prima di "
            "ogni prova: se il PC si spegne si sa a che punto era. Trova i difetti evidenti, non certifica la stabilità. "
            "Collegare l'alimentatore e chiudere i programmi aperti. Windows PowerShell 5.1."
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
        "keywords": ["collaudo", "stress test", "test CPU", "test RAM", "memoria", "processore", "surriscaldamento",
                     "SMART", "driver mancanti", "attivazione", "consegna", "PC nuovo", "ricondizionato"],
        "symptoms": ["si spegne sotto sforzo", "si riavvia da solo", "schermate blu", "PC da consegnare", "surriscalda"],
        "parameters": [],
        "sources": [
            "https://learn.microsoft.com/en-us/powershell/module/storage/get-storagereliabilitycounter",
            "https://learn.microsoft.com/en-us/windows-hardware/drivers/install/device-manager-error-messages",
            "https://learn.microsoft.com/en-us/windows-hardware/drivers/whea/",
            "https://learn.microsoft.com/en-us/troubleshoot/windows-client/performance/event-id-41-restart",
            "https://learn.microsoft.com/en-us/windows/console/setconsolemode",
        ],
    }
    text = json.dumps({"format": "ferrum-machina-package", "schema": 1, "name": "FM Collaudo rapido",
                       "version": VERSION, "commands": [command], "procedures": []}, ensure_ascii=False, indent=2) + "\n"
    OUT.write_text(text, encoding="utf-8")
    print(f"OK: {OUT.relative_to(ROOT)} - {len(text.encode('utf-8')) // 1024} KiB")


if __name__ == "__main__":
    main()
