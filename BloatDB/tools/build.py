#!/usr/bin/env python3
"""Valida i file sorgente di BloatDB e genera database.json.

Uso:
  python3 tools/build.py              valida e rigenera database.json
  python3 tools/build.py --check      valida soltanto (database.json deve essere aggiornato)
  python3 tools/build.py --version X  imposta la versione X in tutti i file, poi rigenera

Richiede soltanto la libreria standard; se `jsonschema` e' installato
viene eseguita anche la validazione formale contro schema.json.
"""
import argparse
import json
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
DB_DIR = ROOT / "Database"
AGGREGATE = ROOT / "database.json"
SCHEMA_FILE = ROOT / "schema.json"

FORMAT = "ferrum-machina-bloatdb"
SCHEMA = 2
MAX_BYTES = 4 * 1024 * 1024
MAX_ENTRIES = 5000
ID_RE = re.compile(r"^[a-z0-9._-]{1,120}$")
VERSION_RE = re.compile(r"^[0-9]+\.[0-9]+\.[0-9]+$")
CATEGORIES = {"promotion", "optional_app", "oem_utility", "security_trial",
              "windows_integration", "hardware_utility"}
RECOMMENDABLE = {"promotion", "optional_app"}
ENTRY_KEYS = ["id", "name", "category", "match", "scope", "recommended", "reason", "warning", "sources"]
MATCH_KEYS = ["appx_names", "desktop_names", "desktop_name_prefixes", "publishers"]
SCOPE_KEYS = ["os_versions", "manufacturers", "families", "models"]
# Prefissi troppo generici: un prefisso deve identificare un prodotto, non un produttore.
GENERIC_PREFIXES = {"hp", "dell", "lenovo", "asus", "acer", "msi", "samsung", "microsoft",
                    "windows", "intel", "amd", "nvidia", "realtek", "toshiba", "fujitsu",
                    "huawei", "lg", "dynabook", "google", "apple", "adobe"}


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
    if not isinstance(e, dict) or list(sorted(e)) != sorted(ENTRY_KEYS):
        raise Fail(f"{where}: campi attesi {ENTRY_KEYS}, trovati {list(e) if isinstance(e, dict) else e}")
    eid = e["id"]
    if not isinstance(eid, str) or not ID_RE.match(eid):
        raise Fail(f"{where}: id non valido {eid!r}")
    where = f"{where} [{eid}]"
    if not isinstance(e["name"], str) or not (1 <= len(e["name"]) <= 256):
        raise Fail(f"{where}: name non valido")
    if e["category"] not in CATEGORIES:
        raise Fail(f"{where}: category non valida")
    if not isinstance(e["recommended"], bool):
        raise Fail(f"{where}: recommended deve essere booleano")
    if e["recommended"] and e["category"] not in RECOMMENDABLE:
        raise Fail(f"{where}: categoria {e['category']} non puo' essere consigliata")
    if not isinstance(e["reason"], str) or not (1 <= len(e["reason"]) <= 1024):
        raise Fail(f"{where}: reason non valida")
    if not isinstance(e["warning"], str) or len(e["warning"]) > 1024:
        raise Fail(f"{where}: warning non valido")
    m = e["match"]
    if not isinstance(m, dict) or sorted(m) != sorted(MATCH_KEYS):
        raise Fail(f"{where}: match deve contenere esattamente {MATCH_KEYS}")
    for k in MATCH_KEYS:
        check_strings(f"{where}.match.{k}", m[k], 5 if k == "desktop_name_prefixes" else 1)
    for p in m["desktop_name_prefixes"]:
        if p.lower().strip(" -_.") in GENERIC_PREFIXES:
            raise Fail(f"{where}: prefisso troppo generico {p!r}")
    desktop = bool(m["desktop_names"] or m["desktop_name_prefixes"])
    if desktop and not m["publishers"]:
        raise Fail(f"{where}: le identita' desktop richiedono almeno un publisher")
    if m["publishers"] and not desktop:
        raise Fail(f"{where}: publisher senza nomi desktop")
    if not (m["appx_names"] or desktop):
        raise Fail(f"{where}: nessuna identita'")
    for a in m["appx_names"]:
        if "_" in a or " " in a:
            raise Fail(f"{where}: nome AppX non deve essere versionato ne' contenere spazi: {a!r}")
    s = e["scope"]
    if not isinstance(s, dict) or sorted(s) != sorted(SCOPE_KEYS):
        raise Fail(f"{where}: scope deve contenere esattamente {SCOPE_KEYS}")
    if not s["os_versions"] or any(v not in ("10", "11") for v in s["os_versions"]) or len(set(s["os_versions"])) != len(s["os_versions"]):
        raise Fail(f"{where}: os_versions non valido")
    for k in ("manufacturers", "families", "models"):
        check_strings(f"{where}.scope.{k}", s[k])
    if (s["families"] or s["models"]) and not s["manufacturers"]:
        raise Fail(f"{where}: famiglia/modello richiedono un produttore esplicito")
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


