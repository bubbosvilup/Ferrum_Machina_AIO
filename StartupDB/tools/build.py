#!/usr/bin/env python3
"""Valida i file sorgente di StartupDB e genera database.json.

Uso:
  python3 tools/build.py              valida e rigenera database.json
  python3 tools/build.py --check      valida soltanto (database.json deve essere aggiornato)
  python3 tools/build.py --version X  imposta la versione X in tutti i file, poi rigenera

Solo libreria standard. Stesse regole del client (FM Controllo avvio).
"""
import argparse
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
DB_DIR = ROOT / "Database"
AGGREGATE = ROOT / "database.json"

FORMAT = "ferrum-machina-startupdb"
SCHEMA = 1
MAX_BYTES = 4 * 1024 * 1024
MAX_ENTRIES = 5000
ID_RE = re.compile(r"^[a-z0-9._-]{1,120}$")
VERSION_RE = re.compile(r"^[0-9]+\.[0-9]+\.[0-9]+$")
EXE_RE = re.compile(r"^[^\\/:*?\"<>|]+\.exe$", re.IGNORECASE)
APPX_RE = re.compile(r"^[A-Za-z0-9.-]+$")
CATEGORIES = {"browser", "communication", "cloud", "media", "gaming", "peripheral", "hardware",
              "oem", "security", "updater", "utility", "pup", "windows"}
ENTRY_KEYS = ["id", "name", "vendor", "category", "safe", "reason", "warning", "match", "sources"]
MATCH_KEYS = ["exe_names", "path_hints", "entry_names", "entry_prefixes", "appx_names"]
# Eseguibili generici: ammessi solo con path_hints che ne identificano la cartella.
GENERIC_EXE = {"update.exe", "updater.exe", "launcher.exe", "setup.exe", "helper.exe", "service.exe",
               "agent.exe", "tray.exe", "client.exe", "app.exe", "main.exe", "monitor.exe", "start.exe",
               "run.exe", "host.exe", "installer.exe", "uninstall.exe", "pcmanager.exe", "ui.exe"}
# Interpreti e launcher di sistema: mai come identita' (si riconoscono solo dal nome della voce).
FORBIDDEN_EXE = {"cmd.exe", "powershell.exe", "pwsh.exe", "rundll32.exe", "wscript.exe", "cscript.exe",
                 "mshta.exe", "explorer.exe", "regsvr32.exe", "conhost.exe", "msiexec.exe", "svchost.exe",
                 "taskhostw.exe", "dllhost.exe", "schtasks.exe", "reg.exe", "javaw.exe", "java.exe"}
GENERIC_PREFIXES = {"microsoft", "windows", "google", "adobe", "intel", "amd", "nvidia", "realtek",
                    "update", "updater", "hp", "dell", "lenovo", "asus", "acer", "samsung"}


class Fail(Exception):
    pass


def no_duplicates(pairs):
    seen = {}
    for k, v in pairs:
        if k in seen:
            raise Fail(f"chiave JSON duplicata: {k!r}")
        seen[k] = v
    return seen


def load(path):
    raw = path.read_bytes()
    if len(raw) > MAX_BYTES:
        raise Fail(f"{path}: supera 4 MiB")
    if raw.startswith(b"\xef\xbb\xbf"):
        raise Fail(f"{path}: BOM UTF-8 non ammesso")
    return json.loads(raw.decode("utf-8"), object_pairs_hook=no_duplicates)


def check_strings(where, values, min_len=1):
    if not isinstance(values, list):
        raise Fail(f"{where}: deve essere un array")
    if len(values) > 64:
        raise Fail(f"{where}: piu' di 64 valori")
    low = set()
    for v in values:
        if not isinstance(v, str) or not (min_len <= len(v) <= 256):
            raise Fail(f"{where}: valore non valido {v!r}")
        if v != v.strip():
            raise Fail(f"{where}: spazi esterni in {v!r}")
        if any(c in v for c in "*?\r\n\t"):
            raise Fail(f"{where}: caratteri jolly o di controllo in {v!r}")
        if v.lower() in low:
            raise Fail(f"{where}: duplicato (case-insensitive) {v!r}")
        low.add(v.lower())


