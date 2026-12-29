#!/usr/bin/env python3
"""Genera i pacchetti FMP dell'Allestimento.

Uso: python3 tools/setup/build_fmp.py

- Windows/Configurazione/FM_Allestimento.fmp: comando singolo.
- Windows/Configurazione/FM_Preparazione_PC_Nuovo.fmp: procedura autosufficiente
  Update Manager -> Debloat Modern -> Allestimento -> Controllo avvio -> Collaudo rapido -> Report finale (include i sei comandi).
  Gli altri cinque vengono copiati dai rispettivi pacchetti: rigenerare dopo ogni loro build.
Il risultato e' deterministico.
"""
import json
import pathlib
import re
import sys

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
ENGINE = HERE / "FM_Allestimento.ps1"
DEBLOAT = ROOT / "Windows" / "Pulizia" / "FM_Debloat_OEM.fmp"
STARTUP = ROOT / "Windows" / "Ottimizzazione" / "FM_Controllo_Avvio.fmp"
UPDATE = ROOT / "Windows" / "Configurazione" / "FM_Update_Manager.fmp"
TEST = ROOT / "Windows" / "Diagnostica" / "FM_Collaudo_Rapido.fmp"
REPORT = ROOT / "Windows" / "Diagnostica" / "FM_Report_Finale.fmp"
OUT_DIR = ROOT / "Windows" / "Configurazione"
VERSION = "1.5.0"
PROC_VERSION = "1.8.0"
ID_RE = re.compile(r"^[a-z0-9._-]{1,120}$")


def write(path, package):
    text = json.dumps(package, ensure_ascii=False, indent=2) + "\n"
    if len(text.encode("utf-8")) > 4 * 1024 * 1024:
        sys.exit(f"{path.name}: pacchetto oltre 4 MiB")
    path.write_text(text, encoding="utf-8")
    print(f"OK: {path.relative_to(ROOT)} - {len(text.encode('utf-8')) // 1024} KiB")


def main():
    script = ENGINE.read_text(encoding="utf-8").replace("\r\n", "\n").rstrip("\n")
    if "{{" in script:
        sys.exit("il comando contiene '{{': incompatibile con i segnaposto FM")
    if f"$FMVersion = '{VERSION}'" not in script:
        sys.exit("versione del motore diversa da VERSION")
    command = {
        "id": "fm-win-setup-apps",
        "title": "Allestimento PC nuovo - automatico, dotazione standard (winget)",
        "description": (
            "Un tasto e poi lavora da solo: 1 = installa la dotazione standard (Acrobat Reader, 7-Zip, Chrome, Visual C++, "
            "VLC, LibreOffice, .NET Desktop Runtime 10), 2 = sceglie il tecnico dall'elenco completo. Solo dal catalogo "
            "ufficiale winget e con ID esatto; i programmi presenti vengono saltati. In automatico aspetta la rete, "
            "ripara il catalogo di winget se guasto, riprova gli errori e salva il report sul Desktop. Blocca Adobe Express, che arriva con Acrobat. Se winget non riesce a "
            "installare Chrome, usa l'MSI ufficiale di Google con verifica della firma. Windows PowerShell 5.1."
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
        "keywords": ["allestimento", "installazione", "winget", "programmi di base", "PC nuovo", "Chrome",
                     "Firefox", "7-Zip", "VLC", "Acrobat Reader", "LibreOffice", "Steam", "preparazione base"],
        "symptoms": ["PC nuovo da preparare", "mancano i programmi di base", "installare piu programmi insieme"],
        "parameters": [],
        "sources": [
            "https://learn.microsoft.com/en-us/windows/package-manager/winget/",
            "https://learn.microsoft.com/en-us/windows/package-manager/winget/install",
            "https://learn.microsoft.com/en-us/windows/package-manager/winget/export",
            "https://learn.microsoft.com/en-us/windows/package-manager/winget/returnCodes",
            "https://github.com/microsoft/winget-pkgs",
            "https://chromeenterprise.google/download/",
            "https://learn.microsoft.com/en-us/lifecycle/products/microsoft-net-and-net-core",
        ],
    }
    if not ID_RE.match(command["id"]):
        sys.exit("id non valido")
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    write(OUT_DIR / "FM_Allestimento.fmp", {
        "format": "ferrum-machina-package", "schema": 1, "name": "FM Allestimento",
        "version": VERSION, "commands": [command], "procedures": []})

    debloat_pkg = json.loads(DEBLOAT.read_text(encoding="utf-8-sig"))
    debloat = [c for c in debloat_pkg["commands"] if c["id"] == "fm-win-oem-debloat"]
    if len(debloat) != 1:
        sys.exit("comando fm-win-oem-debloat non trovato")
    startup_pkg = json.loads(STARTUP.read_text(encoding="utf-8-sig"))
    startup = [c for c in startup_pkg["commands"] if c["id"] == "fm-win-startup-check"]
    if len(startup) != 1:
        sys.exit("comando fm-win-startup-check non trovato")
    update_pkg = json.loads(UPDATE.read_text(encoding="utf-8-sig"))
    update = [c for c in update_pkg["commands"] if c["id"] == "fm-win-update-manager"]
    if len(update) != 1:
        sys.exit("comando fm-win-update-manager non trovato")
    test_pkg = json.loads(TEST.read_text(encoding="utf-8-sig"))
    test = [c for c in test_pkg["commands"] if c["id"] == "fm-win-quick-test"]
    if len(test) != 1:
        sys.exit("comando fm-win-quick-test non trovato")
    report_pkg = json.loads(REPORT.read_text(encoding="utf-8-sig"))
    report = [c for c in report_pkg["commands"] if c["id"] == "fm-win-final-report"]
    if len(report) != 1:
        sys.exit("comando fm-win-final-report non trovato")
    procedure = {
        "id": "std-win-new-pc-setup",
        "name": "Preparazione PC nuovo",
        "description": (
            "Sequenza per i PC nuovi da consegnare: 1) Update Manager, tasto 1, installa tutti gli aggiornamenti e i driver, "
            "riavvii compresi, da solo; 2) Debloat Modern, tasto 1, toglie da solo il software promozionale "
            "riconosciuto da BloatDB; 3) Allestimento, tasto 1, installa da solo la dotazione standard; "
            "4) Controllo avvio, tasto 1, spegne all'avvio i programmi superflui, anche quelli appena installati; 5) Collaudo rapido prova "
            "il PC per circa 6 minuti e dà un verdetto; 6) Report finale riunisce tutto in un solo foglio. Ogni passo va avviato dal tecnico: "
            "aspettare la fine di Update Manager prima del successivo."
        ),
        "os_family": "Windows",
        "os_versions": ["10", "11"],
        "command_ids": ["fm-win-update-manager", "fm-win-oem-debloat", "fm-win-setup-apps", "fm-win-startup-check",
                        "fm-win-quick-test", "fm-win-final-report"],
    }
    write(OUT_DIR / "FM_Preparazione_PC_Nuovo.fmp", {
        "format": "ferrum-machina-package", "schema": 1, "name": "FM Preparazione PC nuovo",
        "version": f"{PROC_VERSION}+update.{update_pkg['version']}+debloat.{debloat_pkg['version']}+avvio.{startup_pkg['version']}+allestimento.{VERSION}+collaudo.{test_pkg['version']}+report.{report_pkg['version']}",
        "commands": [update[0], debloat[0], command, startup[0], test[0], report[0]], "procedures": [procedure]})


if __name__ == "__main__":
    main()
