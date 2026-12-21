# M03 — completamento, 8 dicembre 2026

- Protocollo aggiornato in AGENTS.md: niente Computer Use, desktop, input simulato, screenshot o avvio GUI; collaudo manuale al proprietario.
- Dopo fetch, main e origin/main coincidono con M02 `9ccf29de61f87909e143d9614265c382dd5ce955`. Il checkpoint M03 disponibile è locale, `becd81b0a83921910a52084038808ade89f54a5e`, su feature/m03-workspace. Creato feature/m03-completion da quest'ultimo per preservare M03; main/remote invariati.
- Duplicati con conferma, rimozione e annullamento erano già implementati. Corretto soltanto il rilevamento di duplicati interni allo stesso gruppo, prima di qualsiasi importazione parziale.
- Rafforzati i test: ripristino di tutti i campi della card tranne il timestamp aggiornato, rilettura effettiva da disco del checkpoint di rimozione, conservazione dello storico e consumo dell'annullamento.
- Build Windows i386 riuscita. Passati una volta i tre programmi console: fm_storage_tests, fm_jobs_tests, fm_board_tests, tramite scripts/test-headless.ps1. Nessun test LCL/GUI eseguito.
- Prova automatica 50 card con note da 1 KiB: 112.007 byte, circa 62 ms sul sistema di sviluppo. Limite 1 MiB mantenuto.
- Analisi PE rapida: i386, GUI 4.0, 450 import in nove DLL di Windows; nessun runtime esterno allegato. Non è un collaudo XP.
- Portable: `C:\Users\be_fr\ITHelper\dist\Ferrum Machina M03\FerrumMachina.exe`, 2.054.144 byte. SHA256 nel file della distribuzione. Dati preesistenti non cancellati.

## Collaudo residuo del proprietario

- Rifiutare e poi confermare un duplicato: nessuna importazione al rifiuto, istanze indipendenti alla conferma.
- Annullare la conferma di rimozione, poi rimuovere e ripristinare: comando, note, esito e coordinate devono tornare uguali; storico conservato.
- Dopo una rimozione, chiudere/riaprire e annullare. Se lo spazio originale è occupato, l'annullamento deve restare disponibile: spostare l'occupante e riprovare.

I collaudi manuali già registrati nella sessione precedente non sono stati ripetuti. XP/USB rimangono pendenti e non bloccanti. Esegui e TXT restano disabilitati come previsto per M03. Nessun commit, push o merge; M04 e M00b non iniziate.