def check_entry(e, where):
    if not isinstance(e, dict) or sorted(e) != sorted(ENTRY_KEYS):
        raise Fail(f"{where}: campi attesi {ENTRY_KEYS}, trovati {list(e) if isinstance(e, dict) else e}")
    eid = e["id"]
    if not isinstance(eid, str) or not ID_RE.match(eid):
        raise Fail(f"{where}: id non valido {eid!r}")
    where = f"{where} [{eid}]"
    for k in ("name", "vendor"):
        if not isinstance(e[k], str) or not (1 <= len(e[k]) <= 256) or e[k] != e[k].strip():
            raise Fail(f"{where}: {k} non valido")
    if e["category"] not in CATEGORIES:
        raise Fail(f"{where}: category non valida")
    if not isinstance(e["safe"], bool):
        raise Fail(f"{where}: safe deve essere booleano")
    if not isinstance(e["reason"], str) or not (1 <= len(e["reason"]) <= 1024):
        raise Fail(f"{where}: reason non valida")
    if not isinstance(e["warning"], str) or len(e["warning"]) > 1024:
        raise Fail(f"{where}: warning non valido")
    if not e["safe"] and not e["warning"]:
        raise Fail(f"{where}: una voce non sicura deve spiegare il rischio in warning")
    if e["category"] == "security" and e["safe"]:
        raise Fail(f"{where}: la sicurezza non puo' essere marcata sicura da spegnere")
    m = e["match"]
    if not isinstance(m, dict) or sorted(m) != sorted(MATCH_KEYS):
        raise Fail(f"{where}: match deve contenere esattamente {MATCH_KEYS}")
    for k in MATCH_KEYS:
        check_strings(f"{where}.match.{k}", m[k], 5 if k == "entry_prefixes" else (3 if k == "path_hints" else 1))
    for x in m["exe_names"]:
        if not EXE_RE.match(x):
            raise Fail(f"{where}: exe_names deve contenere solo nomi di file .exe: {x!r}")
        if x.lower() in FORBIDDEN_EXE:
            raise Fail(f"{where}: {x} e' un launcher di sistema, usare entry_names")
        if x.lower() in GENERIC_EXE and not m["path_hints"]:
            raise Fail(f"{where}: {x} e' generico: servono path_hints")
    for h in m["path_hints"]:
        if not (h.startswith("\\") and h.endswith("\\")):
            raise Fail(f"{where}: path_hints deve essere una cartella tra barre rovesciate: {h!r}")
    if m["path_hints"] and not m["exe_names"]:
        raise Fail(f"{where}: path_hints senza exe_names")
    for p in m["entry_prefixes"]:
        if p.lower().strip(" -_.") in GENERIC_PREFIXES:
            raise Fail(f"{where}: prefisso troppo generico {p!r}")
    for a in m["appx_names"]:
        if not APPX_RE.match(a) or "_" in a:
            raise Fail(f"{where}: nome AppX non valido (niente versione o editore): {a!r}")
    if not (m["exe_names"] or m["entry_names"] or m["entry_prefixes"] or m["appx_names"]):
        raise Fail(f"{where}: nessuna identita'")
    src = e["sources"]
    if not isinstance(src, list) or not (1 <= len(src) <= 16) or len(set(src)) != len(src):
        raise Fail(f"{where}: sources deve avere 1-16 URL univoci")
    for u in src:
        if not isinstance(u, str) or not re.match(r"^https://[^\s]+$", u) or len(u) > 2048:
            raise Fail(f"{where}: URL non valido {u!r}")


