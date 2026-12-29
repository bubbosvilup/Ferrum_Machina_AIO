#!/usr/bin/env python3
"""Genera Windows/Pulizia/FM_Debloat_OEM.fmp dal motore PowerShell e da BloatDB.

Uso: python3 tools/debloat/build_fmp.py [PERCORSO/database.json]

Senza argomenti usa BloatDB/database.json del repository Ferrum_Machina_AIO.

Il database viene validato (stesse regole del motore), compresso con gzip e
incorporato in Base64 come fallback offline. Il risultato e' deterministico.
"""
import base64
import gzip
import json
import pathlib
import re
import sys

HERE = pathlib.Path(__file__).resolve().parent
ROOT = HERE.parent.parent
ENGINE = HERE / "FM_Debloat_Modern.ps1"
OUT = ROOT / "Windows" / "Pulizia" / "FM_Debloat_OEM.fmp"
PACKAGE_VERSION = "3.3.1"
DEFAULT_DB = ROOT.parent / "BloatDB" / "database.json"
MARKER = "__FM_EMBEDDED_DB__"


def main():
    if len(sys.argv) > 2:
        sys.exit(__doc__)
    db_path = pathlib.Path(sys.argv[1]) if len(sys.argv) == 2 else DEFAULT_DB
    db_text = db_path.read_text(encoding="utf-8")
    db = json.loads(db_text)
    if db.get("format") != "ferrum-machina-bloatdb" or db.get("schema") != 2:
        sys.exit("database non compatibile (serve schema 2)")
    compact = json.dumps(db, ensure_ascii=False, separators=(",", ":"), sort_keys=False).encode("utf-8")
    packed = base64.b64encode(gzip.compress(compact, compresslevel=9, mtime=0)).decode("ascii")
    engine = ENGINE.read_text(encoding="utf-8")
    if engine.count(MARKER) != 1:
        sys.exit("marcatore del database non trovato nel motore")
    script = engine.replace(MARKER, packed).replace("\r\n", "\n").rstrip("\n")
    # Il parser di Ferrum Machina riserva la sintassi {{id}}: il comando non deve contenerla.
    if "{{" in script:
        sys.exit("il comando contiene '{{': incompatibile con i segnaposto FM")
    if len(script.encode("utf-8")) > 1024 * 1024:
        sys.exit("comando oltre 1 MiB")
    command = {
        "id": "fm-win-oem-debloat",
        "title": "Debloat Modern 3.3 - automatico, solo bloatware riconosciuto (BloatDB)",
        "description": (
            "Riconosce produttore e modello, confronta programmi e app installati con BloatDB "
            f"(copia incorporata {db['version']}, aggiornata online se disponibile, nessun dato inviato) "
            "e mostra solo il software riconosciuto. Un tasto e poi lavora da solo: 1 = PC nuovo, toglie tutte le voci "
            "consigliate; 2 = PC del cliente, lascia quelle che potrebbero servirgli; 3 = sceglie il tecnico. In "
            "automatico non crea punti di ripristino, usa solo disinstallazioni senza finestre e salva sul Desktop il "
            "report di rimossi, lasciati e da togliere a mano. McAfee va via sempre, per primo, con lo strumento ufficiale (un "
            "codice da copiare); gli altri antivirus in prova solo sui PC nuovi. Utility hardware e integrazioni Windows "
            "restano a scelta del tecnico; componenti di sistema e driver sono protetti. Windows PowerShell 5.1."
        ),
        "category": "cleanup",
        "command": script,
        "terminal": "powershell",
        "os_family": "Windows",
        "os_versions": ["10", "11"],
        "prerequisites": ["interpreter"],
        "requires_admin": True,
        "requires_internet": False,
        "risk": True,
        "keywords": ["debloat", "bloatware", "BloatDB", "OEM", "HP", "ASUS", "Acer", "Lenovo", "Dell", "MSI",
                     "Samsung", "McAfee", "Norton", "PUP", "PC nuovo", "disinstallazione", "AppX", "app preinstallate"],
        "symptoms": ["software preinstallato indesiderato", "PC nuovo da preparare", "app promozionali",
                     "programmi OEM superflui", "antivirus in prova", "browser o toolbar indesiderati"],
        "parameters": [],
        "sources": [
            "https://github.com/bubbosvilup/Ferrum_Machina_AIO/tree/main/BloatDB",
            "https://learn.microsoft.com/en-us/powershell/module/appx/remove-appxpackage",
            "https://learn.microsoft.com/en-us/powershell/module/dism/remove-appxprovisionedpackage",
            "https://download.mcafee.com/molbin/iss-loc/SupportTools/MCPR/MCPR.exe",
            "https://learn.microsoft.com/windows/win32/msi/uninstall-registry-key",
            "https://learn.microsoft.com/windows/win32/msi/standard-installer-command-line-options",
            "https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.management/checkpoint-computer",
            "https://learn.microsoft.com/en-us/windows/application-management/provisioned-apps-windows-client-os",
        ],
    }
    package = {"format": "ferrum-machina-package", "schema": 1, "name": "FM Debloat Modern",
               "version": PACKAGE_VERSION, "commands": [command], "procedures": []}
    text = json.dumps(package, ensure_ascii=False, indent=2) + "\n"
    if len(text.encode("utf-8")) > 4 * 1024 * 1024:
        sys.exit("pacchetto oltre 4 MiB")
    if not re.match(r"^[a-z0-9._-]{1,120}$", command["id"]):
        sys.exit("id non valido")
    OUT.write_text(text, encoding="utf-8")
    print(f"OK: {OUT.relative_to(ROOT)} - DB {db['version']} ({len(db['entries'])} voci), "
          f"comando {len(script.encode('utf-8')) // 1024} KiB, pacchetto {len(text.encode('utf-8')) // 1024} KiB")


if __name__ == "__main__":
    main()
