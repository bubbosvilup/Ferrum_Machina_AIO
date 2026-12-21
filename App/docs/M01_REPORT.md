# Ferrum Machina — M01

## Checkpoint di partenza

Consolidamento M00a R3 effettuato il 7 dicembre 2026 con commit
`6fb1dd915999ec4d16f6642cd151f46eb9c80145`
(`feat: establish Ferrum Machina Windows foundation`).

Push ordinario su `origin/main` riuscito. Verifica indipendente con
`git ls-remote origin refs/heads/main`: hash coincidente con il commit locale.
Un successivo fetch ha confermato lo stesso checkpoint prima della creazione
del branch locale `feature/m01-main-menu`.

Build i386 e regressioni disponibili M00a superate durante il consolidamento:
vedere `evidence/consolidation-build.log`,
`evidence/consolidation-persistence.log` e
`evidence/consolidation-layout.log`. Regressioni R3 XP SP3 e USB FAT32/exFAT
ancora pendenti; M00b non iniziata.

## Riferimento grafico

Il proprietario ha autorizzato esplicitamente l'implementazione sulla descrizione
testuale approvata anche in assenza del wireframe originale. Gli originali
potranno essere aggiunti dal proprietario in `docs/wireframes`; nessun disegno
è stato ricostruito o presentato come originale.

## Implementazione

Applicazione principale separata `FerrumMachina.exe`, finestra normale con
area client 400×520, minima esterna 320×360. Titolo centrato in alto, NUOVA e
CARICA 220×48 centrati e distanziati verticalmente, spazio libero sotto,
EXIT 80×32 in basso a destra, 0.1.0 e Nicco in basso a sinistra.
Componenti LCL standard, colori di sistema e font Tahoma, senza dipendenze
grafiche nuove. Align dispone titolo, area pulsanti e footer; Anchors mantiene
centratura e margini durante il ridimensionamento.

NUOVA e CARICA hanno handler distinti con messaggi temporanei M02; EXIT
richiama Close. Nessuna lavorazione, persistenza o comando avviato dal menu.
Nome, abbreviazione, versione e autore sono costanti in `fm_identity.pas`.
Non viene importata o duplicata la logica tecnica M00a, non necessaria al menu.

Il punto d'ingresso usa MainFormOnTaskBar e Show come il prototipo tecnico per
rendere esplicita la finestra principale visibile. La prima prova senza queste
impostazioni mostrava un processo con handle, ma nessuna finestra selezionabile
da Computer Use. La build finale è stata verificata visivamente e dal processo
della distribuzione portable.

## File creati e modificati

- Nuovi sorgenti/progetto: `src/FerrumMachina.lpr`, `src/FerrumMachina.lpi`,
  `src/fm_menu.pas`, `src/fm_identity.pas`.
- Nuovo test LCL: `tests/fm_menu_tests.lpr`, `tests/fm_menu_tests.lpi`.
- Build estesa in `scripts/build.ps1`, packaging separato
  `scripts/package-m01.ps1`, attività VS Code aggiornate.
- Documentazione: README, AGENTS, ROADMAP, COMPATIBILITY, M00_REPORT,
  TEST_PLAN, nota wireframes; nuovi M01_REPORT, M01_TEST_PLAN e
  M01_PORTABLE_README. Evidenze M01 in `docs/evidence`.

I sorgenti, progetti e test M00a sono invariati rispetto al checkpoint.
SHA-256 del prototipo ricompilato ancora
`F89A2602014D3790DC9D8B03B5574F35084D482240334C87FCBB52654EEC5C7E`.
Distribuzioni precedenti e dati esistenti preservati.

## Verifiche dell'agente su Windows 11

- Build i386 riuscita con FPC 3.2.2/Lazarus 4.8/LCL Win32.
- Regressioni automatiche M00a persistenza, UTF-8, backup/recupero, errori I/O,
  griglia, TXT e layout/scroll/coordinate superate.
- Test LCL M01 superato a dimensioni iniziali, 320×360, 800×600,
  massimizzata e ripristinata: centratura, dimensioni uguali, nessun taglio o
  sovrapposizione, spazio libero e margini EXIT.
- Computer Use sulla portable: avvio normale, NUOVA con mouse, CARICA con
  Tab/Spazio, focus Tab e Maiusc+Tab, messaggi corretti, ritorno al menu,
  massimizzazione/ripristino, EXIT, secondo avvio e chiusura X nativa.
  Dopo entrambe le chiusure il processo non risultava più attivo.
- Screenshot della finestra effettiva: [m01-menu.jpg](evidence/m01-menu.jpg).

Le prove GUI sono dell'agente, non conferme manuali del proprietario.
Il trascinamento del bordo tramite automazione non ha modificato la misura;
la verifica minima/intermedia si basa sul test LCL, distinta dalla verifica
visiva di massimizzazione/ripristino. Nessun test attribuito a monitor legacy.

Log: `evidence/m01-final-build.log`, `evidence/m01-storage-test.log`,
`evidence/m01-m00-layout-test.log`, `evidence/m01-menu-test.log`.
Nessun errore di compilazione; warning noto MainFormOnTaskBar non portabile
nei programmi GUI Windows. Lazbuild segnala il gestore fppkg senza fpc nel
PATH; il compilatore è passato esplicitamente, tutte le build terminano con
successo e il PATH globale resta invariato.

## PE e distribuzione

PE32 i386, Windows GUI 4.0, 426 import statici, otto DLL OS. Nessun import
aggiunto rispetto alla R3; nessuna DLL o runtime esterno allegato.
[Riepilogo](evidence/m01-pe-summary.json),
[import completi](evidence/m01-pe-imports.txt),
[architettura](evidence/m01-pe-architecture.txt).
Questo controllo non certifica l'esecuzione su XP.

Portable separata, con eseguibile, LEGGIMI.txt e SHA256.txt:

`C:\Users\be_fr\ITHelper\dist\Ferrum Machina M01\FerrumMachina.exe`

Dimensione: **1.928.192 byte**. SHA-256:
`33D9CDBC5C690EF93935FAE98938C6B6D2852260E73095F220FED8310C02D3F7`.
Non firmato. Menu senza accessi alla rete o scrittura di dati operativi.

## Stato e limiti

M01 consegnata per revisione sul branch `feature/m01-main-menu`,
senza commit, push o merge delle modifiche M01. M02 e M00b non iniziate.
Collaudo del proprietario e prove M01 su XP/USB/DPI diversi pendenti.
Regressioni R3 XP SP3 e USB FAT32/exFAT pendenti e non bloccanti per
autorizzazione del proprietario. Nessun nuovo supporto legacy dichiarato.
[Checklist sintetica](M01_TEST_PLAN.md).

## Approvazione del proprietario e consolidamento

Il proprietario dichiara di avere verificato e approvato M01. Autorizza commit,
integrazione e push su main, poi esclusivamente M02 su branch separato.
L?approvazione ? distinta dai collaudi XP/USB pendenti. Il nuovo hash remoto
sar? registrato nel report M02 dopo la verifica effettiva del push.
