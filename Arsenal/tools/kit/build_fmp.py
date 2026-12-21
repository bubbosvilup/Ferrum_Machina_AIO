#!/usr/bin/env python3
"""Genera i pacchetti FMP del kit di intervento (sicurezza e salvataggio dati).

Uso: python3 tools/kit/build_fmp.py

Ogni motore incorpora le funzioni comuni (common.ps1) al posto del marcatore
`# __FM_COMMON__`. Risultato deterministico.
"""
import json
import pathlib
import re
import sys

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
COMMON = HERE / "common.ps1"
MARKER = "# __FM_COMMON__"
ID_RE = re.compile(r"^[a-z0-9._-]{1,120}$")

PACKAGES = [
    {
        "engine": "FM_Sicurezza_Pre_Intervento.ps1",
        "out": ROOT / "Windows" / "OperazioniCritiche" / "FM_Sicurezza_Pre_Intervento.fmp",
        "name": "FM Sicurezza pre-intervento",
        "version": "1.0.0",
        "command": {
            "id": "fm-win-pre-intervention-security",
            "title": "Sicurezza pre-intervento - BitLocker e Secure Boot",
            "description": (
                "Prima di un intervento con riavvii: legge lo stato di Secure Boot e dei volumi cifrati con "
                "BitLocker. Se BitLocker e' attivo offre di sospenderlo per un numero scelto di riavvii "
                "(Suspend-BitLocker -RebootCount), cosi' il PC riparte senza chiedere la chiave di ripristino; "
                "BitLocker riprende da solo dopo i riavvii indicati. Segnala i volumi senza protettore TPM, che "
                "chiederebbero comunque la chiave. Non disattiva nulla in modo permanente. Windows PowerShell 5.1."
            ),
            "category": "critical",
            "terminal": "powershell",
            "os_family": "Windows",
            "os_versions": ["10", "11"],
            "prerequisites": ["interpreter"],
            "requires_admin": True,
            "requires_internet": False,
            "risk": True,
            "keywords": ["BitLocker", "Secure Boot", "sospensione", "chiave di ripristino", "riavvio",
                         "pre-intervento", "sicurezza", "TPM", "firmware", "BIOS"],
            "symptoms": ["richiesta chiave BitLocker al riavvio", "intervento con riavvii",
                         "aggiornamento firmware o BIOS", "PC cifrato"],
            "parameters": [],
            "sources": [
                "https://learn.microsoft.com/en-us/powershell/module/bitlocker/suspend-bitlocker",
                "https://learn.microsoft.com/en-us/windows/security/operating-system-security/data-protection/bitlocker/",
                "https://learn.microsoft.com/en-us/powershell/module/secureboot/confirm-securebootuefi",
            ],
        },
    },
    {
        "engine": "FM_Salvataggio_Dati.ps1",
        "out": ROOT / "Windows" / "Configurazione" / "FM_Salvataggio_Dati.fmp",
        "name": "FM Salvataggio dati",
        "version": "1.0.0",
        "command": {
            "id": "fm-win-user-data-backup",
            "title": "Salvataggio dati cliente - driver, cartelle, browser, posta",
            "description": (
                "Copia su chiavetta o disco esterno, a scelta da un menu, i dati del cliente prima di una "
                "reinstallazione: driver di terze parti (solo gli oem*.inf, non i driver inbox di Windows), "
                "cartelle personali con rilevamento dei contenuti reali (preselezionate solo se non vuote), "
                "preferiti ed estensioni dei browser e profilo di posta Outlook (firme, elenco account, archivi). "
                "Sola lettura sull'origine: copia senza /MIR, non sposta e non cancella. Le password non vengono "
                "mai decifrate: Firefox le trasferisce col profilo; per Chrome/Edge lo script apre l'esportazione "
                "integrata del browser, che chiede l'identita' Windows e il tecnico reimporta. Windows PowerShell 5.1."
            ),
            "category": "configuration",
            "terminal": "powershell",
            "os_family": "Windows",
            "os_versions": ["10", "11"],
            "prerequisites": ["interpreter"],
            "requires_admin": True,
            "requires_internet": False,
            "risk": False,
            "keywords": ["salvataggio", "backup", "dati cliente", "driver", "documenti", "preferiti",
                         "estensioni", "Chrome", "Firefox", "Outlook", "migrazione", "reinstallazione", "PST"],
            "symptoms": ["reinstallazione di Windows", "migrazione su PC nuovo", "salvare i dati del cliente",
                         "backup prima di formattare"],
            "parameters": [],
            "sources": [
                "https://learn.microsoft.com/en-us/windows-hardware/drivers/devtest/pnputil-command-syntax",
                "https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/robocopy",
                "https://support.google.com/chrome/answer/95606",
                "https://support.mozilla.org/en-US/kb/profiles-where-firefox-stores-user-data",
            ],
        },
    },
]


def main():
    common = COMMON.read_text(encoding="utf-8").replace("\r\n", "\n").rstrip("\n")
    for pkg in PACKAGES:
        engine = (HERE / pkg["engine"]).read_text(encoding="utf-8").replace("\r\n", "\n")
        if engine.count(MARKER) != 1:
            sys.exit(f"{pkg['engine']}: marcatore {MARKER} assente o ripetuto")
        if f"$FMVersion = '{pkg['version']}'" not in engine:
            sys.exit(f"{pkg['engine']}: versione del motore diversa da {pkg['version']}")
        script = engine.replace(MARKER, common).rstrip("\n")
        if "{{" in script:
            sys.exit(f"{pkg['engine']}: contiene '{{{{', incompatibile con i segnaposto FM")
        if len(script.encode("utf-8")) > 1024 * 1024:
            sys.exit(f"{pkg['engine']}: comando oltre 1 MiB")
        command = dict(pkg["command"])
        command["command"] = script
        if not ID_RE.match(command["id"]):
            sys.exit(f"{pkg['engine']}: id non valido")
        package = {"format": "ferrum-machina-package", "schema": 1, "name": pkg["name"],
                   "version": pkg["version"], "commands": [command], "procedures": []}
        text = json.dumps(package, ensure_ascii=False, indent=2) + "\n"
        pkg["out"].parent.mkdir(parents=True, exist_ok=True)
        pkg["out"].write_text(text, encoding="utf-8")
        print(f"OK: {pkg['out'].relative_to(ROOT)} - comando {len(script.encode('utf-8')) // 1024} KiB")


if __name__ == "__main__":
    main()
