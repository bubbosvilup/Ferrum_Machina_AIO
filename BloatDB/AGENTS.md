# Regole BloatDB

- Leggere SCHEMA.md e schema.json. Il repository contiene dati JSON, documentazione e strumenti di manutenzione (`tools/`) che non vengono mai eseguiti sui PC dei clienti.
- Ricercare fonti OEM, Microsoft, progetti tecnici e forum; ricavare gli identificativi da evidenze (output di `Get-AppxPackage`, chiavi Uninstall, script pubblici), non dal solo nome commerciale. Riprendere da progetti terzi solo gli identificativi, citandoli tra le fonti.
- Niente seriali, dati cliente, inventari individuali, credenziali o token.
- Classificare prudentemente: preselezionare solo `promotion` e `optional_app` senza effetti collaterali rilevanti. Utility hardware, antivirus e integrazioni Windows restano manuali. Ogni voce deve spiegare cosa fa, cosa si perde e quando non rimuovere.
- Prefissi desktop solo per prodotti con nome variabile, sempre con publisher esatto; mai nomi di produttore.
- Conservare gli ID. Eseguire `python3 tools/build.py` (con `--version` per una release), aggiornare CHANGELOG.md e pubblicare sorgenti e aggregato in un singolo commit, senza force push.
- Non dichiarare collaudi non svolti: il collaudo reale lo esegue il proprietario.
