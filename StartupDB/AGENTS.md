# Regole StartupDB

- Leggere SCHEMA.md. Solo dati JSON, documentazione e `tools/`, mai eseguiti sui PC dei clienti.
- Ricavare le identità da evidenze (voce `Run`, percorso dell'eseguibile, nome dell'attività, nome AppX), non dal solo nome commerciale; citare le fonti.
- Classificare con prudenza: `safe: true` solo se spento dall'avvio il programma funziona ancora aprendolo a mano e non si perde nulla di importante. Sicurezza, aggiornamenti, sincronizzazione, backup, driver, tasti funzione, ventole, periferiche, stampanti e assistenza remota restano `false`.
- Conservare gli ID. Eseguire `python3 tools/build.py` (con `--version` per una release), aggiornare CHANGELOG.md e pubblicare sorgenti e aggregato nello stesso commit.
- Niente dati cliente, seriali, credenziali o token. Non dichiarare collaudi non svolti.
