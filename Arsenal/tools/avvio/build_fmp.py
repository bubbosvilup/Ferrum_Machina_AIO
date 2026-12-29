#!/usr/bin/env python3
"""Genera Windows/Ottimizzazione/FM_Controllo_Avvio.fmp dal motore PowerShell e da StartupDB.

Uso: python3 tools/avvio/build_fmp.py [PERCORSO/database.json]

Senza argomenti usa StartupDB/database.json del repository Ferrum_Machina_AIO.
Il database viene validato (formato e schema), compresso con gzip e incorporato in
Base64 come fallback offline. Il risultato e' deterministico.
"""
import base64
import gzip
import json
import pathlib
import re
import sys

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
ENGINE = HERE / "FM_Controllo_Avvio.ps1"
OUT = ROOT / "Windows" / "Ottimizzazione" / "FM_Controllo_Avvio.fmp"
DEFAULT_DB = ROOT.parent / "StartupDB" / "database.json"
PACKAGE_VERSION = "1.1.0"
MARKER = "__FM_EMBEDDED_DB__"
COMMAND_ID = "fm-win-startup-check"


def build_command(db_path=DEFAULT_DB):
    db = json.loads(pathlib.Path(db_path).read_text(encoding="utf-8"))
    if db.get("format") != "ferrum-machina-startupdb" or db.get("schema") != 1:
        sys.exit("database non compatibile (serve StartupDB schema 1)")
    compact = json.dumps(db, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    packed = base64.b64encode(gzip.compress(compact, compresslevel=9, mtime=0)).decode("ascii")
    engine = ENGINE.read_text(encoding="utf-8")
    if engine.count(MARKER) != 1:
        sys.exit("marcatore del database non trovato nel motore")
    if f"$FMVersion = '{PACKAGE_VERSION}'" not in engine:
        sys.exit("versione del motore diversa da PACKAGE_VERSION")
    script = engine.replace(MARKER, packed).replace("\r\n", "\n").rstrip("\n")
    # Il parser di Ferrum Machina riserva la sintassi {{id}}: il comando non deve contenerla.
    if "{{" in script:
        sys.exit("il comando contiene '{{': incompatibile con i segnaposto FM")
    if len(script.encode("utf-8")) > 1024 * 1024:
        sys.exit("comando oltre 1 MiB")
    command = {
        "id": COMMAND_ID,
        "title": "Controllo avvio - programmi che partono con Windows (StartupDB)",
        "description": (
            "Elenca i programmi che partono con Windows (registro Run di macchina e utenti, cartelle Esecuzione "
            "automatica, attivita' pianificate all'accesso o all'avvio, app dello Store) e li confronta con StartupDB "
            f"(copia incorporata {db['version']}, aggiornata online se disponibile, nessun dato inviato): da spegnere "
            "o da lasciare, con il motivo e cosa si perde. Preseleziona solo gli elementi sicuri; componenti di Windows "
            "e antivirus sono bloccati. Spegne con gli stessi interruttori di Gestione attivita' o disattivando "
            "l'attivita' pianificata: niente viene cancellato o disinstallato e il tasto R riattiva. Un tasto solo: 1 spegne tutto cio' che e' sicuro, 2 mostra l'elenco; "
            "report sempre salvato sul Desktop. Windows PowerShell 5.1."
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
        "keywords": ["avvio", "esecuzione automatica", "startup", "programmi all'avvio", "StartupDB", "Gestione attivita'",
                     "avvio lento", "ottimizzazione", "Run", "attivita' pianificate", "OneDrive", "Teams", "Spotify",
                     "Steam", "HP", "Lenovo", "Dell", "ASUS", "Acer", "MSI"],
        "symptoms": ["avvio lento", "PC lento dopo l'accesso", "troppi programmi all'avvio", "finestre che si aprono da sole all'accensione",
                     "icone nell'area di notifica", "memoria occupata dopo l'avvio"],
        "parameters": [],
        "sources": [
            "https://github.com/bubbosvilup/Ferrum_Machina_AIO/tree/main/StartupDB",
            "https://support.microsoft.com/en-us/help/4558286",
            "https://learn.microsoft.com/windows/win32/setupapi/run-and-runonce-registry-keys",
            "https://learn.microsoft.com/en-us/uwp/api/windows.applicationmodel.startuptaskstate",
            "https://learn.microsoft.com/en-us/powershell/module/scheduledtasks/disable-scheduledtask",
            "https://www.dell.com/support/kbdoc/en-us/000122786",
        ],
    }
    if not re.match(r"^[a-z0-9._-]{1,120}$", command["id"]):
        sys.exit("id non valido")
    return command, db


def main():
    if len(sys.argv) > 2:
        sys.exit(__doc__)
    command, db = build_command(sys.argv[1] if len(sys.argv) == 2 else DEFAULT_DB)
    package = {"format": "ferrum-machina-package", "schema": 1, "name": "FM Controllo avvio",
               "version": PACKAGE_VERSION, "commands": [command], "procedures": []}
    text = json.dumps(package, ensure_ascii=False, indent=2) + "\n"
    if len(text.encode("utf-8")) > 4 * 1024 * 1024:
        sys.exit("pacchetto oltre 4 MiB")
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text(text, encoding="utf-8")
    print(f"OK: {OUT.relative_to(ROOT)} - DB {db['version']} ({len(db['entries'])} voci), "
          f"comando {len(command['command'].encode('utf-8')) // 1024} KiB, pacchetto {len(text.encode('utf-8')) // 1024} KiB")


if __name__ == "__main__":
    main()
