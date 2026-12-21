# M04 — 8 dicembre 2026

Aggiornamento: M04 approvata dal proprietario, autorizzato consolidamento ordinario e successiva implementazione M05. Il collaudo pendente indicato sotto descrive lo stato della precedente consegna; regressioni XP/USB restano distinte.

- Il proprietario ha completato e approvato il collaudo M03 R2. Consolidato senza riscrivere la cronologia: main da M02 `9ccf29d` contiene ora M03 locale `becd81b` e R2 `87f146caa4f9a2f423d19b775a78fe75bad88767`. Push ordinario; HEAD/main, origin/main dopo fetch e ls-remote concordavano. Creato `feature/m04-catalog` da questo checkpoint.
- Cataloghi esterni UTF-8 validati, ricerca locale Unicode, compatibilità esplicita, procedure ordinate e segnalazione esclusioni. Riutilizzati griglia, collisioni, duplicati e persistenza M03, con importazione generica di snapshot indipendenti. Banco/drag/compattazione approvati preservati; ShellExecuteW e salvataggio atomico non modificati.
- Quattro comandi informativi, due procedure; fonti e schema in [M04_CATALOG.md](M04_CATALOG.md). Nessun comando avviato durante caricamento o test. Esegui disabilitato; M05 non iniziata.
- Build Windows i386 riuscita con Lazarus 4.8/FPC 3.2.2/LCL Win32; solo warning preesistente MainFormOnTaskBar non portabile.
- Controllo PE rapido: i386, sottosistema GUI 4.0, nove DLL Windows; nessuna dipendenza runtime da installare. Non equivale a prova runtime XP.
- Superati `fm_catalog_tests`, `fm_board_tests`, `fm_board_refinement_tests`, esclusivamente console. Coperti errori/mancanti, UTF-8/BOM, ID duplicati, parametri, ricerca in cinque campi, versioni/famiglie, procedure parziali, importazione senza applicazioni parziali, duplicati, indipendenza dal catalogo, riapertura con stato compatto/note/esiti/coordinate e regressioni M03. Test 50 card: 112.007 byte, circa 62 ms sul sistema di sviluppo.
- Riproduzione rapida: `scripts/test-catalog.ps1 -Build`; pacchetto: `scripts/package-m04.ps1`. Nessun test GUI, desktop o screenshot. Nuove prove in directory dedicate sotto build, senza cancellare dati precedenti.
- Portable: `C:\Users\be_fr\ITHelper\dist\Ferrum Machina M04\FerrumMachina.exe`, con Catalogo, LEGGIMI e SHA256. Dati in Lavorazioni, nessuna dipendenza runtime aggiunta.

## Collaudo manuale del proprietario

1. Lavorazione Windows 11: ricercare per titolo, testo, parole chiave e sintomo; importare un comando, rifiutare/confermare un duplicato e importare la procedura informativa.
2. Lavorazione XP: whoami visibile in grigio, motivo leggibile e importazione disabilitata; procedura importa solo ver con segnalazione. Mac: solo voci Mac, multilinea su Snow Leopard; versione non elencata disabilitata.
3. Salvare card modificate/compatte; aggiornare o rimuovere una voce JSON e riaprire: ricerca aggiornata, card esistenti invariate. Caricare anche una lavorazione M02/M03.
4. Su copia di prova, rimuovere/corrompere un catalogo o introdurre un riferimento mancante: messaggio chiaro, altri file validi e lavorazioni esistenti disponibili.

Residui: collaudo GUI M04 e regressioni runtime XP/USB pendenti; catalogo volutamente piccolo, versioni non documentate escluse. Compatibilità dei comandi separata dal supporto runtime macOS di FM, che resta fuori dal task. Nessun commit, push o merge M04.
