#!/usr/bin/env python3
"""Genera Windows/Configurazione/FM_Update_Manager.fmp.

Uso: python3 tools/update/build_fmp.py

Il comando fm-win-update-manager viene poi incluso nelle procedure Preparazione PC nuovo e
Tagliando PC: rigenerarle dopo ogni build. Il risultato e' deterministico.
"""
import json
import pathlib
import sys

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
ENGINE = HERE / "FM_Update_Manager.ps1"
OUT = ROOT / "Windows" / "Configurazione" / "FM_Update_Manager.fmp"
VERSION = "1.2.0"


def main():
    script = ENGINE.read_text(encoding="utf-8").replace("\r\n", "\n").rstrip("\n")
    if "{{" in script:
        sys.exit("il comando contiene '{{': incompatibile con i segnaposto FM")
    if any(q in script for q in "\u2018\u2019\u201c\u201d"):
        sys.exit("virgolette tipografiche nel motore: PowerShell le tratta come apici")
    if f"$FMVersion = '{VERSION}'" not in script:
        sys.exit("versione del motore diversa da VERSION")
    command = {
        "id": "fm-win-update-manager",
        "title": "Update Manager - aggiornamenti di Windows fino in fondo, riavvii compresi",
        "description": (
            "Cerca, scarica e installa gli aggiornamenti con Windows Update, riavvia il PC da solo e ricomincia finché non "
            "resta nulla, senza bisogno di accedere. Installa tutto quello che Windows propone: facoltativi, driver, BIOS e "
            "nuove versioni compresi. C'è anche il solo controllo. Una conferma all'inizio, poi si possono chiudere la finestra e "
            "togliere la chiavetta. Il passaggio da Windows 10 a 11 viene solo segnalato. Limiti contro i "
            "riavvii infiniti; alla fine elimina le attività pianificate temporanee e lascia un report HTML sul Desktop "
            "pubblico. Windows PowerShell 5.1."
        ),
        "category": "configuration",
        "command": script,
        "terminal": "powershell",
        "os_family": "Windows",
        "os_versions": ["10", "11"],
        "prerequisites": ["interpreter"],
        "requires_admin": True,
        "requires_internet": True,
        "risk": True,
        "keywords": ["Windows Update", "aggiornamenti", "driver", "riavvio automatico", "update manager", "WUA",
                     "PC nuovo", "preparazione", "tagliando", "ripresa dopo riavvio"],
        "symptoms": ["Windows da aggiornare", "aggiornamenti in sospeso", "driver mancanti", "PC appena formattato"],
        "parameters": [],
        "sources": [
            "https://learn.microsoft.com/en-us/windows/win32/api/wuapi/nf-wuapi-iupdatesearcher-search",
            "https://learn.microsoft.com/en-us/windows/win32/api/wuapi/nf-wuapi-iupdateinstaller-install",
            "https://learn.microsoft.com/en-us/windows/win32/wua_sdk/opt-in-to-microsoft-update",
            "https://learn.microsoft.com/en-us/windows/win32/api/wuapi/nn-wuapi-iinstallationbehavior",
            "https://learn.microsoft.com/en-us/windows/deployment/update/windows-update-error-reference",
            "https://learn.microsoft.com/en-us/windows/win32/taskschd/boottrigger",
            "https://learn.microsoft.com/en-us/windows/win32/taskschd/tasksettings-deleteexpiredtaskafter",
            "https://learn.microsoft.com/en-us/powershell/module/scheduledtasks/new-scheduledtaskprincipal",
            "https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/shutdown",
            "https://learn.microsoft.com/en-us/troubleshoot/windows-client/windows-security/suspend-bitlocker-protection-non-microsoft-updates",
        ],
    }
    package = {"format": "ferrum-machina-package", "schema": 1, "name": "FM Update Manager",
               "version": VERSION, "commands": [command], "procedures": []}
    text = json.dumps(package, ensure_ascii=False, indent=2) + "\n"
    OUT.write_text(text, encoding="utf-8")
    print(f"OK: {OUT.relative_to(ROOT)} - {len(text.encode('utf-8')) // 1024} KiB")


if __name__ == "__main__":
    main()