def formal_validation(doc, where):
    try:
        import jsonschema
    except ImportError:
        return False
    schema = json.loads(SCHEMA_FILE.read_text(encoding="utf-8"))
    errors = sorted(jsonschema.Draft202012Validator(schema).iter_errors(doc), key=lambda x: list(x.path))
    if errors:
        raise Fail(f"{where}: {errors[0].message} in {list(errors[0].path)}")
    return True


def global_checks(entries):
    ids, appx, desk, pref = {}, {}, {}, {}
    for e in entries:
        if e["id"] in ids:
            raise Fail(f"id duplicato: {e['id']}")
        ids[e["id"]] = e
        m = e["match"]
        for a in m["appx_names"]:
            k = a.lower()
            if k in appx:
                raise Fail(f"AppX {a} presente in {appx[k]} e {e['id']}")
            appx[k] = e["id"]
        for n in m["desktop_names"]:
            for p in m["publishers"]:
                k = (n.lower(), p.lower())
                if k in desk:
                    raise Fail(f"desktop {n} / {p} presente in {desk[k]} e {e['id']}")
                desk[k] = e["id"]
        for x in m["desktop_name_prefixes"]:
            for p in m["publishers"]:
                k = (x.lower(), p.lower())
                if k in pref:
                    raise Fail(f"prefisso {x} / {p} presente in {pref[k]} e {e['id']}")
                pref[k] = e["id"]
    # Sovrapposizioni prefisso/nome esatto con lo stesso publisher: ammesse ma segnalate.
    notes = []
    for (n, p), eid in desk.items():
        for (x, pp), pid in pref.items():
            if p == pp and n.startswith(x) and eid != pid:
                notes.append(f"nota: '{n}' ({eid}) ricade anche nel prefisso '{x}' ({pid})")
    return notes


def dump(doc):
    return json.dumps(doc, ensure_ascii=False, indent=2) + "\n"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true")
    ap.add_argument("--version")
    args = ap.parse_args()
    if args.version and not VERSION_RE.match(args.version):
        sys.exit("versione non valida")
    files = sorted(p for p in DB_DIR.rglob("*.json"))
    all_entries, versions, formal = [], set(), False
    try:
        for f in files:
            doc = load(f)
            rel = f.relative_to(ROOT).as_posix()
            if args.version and not args.check:
                doc["version"] = args.version
                f.write_text(dump(doc), encoding="utf-8")
            check_root(doc, rel)
            formal = formal_validation(doc, rel) or formal
            versions.add(doc["version"])
            all_entries.extend(doc["entries"])
        if len(versions) > 1:
            raise Fail(f"versioni diverse tra i file sorgente: {sorted(versions)}")
        notes = global_checks(all_entries)
        version = versions.pop() if versions else "0.0.0"
        aggregate = {"format": FORMAT, "schema": SCHEMA, "version": version,
                     "entries": sorted(all_entries, key=lambda e: e["id"])}
        check_root(aggregate, "database.json")
        formal_validation(aggregate, "database.json")
        text = dump(aggregate)
        if len(text.encode("utf-8")) > MAX_BYTES:
            raise Fail("database.json supera 4 MiB")
        if args.check:
            current = AGGREGATE.read_text(encoding="utf-8") if AGGREGATE.exists() else ""
            if current != text:
                raise Fail("database.json non e' aggiornato: eseguire tools/build.py")
        else:
            AGGREGATE.write_text(text, encoding="utf-8")
    except (Fail, json.JSONDecodeError) as exc:
        sys.exit(f"ERRORE: {exc}")
    for n in notes:
        print(n)
    print(f"OK: {len(files)} file, {len(all_entries)} voci, versione {version}"
          f"{', validazione jsonschema eseguita' if formal else ''}")


if __name__ == "__main__":
    main()
