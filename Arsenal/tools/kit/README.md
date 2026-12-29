# FM Kit di intervento — sorgenti

Strumenti usati attorno a un intervento di reinstallazione o riparazione. I pacchetti FMP sono **generati**: non modificarli a mano.

| File | Ruolo |
|---|---|
| `common.ps1` | Funzioni condivise (conferme s/n, dimensioni leggibili, scelta destinazione, strumenti di sistema a 64 bit). Incorporate al posto del marcatore `# __FM_COMMON__`. |
| `FM_Sicurezza_Pre_Intervento.ps1` | Motore dello strumento «Sicurezza pre-intervento». |
| `FM_Salvataggio_Dati.ps1` | Motore dello strumento «Salvataggio dati». |
| `build_fmp.py` | Incorpora `common.ps1` nei motori e scrive i due pacchetti FMP. |
| `tests/Kit.Tests.ps1` | Collaudo delle funzioni pure e della sintassi dei pacchetti (eseguibile con pwsh su Linux). |

## Rigenerare

```
python3 tools/kit/build_fmp.py
pwsh -NoProfile -File tools/kit/tests/Kit.Tests.ps1
```

I file escono in `Windows/OperazioniCritiche/FM_Sicurezza_Pre_Intervento.fmp` e `Windows/Configurazione/FM_Salvataggio_Dati.fmp`.

## FM Sicurezza pre-intervento

Prima di un intervento con riavvii (firmware, BIOS, riparazioni):

1. Legge lo stato di **Secure Boot** (sola lettura).
2. Elenca i volumi cifrati con **BitLocker**.
3. Se BitLocker è attivo offre di **sospenderlo per N riavvii** (`Suspend-BitLocker -RebootCount N`): il PC riparte senza chiedere la chiave e BitLocker riprende da solo dopo i riavvii indicati.
4. Segnala i volumi **senza protettore TPM**, che chiederebbero comunque la chiave: per quelli serve avere pronta la chiave di ripristino, la sospensione non basta.

Non disattiva nulla in modo permanente. Su edizioni senza i cmdlet BitLocker legge lo stato da WMI e indica il comando manuale. Richiede amministratore.

## FM Salvataggio dati

Copia i dati del cliente su chiavetta o disco esterno prima di reinstallare. Controlla lo spazio, chiede di chiudere browser e Outlook se aperti ed **elenca in rosso e nel riepilogo ciò che non è riuscito a copiare**. **Sola lettura sull'origine**: copia (robocopy senza `/MIR`), non sposta e non cancella.

Menu a scelta, con rilevamento dei contenuti reali (le cartelle vuote non vengono preselezionate):

- **Driver di terze parti**: solo gli `oem*.inf` (`pnputil /export-driver *`), non i driver inbox di Windows, con CSV e istruzioni di ripristino.
- **Desktop, Documenti, Immagini, Video, Musica, Download**: conteggio file e dimensione mostrati; preselezione solo se non vuote.
- **Preferiti ed estensioni browser** (Chrome, Edge, Firefox): copia del profilo (preferiti, estensioni, autofill, archivio password cifrato) ed elenco leggibile delle estensioni.
- **Posta Outlook**: firme, elenco degli account configurati (senza password) e, a richiesta, gli archivi PST/OST.

### Password — scelta di progetto

Lo strumento **non decifra** le password salvate: un dump in chiaro è la tecnica degli info-stealer, viene messo in quarantena dagli antivirus e, per Chrome/Edge, non sarebbe nemmeno reimportabile (le password sono cifrate con una chiave legata all'account Windows di quel PC). La migrazione avviene così:

- **Firefox**: le password si trasferiscono con il profilo copiato (`logins.json` + `key4.db`).
- **Chrome/Edge**: lo script apre l'**esportazione password integrata** del browser (`chrome://password-manager`), che chiede l'identità di Windows; il tecnico salva il CSV sulla chiavetta e lo reimporta sul PC nuovo, poi lo elimina.

Il collaudo reale su PC resta del proprietario.
