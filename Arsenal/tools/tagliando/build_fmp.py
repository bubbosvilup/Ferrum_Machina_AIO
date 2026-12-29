#!/usr/bin/env python3
"""Genera Windows/Ottimizzazione/FM_Tagliando_PC.fmp.

Uso: python3 tools/tagliando/build_fmp.py

Un solo pacchetto autosufficiente: il comando Tagliando e la procedura "Tagliando PC"
(Radiografia -> Debloat -> Controllo avvio -> Update Manager -> Tagliando -> Report finale). Gli altri comandi vengono copiati
dai rispettivi pacchetti: rigenerare dopo ogni loro build. Il risultato e' deterministico.
"""
import json
import pathlib
import sys

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
ENGINE = HERE / "FM_Tagliando.ps1"
OUT = ROOT / "Windows" / "Ottimizzazione" / "FM_Tagliando_PC.fmp"
VERSION = "1.1.0"
PROC_VERSION = "1.4.0"
REPORT = ROOT / "Windows" / "Diagnostica" / "FM_Report_Finale.fmp"
INCLUDED = [
    ("radiografia", ROOT / "Windows" / "Diagnostica" / "FM_Radiografia.fmp", "fm-win-health-xray"),
    ("debloat", ROOT / "Windows" / "Pulizia" / "FM_Debloat_OEM.fmp", "fm-win-oem-debloat"),
    ("avvio", ROOT / "Windows" / "Ottimizzazione" / "FM_Controllo_Avvio.fmp", "fm-win-startup-check"),
    ("update", ROOT / "Windows" / "Configurazione" / "FM_Update_Manager.fmp", "fm-win-update-manager"),
]


def main():
    script = ENGINE.read_text(encoding="utf-8").replace("\r\n", "\n").rstrip("\n")
    if "{{" in script:
        sys.exit("il comando contiene '{{': incompatibile con i segnaposto FM")
    if any(q in script for q in "\u2018\u2019\u201c\u201d"):
        sys.exit("virgolette tipografiche nel motore: PowerShell le tratta come apici")
    if f"$FMVersion = '{VERSION}'" not in script:
        sys.exit("versione del motore diversa da VERSION")
    command = {
        "id": "fm-win-tagliando",
        "title": "Tagliando PC - pulizia, riparazione e ottimizzazione automatica",
        "description": (
            "Manutenzione automatica con una sola domanda: 1 Completo, 2 Veloce o 3 Scelgo io. Controlla dischi, spazio, memoria e "
            "avvio; crea un punto di ripristino; elimina file temporanei e download di Windows Update; con Completo "
            "ripara Windows (controllo disco, DISM, SFC) e rimuove gli aggiornamenti superati; fa il TRIM sugli SSD e "
            "deframmenta solo i dischi meccanici; sui PC modesti riduce animazioni e app in background. Con 1 e 2 lavora "
            "da solo; Cestino e Windows.old non vengono toccati ma segnalati. Impostazioni annullabili dal menu. Non tocca documenti, Download o "
            "password e non disattiva servizi. Report HTML prima/dopo per il cliente. Windows PowerShell 5.1."
        ),
        "category": "optimization",
        "command": script,
        "terminal": "powershell",
        "os_family": "Windows",
        "os_versions": ["10", "11"],
        "prerequisites": ["interpreter"],
        "requires_admin": True,
        "requires_internet": False,
        "risk": True,
        "keywords": ["tagliando", "manutenzione", "ottimizzazione", "pulizia", "file temporanei", "Windows Update",
                     "DISM", "SFC", "chkdsk", "TRIM", "SSD", "deframmentazione", "Windows.old", "punto di ripristino",
                     "WinSxS", "effetti visivi", "app in background", "report cliente"],
        "symptoms": ["PC lento", "poco spazio su disco", "Windows lento", "disco pieno", "errori di sistema",
                     "manutenzione periodica", "Windows 10 lento"],
        "parameters": [],
        "sources": [
            "https://support.microsoft.com/windows/b3b3ef5b-5953-fb6a-2528-4bbed82fba96",
            "https://learn.microsoft.com/en-us/windows-hardware/manufacture/desktop/clean-up-the-winsxs-folder",
            "https://support.microsoft.com/help/929833",
            "https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/defrag",
            "https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/cleanmgr",
            "https://learn.microsoft.com/en-us/powershell/module/storage/repair-volume",
            "https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/checkpoint-computer?view=powershell-5.1",
            "https://learn.microsoft.com/en-us/powershell/module/deliveryoptimization/delete-deliveryoptimizationcache",
            "https://www.microsoft.com/en-us/windows/extended-security-updates",
        ],
    }
    commands, versions = [], []
    for name, path, cid in INCLUDED:
        pkg = json.loads(path.read_text(encoding="utf-8-sig"))
        found = [c for c in pkg["commands"] if c["id"] == cid]
        if len(found) != 1:
            sys.exit(f"comando {cid} non trovato in {path.name}")
        commands.append(found[0])
        versions.append(f"{name}.{pkg['version']}")
    commands.append(command)
    report_pkg = json.loads(REPORT.read_text(encoding="utf-8-sig"))
    report = [c for c in report_pkg["commands"] if c["id"] == "fm-win-final-report"]
    if len(report) != 1:
        sys.exit("comando fm-win-final-report non trovato")
    commands.append(report[0])
    versions.append(f"report.{report_pkg['version']}")
    procedure = {
        "id": "std-win-tagliando-pc",
        "name": "Tagliando PC",
        "description": (
            "Lavorazione standard per i PC lenti o da revisionare: 1) Radiografia controlla la salute (sola lettura); "
            "2) Debloat Modern, tasto 2, toglie da solo il software promozionale; 3) Controllo avvio spegne i programmi superflui "
            "all'accensione; 4) Update Manager, modo PC del cliente, installa gli aggiornamenti e segnala i driver, riavvii "
            "compresi; 5) Tagliando, tasto 1, pulisce, ripara e ottimizza Windows; 6) Report finale riunisce tutto in un solo foglio. Ogni passo va "
            "avviato dal tecnico e si può saltare: aspettare la fine di Update Manager prima del Tagliando."
        ),
        "os_family": "Windows",
        "os_versions": ["10", "11"],
        "command_ids": [c["id"] for c in commands],
    }
    package = {"format": "ferrum-machina-package", "schema": 1, "name": "FM Tagliando PC",
               "version": f"{PROC_VERSION}+tagliando.{VERSION}+{'+'.join(versions)}", "commands": commands, "procedures": [procedure]}
    text = json.dumps(package, ensure_ascii=False, indent=2) + "\n"
    if len(text.encode("utf-8")) > 4 * 1024 * 1024:
        sys.exit("pacchetto oltre 4 MiB")
    OUT.write_text(text, encoding="utf-8")
    print(f"OK: {OUT.relative_to(ROOT)} - comando {len(script.encode('utf-8')) // 1024} KiB, "
          f"pacchetto {len(text.encode('utf-8')) // 1024} KiB")


if __name__ == "__main__":
    main()