def check_root(doc, where):
    if not isinstance(doc, dict) or sorted(doc) != sorted(["format", "schema", "version", "entries"]):
        raise Fail(f"{where}: radice non valida")
    if doc["format"] != FORMAT or doc["schema"] != SCHEMA or isinstance(doc["schema"], bool):
        raise Fail(f"{where}: format/schema errati")
    if not isinstance(doc["version"], str) or not VERSION_RE.match(doc["version"]):
        raise Fail(f"{where}: version non valida")
    if not isinstance(doc["entries"], list) or len(doc["entries"]) > MAX_ENTRIES:
        raise Fail(f"{where}: entries non valide")
    for i, e in enumerate(doc["entries"]):
        check_entry(e, f"{where}#{i}")


def global_checks(entries):
    """Ogni identita' appartiene a una sola voce, cosi' la classificazione non e' ambigua."""
    ids, exe, names, pref, appx = {}, {}, {}, {}, {}
    for e in entries:
        if e["id"] in ids:
            raise Fail(f"id duplicato: {e['id']}")
        ids[e["id"]] = e
        m = e["match"]
        hints = tuple(sorted(h.lower() for h in m["path_hints"])) or ("",)
        for x in m["exe_names"]:
            for h in hints:
                k = (x.lower(), h)
                if k in exe:
                    raise Fail(f"eseguibile {x} {h} presente in {exe[k]} e {e['id']}")
                exe[k] = e["id"]
        for table, key in ((names, "entry_names"), (pref, "entry_prefixes"), (appx, "appx_names")):
            for v in m[key]:
                k = v.lower()
                if k in table:
                    raise Fail(f"{key} {v} presente in {table[k]} e {e['id']}")
                table[k] = e["id"]
    # Un eseguibile senza cartella e lo stesso con cartella in voci diverse: il client applica la voce
    # piu' prudente, ma e' quasi sempre un errore di catalogazione.
    for (x, h), eid in exe.items():
        if h and (x, "") in exe and exe[(x, "")] != eid:
            raise Fail(f"{x}: identita' con e senza path_hints in voci diverse ({exe[(x, '')]}, {eid})")


def dump(doc):
    return json.dumps(doc, ensure_ascii=False, indent=2) + "\n"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--version")
    args = ap.parse_args()
    if args.version and not VERSION_RE.match(args.version):
        sys.exit("versione non valida (X.Y.Z)")
    files = sorted(DB_DIR.rglob("*.json"))
    if not files:
        sys.exit("nessun file in Database/")
    entries, version = [], None
    try:
        for f in files:
            doc = load(f)
            rel = f.relative_to(ROOT)
            if args.version:
                doc["version"] = args.version
                f.write_text(dump(doc), encoding="utf-8")
            check_root(doc, str(rel))
            if version is None:
                version = doc["version"]
            elif doc["version"] != version:
                raise Fail(f"{rel}: versione {doc['version']} diversa da {version}")
            entries.extend(doc["entries"])
        global_checks(entries)
        aggregate = {"format": FORMAT, "schema": SCHEMA, "version": version,
                     "entries": sorted(entries, key=lambda e: e["id"])}
        check_root(aggregate, "database.json")
        text = dump(aggregate)
        if len(text.encode("utf-8")) > MAX_BYTES:
            raise Fail("database.json supera 4 MiB")
    except Fail as exc:
        sys.exit(f"ERRORE: {exc}")
    safe = sum(1 for e in entries if e["safe"])
    if args.check:
        if not AGGREGATE.exists() or AGGREGATE.read_text(encoding="utf-8") != text:
            sys.exit("ERRORE: database.json non aggiornato: eseguire python3 tools/build.py")
        print(f"OK: {len(entries)} voci ({safe} da spegnere, {len(entries) - safe} da lasciare), versione {version}")
        return
    AGGREGATE.write_text(text, encoding="utf-8")
    print(f"OK: database.json {version} - {len(entries)} voci ({safe} da spegnere, "
          f"{len(entries) - safe} da lasciare) da {len(files)} file")


if __name__ == "__main__":
    main()
