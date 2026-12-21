# M05 — esecuzione e parametri

Riferimento: PROJECT_SPECIFICATION.md §4.8–4.9, invariata. Un solo comando/card
alla volta, solo con Esegui. Nessuna esecuzione automatica delle procedure o al
caricamento. macOS bloccato fino a M00b.

## Preparazione Windows

- Comando singolo CMD: ShellExecuteW/open con interprete assoluto da GetSystemDirectoryW,
  parametri `/D /V:OFF /S /K "comando"`, directory wide separata. Il testo arriva
  sulla command line UTF-16, senza passaggio per clipboard o shell intermedie.
- CMD multilinea: batch a nome GUID in `Esecuzioni` nella distribuzione, creato
  senza sovrascrittura, sincronizzato prima dell'avvio e richiamato mediante percorso
  assoluto quotato. Sintassi batch, quindi `%%` nelle variabili FOR. Win10/11: UTF-8
  senza BOM, codepage 65001 impostata solo nella nuova console; legacy: OEM nativa,
  conversione senza best fit e blocco in presenza di caratteri non rappresentabili.
  Il batch si interrompe con messaggio se non può impostare la codepage. Nessuna
  modifica globale. I file restano per consultazione, senza cancellazione automatica.
- Windows PowerShell, se l'eseguibile è presente: `-NoLogo -NoProfile -NoExit
  -EncodedCommand`, payload Base64 UTF-16LE. Nessun ExecutionPolicy Bypass e nessuna
  modifica delle policy. Le protezioni del sistema possono comunque bloccare il comando.
- requires_admin su Vista+: singolo comando con runas tramite ShellExecuteExW, per
  distinguere ERROR_CANCELLED/1223. FM non viene elevata. Su XP si controlla il token
  amministrativo corrente; con account standard l'avvio è bloccato, senza raccogliere
  credenziali o presumere UAC. Nessun handle di processo o output da gestire.

## Parametri e controlli

I parametri M04 rimangono oggetti name/description/required/default e segnaposto
`{{nome}}`. Su nuova importazione Windows si risolvono, se rappresentabili:
system_drive (radice dell'unità Windows), windows_dir, system_dir, temp_dir, app_dir.
Valori da API native; non da un percorso C: prefissato. user_profile viene solo
proposto al tecnico tramite dialogo: il profilo di FM non viene assunto come cliente.
Altri parametri obbligatori richiedono inserimento manuale; gli opzionali possono
usare default. Nessuna scelta automatica di altri dischi, installazioni o profili.

FM inserisce letterali quotati: doppi apici CMD, singoli apici PowerShell con escape
degli apostrofi. Collocare i segnaposto fuori dalle virgolette del template. Parametri
CMD contenenti percentuali, doppi apici o controlli sono bloccati, non corretti
silenziosamente. I comandi modificati restano sempre nel testo corrente della card.

Campi aggiuntivi opzionali nelle card schema 1: parameter_values (oggetto di stringhe),
resolved_command (testo generato all'importazione), adaptation_context (macchina,
OS, profilo e directory FM). Conservati nei normali snapshot/backup e ripristini.
Caricare una lavorazione non riadatta alcun percorso. Un contesto differente richiede
verifica esplicita del testo, mantenendo i valori originali. Se un parametro salvato
non è più valido, il tecnico reinserisce il segnaposto nella card per correggerlo
esplicitamente; non si riscrive un comando già personalizzato.

Prima dell'avvio: compatibilità sia con OS lavorazione sia con OS effettivo rilevato
localmente (RtlGetVersion dinamica), interprete presente, testo non vuoto, parametri
obbligatori risolti e directory disponibili. Versione non rilevata o metadati DEMO
incompleti bloccano. Nella build i386 API e interpreti seguono la vista Windows a 32 bit.

Prerequisiti: `interpreter` controllato automaticamente; `file:percorso` e
`directory:percorso` verificati localmente, con eventuali segnaposto risolti dai valori
della card. Percorsi UNC non sondati automaticamente. Ogni altro testo è esplicitamente
NON verificato e richiede conferma del tecnico. requires_internet viene segnalato,
senza rilevazione o connessioni di FM. High/critical, comando modificato o contesto
cambiato richiedono conferma con comando completo in una finestra scorrevole.

## Storico e limiti

Eventi append-only nel JSON: execution_blocked, execution_requested, execution_started,
execution_failed; campi at, instance_id, request_id, command, interpreter,
elevation_requested, detail. Richiesta salvata prima di chiamare la shell; se il
salvataggio fallisce, nessun avvio. Il risultato della shell viene aggiunto separatamente.
Se quest'ultimo salvataggio fallisce, resta in memoria e il tecnico viene avvisato
di non ripetere il comando per ritentare il salvataggio. I quattro esiti manuali non cambiano.
Annullare un dialogo preventivo non avvia nulla; rifiutare UAC produce un errore registrato.

ShellExecute accettata non certifica avvio completo dell'interprete, superamento delle
policy, risultato o completamento del comando. Nessun output acquisito. Terminali
visibili, prompt, glifi e UAC richiedono collaudo del proprietario. Un `exit` esplicito
può chiudere il terminale. Limiti: 64 KiB di testo, 8.000 unità UTF-16 nella command line
CMD singola, 30.000 caratteri nei parametri PowerShell; batch CMD su distribuzione
locale, senza percentuali nel percorso. I percorsi lunghi non sono certificati per XP.

Fonti API/formati: [ShellExecuteW](https://learn.microsoft.com/en-us/windows/win32/api/shellapi/nf-shellapi-shellexecutew),
[ShellExecuteExW](https://learn.microsoft.com/en-us/windows/win32/api/shellapi/nf-shellapi-shellexecuteexw),
[IsUserAnAdmin](https://learn.microsoft.com/en-us/windows/win32/api/shlobj_core/nf-shlobj_core-isuseranadmin),
[WideCharToMultiByte](https://learn.microsoft.com/en-us/windows/win32/api/stringapiset/nf-stringapiset-widechartomultibyte),
[CMD](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/cmd),
[chcp](https://learn.microsoft.com/en-us/windows-server/administration/windows-commands/chcp),
[PowerShell.exe](https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_powershell_exe?view=powershell-5.1).
