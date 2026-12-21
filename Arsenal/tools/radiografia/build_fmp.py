#!/usr/bin/env python3
"""Genera Windows/Diagnostica/FM_Radiografia.fmp.

Uso: python3 tools/radiografia/build_fmp.py

Incorpora il modello HTML del report (report_template.html) nel motore PowerShell
come stringa a virgolette singole e scrive il pacchetto FMP. Risultato deterministico.
"""
import json
import pathlib
import re
import sys

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
ENGINE = HERE / "FM_Radiografia.ps1"
TEMPLATE = HERE / "report_template.html"
OUT = ROOT / "Windows" / "Diagnostica" / "FM_Radiografia.fmp"
VERSION = "1.0.1"
MARKER = "'__FM_REPORT_TEMPLATE__'"


def main():
    engine = ENGINE.read_text(encoding="utf-8")
    template = TEMPLATE.read_text(encoding="utf-8").replace("\r\n", "\n")
    if engine.count(MARKER) != 1:
        sys.exit("marcatore del modello non trovato nel motore")
    for token in ("__FM_TITLE__", "__FM_JSON__"):
        if template.count(token) != 1:
            sys.exit(f"segnaposto {token} assente o ripetuto nel modello")
    if f"$FMVersion = '{VERSION}'" not in engine:
        sys.exit("versione del motore diversa da VERSION")
    # In PowerShell una stringa a virgolette singole raddoppia gli apici; le virgolette tipografiche
    # singole (U+2018/2019/201A/201B) valgono come apice in PowerShell: vietate nel modello.
    if re.search("[‘’‚‛]", template):
        sys.exit("il modello contiene apici tipografici: usare entita' HTML o \\u2019 in JavaScript")
    literal = "'" + template.replace("'", "''") + "'"
    script = engine.replace(MARKER, literal).replace("\r\n", "\n").rstrip("\n")
    if "{{" in script:
        sys.exit("il comando contiene '{{': incompatibile con i segnaposto FM")
    if len(script.encode("utf-8")) > 1024 * 1024:
        sys.exit("comando oltre 1 MiB")
    command = {
        "id": "fm-win-health-xray",
        "title": "Radiografia - check-up completo del PC con report",
        "description": (
            "Check-up in sola lettura di Windows 10/11: sistema e fine supporto, hardware, salute dei dischi "
            "(SMART, usura, temperatura) e spazio, batteria, stabilita' (schermate blu con causa probabile, "
            "spegnimenti improvvisi, errori hardware WHEA, programmi instabili), driver, sicurezza (antivirus, "
            "firewall, Secure Boot, TPM, BitLocker, licenza, punti di ripristino), aggiornamenti, avvio e rete. "
            "Il Registro eventi degli ultimi 30 giorni viene letto e spiegato in italiano. Esito a semaforo e "
            "report HTML interattivo (vista cliente/tecnico, filtri, ricerca, note, stampa PDF) piu' JSON. "
            "Nessuna modifica al PC. Windows PowerShell 5.1."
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
        "keywords": ["radiografia", "check-up", "diagnosi", "salute", "SMART", "SSD", "batteria", "schermata blu",
                     "BSOD", "registro eventi", "driver", "BitLocker", "TPM", "licenza", "Windows 11", "report",
                     "tagliando", "accettazione"],
        "symptoms": ["PC lento", "schermate blu", "PC si spegne o si riavvia da solo", "batteria dura poco",
                     "disco pieno", "errori di Windows Update", "dispositivo non funziona", "controllo in accettazione"],
        "parameters": [],
        "sources": [
            "https://learn.microsoft.com/en-us/powershell/module/storage/get-storagereliabilitycounter",
            "https://learn.microsoft.com/en-us/windows-hardware/drivers/debugger/bug-check-code-reference2",
            "https://learn.microsoft.com/en-us/troubleshoot/windows-client/performance/event-id-41-restart",
            "https://learn.microsoft.com/en-us/windows-hardware/drivers/install/device-manager-error-messages",
            "https://learn.microsoft.com/en-us/windows-hardware/design/component-guidelines/battery-report",
            "https://learn.microsoft.com/en-us/lifecycle/products/windows-11-home-and-pro",
            "https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.diagnostics/get-winevent",
        ],
    }
    if not re.match(r"^[a-z0-9._-]{1,120}$", command["id"]):
        sys.exit("id non valido")
    package = {"format": "ferrum-machina-package", "schema": 1, "name": "FM Radiografia",
               "version": VERSION, "commands": [command], "procedures": []}
    text = json.dumps(package, ensure_ascii=False, indent=2) + "\n"
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(text, encoding="utf-8")
    print(f"OK: {OUT.relative_to(ROOT)} - comando {len(script.encode('utf-8')) // 1024} KiB, "
          f"pacchetto {len(text.encode('utf-8')) // 1024} KiB")


if __name__ == "__main__":
    main()
