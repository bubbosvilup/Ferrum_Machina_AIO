#!/usr/bin/env python3
"""Controlla tutti i pacchetti FMP dell'Arsenal secondo FMP_FORMAT.md (schema 1).

Uso: python3 tools/check_fmp.py

Struttura, campi obbligatori e tipi, ID univoci, segnaposto {{id}} dichiarati, riferimenti
delle procedure, versioni compatibili, limiti di dimensione e voce in INDEX.md.
Solo libreria standard, nessun comando eseguito.
"""
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
ID_RE = re.compile(r"^[a-z0-9._-]{1,120}$")
PLACEHOLDER_RE = re.compile(r"\{\{([^{}]*)\}\}")
CATEGORIES = {"diagnostic", "repair", "optimization", "cleanup", "configuration", "critical"}
WIN_VERSIONS = {"XP", "Vista", "7", "8", "8.1", "10", "11"}
ROOT_KEYS = {"format", "schema", "name", "version", "commands", "procedures"}
CMD_KEYS = {"id", "title", "description", "category", "command", "terminal", "os_family", "os_versions",
            "prerequisites", "requires_admin", "requires_internet", "risk", "keywords", "symptoms", "parameters"}
PROC_KEYS = {"id", "name", "description", "os_family", "os_versions", "command_ids"}
NATIVE = {"system_drive", "windows_dir", "system_dir", "temp_dir", "app_dir", "user_profile"}
CATEGORY_DIR = {"diagnostic": "Diagnostica", "repair": "Riparazione", "optimization": "Ottimizzazione",
                "cleanup": "Pulizia", "configuration": "Configurazione", "critical": "OperazioniCritiche"}


def strings(value, allow_empty=True):
    return isinstance(value, list) and all(isinstance(s, str) and s.strip() for s in value) and (allow_empty or value)


def check_package(path):
    errs = []
    raw = path.read_bytes()
    if len(raw) > 4 * 1024 * 1024:
        errs.append("oltre 4 MiB")
    pkg = json.loads(raw.decode("utf-8-sig"))
    if set(pkg) != ROOT_KEYS:
        errs.append(f"campi radice {sorted(pkg)}")
    if pkg.get("format") != "ferrum-machina-package" or pkg.get("schema") != 1 or isinstance(pkg.get("schema"), bool):
        errs.append("format/schema")
    for k in ("name", "version"):
        if not isinstance(pkg.get(k), str) or not pkg[k].strip():
            errs.append(f"{k} vuoto")
    ids = set()
    commands = {}
    for c in pkg.get("commands", []):
        where = f"comando {c.get('id')}"
        extra = set(c) - CMD_KEYS - {"sources"}
        missing = CMD_KEYS - set(c)
        if extra or missing:
            errs.append(f"{where}: campi extra {sorted(extra)} mancanti {sorted(missing)}")
            continue
        if not isinstance(c["id"], str) or not ID_RE.match(c["id"]):
            errs.append(f"{where}: id non valido")
        if c["id"] in ids:
            errs.append(f"{where}: id duplicato")
        ids.add(c["id"])
        commands[c["id"]] = c
        for k in ("title", "description", "command"):
            if not isinstance(c[k], str) or not c[k].strip():
                errs.append(f"{where}: {k} vuoto")
        if c["category"] not in CATEGORIES:
            errs.append(f"{where}: categoria {c['category']}")
        if c["os_family"] != "Windows" or c["terminal"] not in ("cmd", "powershell"):
            errs.append(f"{where}: os_family/terminal")
        if not strings(c["os_versions"], False) or any(v not in WIN_VERSIONS for v in c["os_versions"]):
            errs.append(f"{where}: os_versions")
        for k in ("prerequisites", "keywords", "symptoms"):
            if not strings(c[k]):
                errs.append(f"{where}: {k}")
        for k in ("requires_admin", "requires_internet", "risk"):
            if not isinstance(c[k], bool):
                errs.append(f"{where}: {k} non booleano")
        if "sources" in c and not strings(c["sources"], False):
            errs.append(f"{where}: sources vuoto o non valido")
        params = {}
        for p in c["parameters"]:
            if set(p) != {"name", "description", "required", "default"} or not ID_RE.match(str(p.get("name"))) \
                    or not isinstance(p.get("required"), bool) or not isinstance(p.get("default"), str):
                errs.append(f"{where}: parametro non valido {p}")
            params[p.get("name")] = p
        for token in PLACEHOLDER_RE.findall(c["command"]):
            if ID_RE.match(token) and token not in params:
                errs.append(f"{where}: segnaposto {{{{{token}}}}} non dichiarato")
        cat_dir = CATEGORY_DIR.get(c["category"])
        if not pkg["procedures"] and cat_dir and path.parent.name != cat_dir:
            errs.append(f"{where}: categoria {c['category']} ma file in {path.parent.name}")
    for p in pkg.get("procedures", []):
        where = f"procedura {p.get('id')}"
        if set(p) != PROC_KEYS:
            errs.append(f"{where}: campi {sorted(p)}")
            continue
        if not ID_RE.match(p["id"]) or p["id"] in ids:
            errs.append(f"{where}: id non valido o duplicato")
        ids.add(p["id"])
        if not strings(p["os_versions"], False) or not strings(p["command_ids"], False):
            errs.append(f"{where}: os_versions/command_ids")
        for cid in p["command_ids"]:
            c = commands.get(cid)
            if c is None:
                errs.append(f"{where}: comando {cid} non incluso (pacchetto non autosufficiente)")
            elif c["os_family"] != p["os_family"] or not set(c["os_versions"]) & set(p["os_versions"]):
                errs.append(f"{where}: comando {cid} incompatibile")
    return pkg, errs


def main():
    files = sorted(ROOT.glob("Windows/**/*.fmp")) + sorted(ROOT.glob("macOS/**/*.fmp")) + sorted(ROOT.glob("Procedure/**/*.fmp"))
    index = (ROOT / "INDEX.md").read_text(encoding="utf-8")
    failed = 0
    for f in files:
        rel = f.relative_to(ROOT).as_posix()
        try:
            pkg, errs = check_package(f)
        except (ValueError, KeyError, TypeError) as exc:
            pkg, errs = None, [f"illeggibile: {exc}"]
        if f"]({rel})" not in index:
            errs.append("assente da INDEX.md")
        status = "OK" if not errs else "ERRORE"
        print(f"{status}: {rel}" + (f" ({pkg['name']} {pkg['version']})" if pkg else ""))
        for e in errs:
            print(f"   - {e}")
        failed += bool(errs)
    print(f"Pacchetti controllati: {len(files)}, con errori: {failed}")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
