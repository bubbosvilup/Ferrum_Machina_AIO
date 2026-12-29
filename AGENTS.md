# Regole per gli agenti — Ferrum Machina AIO

Valgono le regole della cartella in cui si lavora: [App/AGENTS.md](App/AGENTS.md), [Arsenal/AGENTS.md](Arsenal/AGENTS.md), [BloatDB/AGENTS.md](BloatDB/AGENTS.md), [StartupDB/AGENTS.md](StartupDB/AGENTS.md). In più:

- Un solo repository: niente riferimenti ai vecchi repository separati, usare percorsi relativi (`../BloatDB`, `../Arsenal`).
- Gli URL dei database usati dai client sono fissi: `https://raw.githubusercontent.com/bubbosvilup/Ferrum_Machina_AIO/main/BloatDB/database.json` e `.../StartupDB/database.json`. Spostare o rinominare quei file rompe gli aggiornamenti online dei pacchetti già importati.
- Ordine di rigenerazione dopo una modifica a un database o a un motore: `BloatDB/tools/build.py` e `StartupDB/tools/build.py` → `Arsenal/tools/debloat/build_fmp.py` e `Arsenal/tools/avvio/build_fmp.py`, `Arsenal/tools/update/build_fmp.py`, `Arsenal/tools/collaudo/build_fmp.py`, `Arsenal/tools/report/build_fmp.py` → `Arsenal/tools/setup/build_fmp.py` e `Arsenal/tools/tagliando/build_fmp.py` (procedure che li includono; entrambe includono Update Manager e Report finale, il Tagliando anche la Radiografia) → `tools/verifica.sh`.
- Pubblicare sorgenti e file generati nello stesso commit; aggiornare `Arsenal/INDEX.md` e i CHANGELOG.
- Protocollo a basso consumo: nessun Computer Use, nessuna GUI, nessun comando di manutenzione reale. I collaudi su PC reali restano del proprietario; non dichiararli svolti.
