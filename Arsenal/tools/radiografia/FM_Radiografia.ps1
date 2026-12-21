# FM Radiografia 1.0 - Windows PowerShell 5.1 - Windows 10/11
# Check-up in sola lettura: sistema, hardware, dischi, batteria, stabilita', driver, sicurezza,
# aggiornamenti, avvio e rete, con lettura ragionata del Registro eventi.
# Nessuna modifica al PC: produce un report HTML interattivo (vista cliente/tecnico) e un JSON.
$ErrorActionPreference = 'Stop'
$FMVersion = '1.0.1'
$FMDays = 30
$FMReportTemplate = '__FM_REPORT_TEMPLATE__'

# --- Base di conoscenza: eventi del Registro --------------------------------------------------
# K = provider normalizzato (senza "Microsoft-Windows-", minuscolo) : ID evento
# S = gravita' base (crit/warn/info/noise), E = numero di occorrenze oltre cui warn diventa crit (0 = mai)
# A = area, T = titolo, M = significato, C = cosa fare, P = campo EventData per separare i gruppi
$FMEventKb = @(
    @{ K = 'kernel-power:41'; D = $true; S = 'warn'; E = 3; A = 'Stabilità'; T = 'Riavvio senza spegnimento corretto'; M = 'Il PC si è riavviato o spento senza la normale procedura: blocco, schermata blu, mancanza di corrente, batteria esaurita o pulsante di accensione tenuto premuto.'; C = 'Se ricorrente: verificare alimentatore/batteria, temperature e schermate blu nella sezione Stabilità.' }
    @{ K = 'eventlog:6008'; D = $true; S = 'warn'; E = 3; A = 'Stabilità'; T = 'Arresto imprevisto registrato'; M = 'Windows ha rilevato al riavvio che lo spegnimento precedente non è stato regolare.'; C = 'Confrontare con riavvii improvvisi e schermate blu.' }
    @{ K = 'wer-systemerrorreporting:1001'; D = $true; S = 'crit'; E = 0; A = 'Stabilità'; T = 'Schermata blu (BSOD)'; M = 'Il sistema è andato in errore critico e si è riavviato.'; C = 'Vedere il codice di arresto nella sezione Stabilità.' }
    @{ K = 'bugcheck:1001'; D = $true; S = 'crit'; E = 0; A = 'Stabilità'; T = 'Schermata blu (BSOD)'; M = 'Il sistema è andato in errore critico e si è riavviato.'; C = 'Vedere il codice di arresto nella sezione Stabilità.' }
    @{ K = 'whea-logger:18'; D = $true; S = 'crit'; E = 0; A = 'Hardware'; T = 'Errore hardware fatale (WHEA)'; M = 'Il processore o la piattaforma hanno segnalato un errore hardware non correggibile.'; C = 'Controllare temperature, overclock/undervolt, BIOS aggiornato, RAM (test memoria) e alimentazione.' }
    @{ K = 'whea-logger:1'; D = $true; S = 'crit'; E = 0; A = 'Hardware'; T = 'Errore hardware fatale (WHEA)'; M = 'Errore hardware non correggibile registrato all''avvio dopo un arresto.'; C = 'Controllare temperature, BIOS, RAM e alimentazione.' }
    @{ K = 'whea-logger:17'; D = $true; S = 'warn'; E = 50; A = 'Hardware'; T = 'Errori PCI Express corretti'; M = 'Un dispositivo PCIe (spesso SSD NVMe, scheda video o Wi-Fi) segnala errori di comunicazione corretti automaticamente.'; C = 'Aggiornare BIOS e driver del chipset; se molto frequenti controllare il dispositivo indicato.' }
    @{ K = 'whea-logger:19'; D = $true; S = 'warn'; E = 10; A = 'Hardware'; T = 'Errori del processore corretti'; M = 'La CPU ha corretto errori interni (cache/bus). Possibili cause: temperature, tensioni, overclock.'; C = 'Verificare raffreddamento, impostazioni BIOS predefinite e aggiornamenti BIOS.' }
    @{ K = 'whea-logger:47'; D = $true; S = 'warn'; E = 10; A = 'Hardware'; T = 'Errori di memoria corretti'; M = 'La RAM ha prodotto errori corretti automaticamente.'; C = 'Eseguire un test della memoria (mdsched o MemTest86); se persistono sostituire il modulo.' }
    @{ K = 'disk:7'; S = 'crit'; E = 0; A = 'Dischi'; T = 'Settori danneggiati sul disco'; M = 'Il disco ha blocchi danneggiati: rischio di perdita dati.'; C = 'Salvare subito i dati del cliente e pianificare la sostituzione del disco.' }
    @{ K = 'disk:51'; S = 'warn'; E = 5; A = 'Dischi'; T = 'Errore durante il paging su disco'; M = 'Errore di lettura/scrittura del file di paging: disco, cavo o controller instabili.'; C = 'Controllare salute del disco e cavi; aggiornare driver del controller.' }
    @{ K = 'disk:11'; S = 'warn'; E = 5; A = 'Dischi'; T = 'Errore del controller disco'; M = 'Il controller ha restituito un errore verso il disco.'; C = 'Verificare cavi/porta, driver del controller e salute del disco.' }
    @{ K = 'disk:153'; S = 'warn'; E = 20; A = 'Dischi'; T = 'Operazioni su disco ripetute'; M = 'Il disco non ha risposto in tempo e Windows ha ripetuto l''operazione: possibile disco lento o in degrado.'; C = 'Controllare salute del disco e firmware; se frequente valutare la sostituzione.' }
    @{ K = 'disk:157'; S = 'info'; E = 0; A = 'Dischi'; T = 'Disco rimosso improvvisamente'; M = 'Un disco è stato scollegato senza rimozione sicura (spesso chiavette o dischi USB).'; C = 'Ignorabile se riguarda dispositivi USB rimossi dall''utente.' }
    @{ K = 'ntfs:55'; S = 'crit'; E = 0; A = 'Dischi'; T = 'File system danneggiato'; M = 'La struttura del file system NTFS risulta corrotta.'; C = 'Salvare i dati ed eseguire chkdsk /f sul volume indicato; verificare la salute del disco.' }
    @{ K = 'ntfs:98'; S = 'warn'; E = 0; A = 'Dischi'; T = 'Volume da controllare'; M = 'Windows ha segnalato che un volume richiede una verifica del file system.'; C = 'Eseguire chkdsk sul volume indicato.' }
    @{ K = 'ntfs:137'; S = 'warn'; E = 5; A = 'Dischi'; T = 'Errore del registro transazioni NTFS'; M = 'Problema nel registro delle transazioni del file system.'; C = 'Eseguire chkdsk; se ricorrente controllare il disco.' }
    @{ K = 'ntfs:140'; S = 'warn'; E = 5; A = 'Dischi'; T = 'Scrittura su disco non completata'; M = 'Il sistema non è riuscito a scrivere dati sul registro delle transazioni: spesso disco o controller instabili.'; C = 'Controllare salute del disco e driver del controller.' }
    @{ K = 'storahci:129'; S = 'warn'; E = 10; A = 'Dischi'; T = 'Reset del dispositivo SATA'; M = 'Il controller SATA ha dovuto reimpostare il disco che non rispondeva.'; C = 'Controllare cavo/porta, firmware del disco e driver del chipset.' }
    @{ K = 'stornvme:11'; S = 'warn'; E = 5; A = 'Dischi'; T = 'Errore del controller NVMe'; M = 'L''SSD NVMe ha segnalato un errore del controller.'; C = 'Aggiornare firmware dell''SSD e BIOS; controllare la salute dell''SSD.' }
    @{ K = 'iastorac:9'; S = 'warn'; E = 5; A = 'Dischi'; T = 'Disco non risponde (Intel RST)'; M = 'Il disco non ha risposto al driver Intel Rapid Storage.'; C = 'Aggiornare il driver Intel RST e controllare il disco.' }
    @{ K = 'iastora:9'; S = 'warn'; E = 5; A = 'Dischi'; T = 'Disco non risponde (Intel RST)'; M = 'Il disco non ha risposto al driver Intel Rapid Storage.'; C = 'Aggiornare il driver Intel RST e controllare il disco.' }
    @{ K = 'volsnap:25'; S = 'warn'; E = 0; A = 'Dischi'; T = 'Copie shadow eliminate'; M = 'Punti di ripristino/copie shadow cancellati, di solito per poco spazio libero.'; C = 'Liberare spazio sul disco di sistema.' }
    @{ K = 'volsnap:36'; S = 'warn'; E = 0; A = 'Dischi'; T = 'Copie shadow interrotte'; M = 'Le copie shadow sono state interrotte per limiti di spazio.'; C = 'Liberare spazio o aumentare lo spazio per la protezione del sistema.' }
    @{ K = 'display:4101'; S = 'warn'; E = 5; A = 'Driver'; T = 'Driver video bloccato e ripristinato'; M = 'Il driver della scheda video ha smesso di rispondere ed è stato riavviato (schermo nero per qualche secondo).'; C = 'Aggiornare il driver video dal sito del produttore del PC o della GPU; verificare temperature.' }
    @{ K = 'nvlddmkm:13'; S = 'warn'; E = 5; A = 'Driver'; T = 'Errore del driver NVIDIA'; M = 'Il driver NVIDIA ha registrato un errore grafico.'; C = 'Aggiornare o reinstallare il driver NVIDIA; verificare temperature e alimentazione.' }
    @{ K = 'nvlddmkm:14'; S = 'warn'; E = 5; A = 'Driver'; T = 'Errore del driver NVIDIA'; M = 'Il driver NVIDIA ha registrato un errore grafico.'; C = 'Aggiornare o reinstallare il driver NVIDIA; verificare temperature e alimentazione.' }
    @{ K = 'nvlddmkm:153'; S = 'warn'; E = 5; A = 'Driver'; T = 'Scheda video NVIDIA reimpostata'; M = 'La GPU NVIDIA ha smesso di rispondere ed è stata reimpostata.'; C = 'Aggiornare il driver; se persiste controllare temperature e alimentazione della GPU.' }
    @{ K = 'kernel-pnp:219'; S = 'warn'; E = 0; A = 'Driver'; T = 'Driver di dispositivo non caricato'; M = 'Un driver non è stato caricato all''avvio.'; C = 'Controllare la sezione Driver e dispositivi; aggiornare il driver indicato.' }
    @{ K = 'driverframeworks-usermode:10111'; S = 'warn'; E = 0; A = 'Driver'; T = 'Dispositivo disattivato da errore del driver'; M = 'Un dispositivo è andato offline perché il suo driver si è bloccato.'; C = 'Aggiornare o reinstallare il driver del dispositivo indicato.' }
    @{ K = 'kernel-processor-power:37'; S = 'warn'; E = 0; A = 'Hardware'; T = 'Processore rallentato dal firmware'; M = 'La velocità della CPU è stata limitata dal firmware, di solito per temperatura o alimentazione.'; C = 'Pulire ventole e dissipatore, controllare pasta termica e alimentatore; verificare il profilo energetico.' }
    @{ K = 'resource-exhaustion-detector:2004'; S = 'warn'; E = 0; A = 'Prestazioni'; T = 'Memoria virtuale quasi esaurita'; M = 'Windows ha esaurito o quasi la memoria disponibile.'; C = 'Individuare il programma che consuma memoria; valutare più RAM o file di paging gestito dal sistema.' }
    @{ K = 'service control manager:7000'; S = 'warn'; E = 0; P = 'param1'; A = 'Servizi'; T = 'Servizio non avviato'; M = 'Un servizio non è riuscito ad avviarsi.'; C = 'Se appartiene a software disinstallato o inutile, si può ignorare o rimuovere il software.' }
    @{ K = 'service control manager:7001'; S = 'warn'; E = 0; P = 'param1'; A = 'Servizi'; T = 'Servizio dipendente non avviato'; M = 'Un servizio non si è avviato perché dipende da un altro servizio fallito.'; C = 'Risolvere prima il servizio da cui dipende.' }
    @{ K = 'service control manager:7009'; S = 'warn'; E = 0; P = 'param2'; A = 'Servizi'; T = 'Servizio troppo lento ad avviarsi'; M = 'Un servizio non ha risposto entro il tempo previsto.'; C = 'Spesso dovuto a disco lento o software di terze parti all''avvio.' }
    @{ K = 'service control manager:7011'; S = 'warn'; E = 0; P = 'param2'; A = 'Servizi'; T = 'Servizio non risponde'; M = 'Un servizio non ha risposto a un comando entro il tempo previsto.'; C = 'Controllare il software a cui appartiene; se ricorrente aggiornarlo o rimuoverlo.' }
    @{ K = 'service control manager:7023'; S = 'warn'; E = 0; P = 'param1'; A = 'Servizi'; T = 'Servizio terminato con errore'; M = 'Un servizio si è chiuso segnalando un errore.'; C = 'Verificare il software a cui appartiene.' }
    @{ K = 'service control manager:7024'; S = 'warn'; E = 0; P = 'param1'; A = 'Servizi'; T = 'Servizio terminato con errore specifico'; M = 'Un servizio si è chiuso con un errore interno.'; C = 'Verificare il software a cui appartiene.' }
    @{ K = 'service control manager:7031'; S = 'warn'; E = 0; P = 'param1'; A = 'Servizi'; T = 'Servizio chiuso in modo imprevisto'; M = 'Un servizio si è bloccato ed è stato riavviato.'; C = 'Se ricorrente aggiornare o reinstallare il software corrispondente.' }
    @{ K = 'service control manager:7034'; S = 'warn'; E = 0; P = 'param1'; A = 'Servizi'; T = 'Servizio chiuso in modo imprevisto'; M = 'Un servizio si è bloccato.'; C = 'Se ricorrente aggiornare o reinstallare il software corrispondente.' }
    @{ K = 'service control manager:7043'; S = 'info'; E = 0; P = 'param1'; A = 'Servizi'; T = 'Servizio lento allo spegnimento'; M = 'Un servizio non si è chiuso in tempo allo spegnimento.'; C = 'Di norma ignorabile; se lo spegnimento è lento verificare il servizio.' }
    @{ K = 'windowsupdateclient:20'; S = 'warn'; E = 0; A = 'Aggiornamenti'; T = 'Installazione di un aggiornamento non riuscita'; M = 'Windows Update non è riuscito a installare un aggiornamento.'; C = 'Riprovare da Windows Update; se persiste usare la risoluzione problemi o il reset di Windows Update.' }
    @{ K = 'security-spp:8198'; S = 'warn'; E = 0; A = 'Licenza'; T = 'Attivazione di Windows non riuscita'; M = 'Il servizio licenze non è riuscito ad attivare Windows.'; C = 'Verificare lo stato della licenza nella sezione Sicurezza.' }
    @{ K = 'user profiles service:1511'; S = 'crit'; E = 0; A = 'Sistema'; T = 'Accesso con profilo temporaneo'; M = 'Windows non ha trovato il profilo dell''utente e ha usato un profilo temporaneo: i file sembrano spariti.'; C = 'Non salvare dati nel profilo temporaneo; ripristinare il profilo (registro ProfileList) prima di altri interventi.' }
    @{ K = 'user profiles service:1515'; S = 'warn'; E = 0; A = 'Sistema'; T = 'Profilo utente ripristinato da backup'; M = 'Il registro del profilo utente è stato ripristinato da una copia di backup.'; C = 'Verificare che le impostazioni dell''utente siano corrette.' }
    @{ K = 'winlogon:4005'; S = 'warn'; E = 0; A = 'Sistema'; T = 'Processo di accesso chiuso in modo imprevisto'; M = 'Il processo di accesso a Windows si è chiuso inaspettatamente.'; C = 'Controllare file di sistema (sfc /scannow) e software che si integrano con l''accesso.' }
    @{ K = 'tcpip:4199'; S = 'warn'; E = 0; A = 'Rete'; T = 'Conflitto di indirizzo IP'; M = 'Un altro dispositivo in rete usa lo stesso indirizzo IP.'; C = 'Controllare le impostazioni IP o il router (DHCP).' }
    @{ K = 'time-service:36'; S = 'info'; E = 0; A = 'Sistema'; T = 'Ora non sincronizzata'; M = 'Windows non riesce a sincronizzare l''orologio da molte ore.'; C = 'Verificare la connessione; se l''ora è sbagliata a ogni avvio controllare la batteria tampone (CMOS).' }
    @{ K = 'time-service:129'; S = 'info'; E = 0; A = 'Sistema'; T = 'Server orario non raggiungibile'; M = 'Il servizio ora non raggiunge il server di sincronizzazione.'; C = 'Normalmente ignorabile se il PC era offline.' }
    @{ K = 'time-service:134'; S = 'info'; E = 0; A = 'Sistema'; T = 'Server orario non risolto'; M = 'Il nome del server orario non è stato risolto.'; C = 'Normalmente ignorabile se il PC era offline.' }
    @{ K = 'dns-client:1014'; S = 'noise'; E = 0; A = 'Rete'; T = 'Risoluzione nomi scaduta'; M = 'Un nome di rete non è stato risolto in tempo.'; C = 'Ignorabile se sporadico.' }
    @{ K = 'distributedcom:10016'; S = 'noise'; E = 0; A = 'Sistema'; T = 'Permessi DCOM'; M = 'Avviso di permessi DCOM presente su quasi tutti i PC Windows.'; C = 'Ignorabile: Microsoft lo considera previsto.' }
    @{ K = 'distributedcom:10010'; S = 'noise'; E = 0; A = 'Sistema'; T = 'Server DCOM non registrato in tempo'; M = 'Un componente DCOM non si è registrato in tempo.'; C = 'Ignorabile se sporadico.' }
    @{ K = 'schannel:36887'; S = 'noise'; E = 0; A = 'Rete'; T = 'Avviso TLS (Schannel)'; M = 'Avviso su una connessione cifrata rifiutata dall''altro lato.'; C = 'Ignorabile.' }
    @{ K = 'schannel:36874'; S = 'noise'; E = 0; A = 'Rete'; T = 'Avviso TLS (Schannel)'; M = 'Una connessione cifrata non ha trovato protocolli comuni.'; C = 'Ignorabile.' }
    @{ K = 'schannel:36888'; S = 'noise'; E = 0; A = 'Rete'; T = 'Avviso TLS (Schannel)'; M = 'Avviso su una connessione cifrata terminata.'; C = 'Ignorabile.' }
    @{ K = 'volmgr:46'; S = 'noise'; E = 0; A = 'Sistema'; T = 'Inizializzazione file di dump non riuscita'; M = 'Messaggio frequente all''avvio, di norma senza conseguenze.'; C = 'Ignorabile se non ci sono schermate blu.' }
)

# --- Codici di arresto (schermate blu) --------------------------------------------------------
$FMBugcheckKb = @{
    0x0A  = @('IRQL_NOT_LESS_OR_EQUAL', 'Driver difettoso o RAM instabile.')
    0x19  = @('BAD_POOL_HEADER', 'Memoria del kernel danneggiata: driver o RAM.')
    0x1A  = @('MEMORY_MANAGEMENT', 'Problema di memoria: testare la RAM, poi driver.')
    0x1E  = @('KMODE_EXCEPTION_NOT_HANDLED', 'Driver che ha generato un''eccezione.')
    0x24  = @('NTFS_FILE_SYSTEM', 'File system o disco danneggiato: chkdsk e salute del disco.')
    0x3B  = @('SYSTEM_SERVICE_EXCEPTION', 'Driver (spesso video o antivirus) o file di sistema.')
    0x50  = @('PAGE_FAULT_IN_NONPAGED_AREA', 'RAM, driver o disco: testare memoria e disco.')
    0x77  = @('KERNEL_STACK_INPAGE_ERROR', 'Lettura dal disco fallita: controllare disco e cavi.')
    0x7A  = @('KERNEL_DATA_INPAGE_ERROR', 'Lettura dal disco fallita: disco in degrado o controller.')
    0x7B  = @('INACCESSIBLE_BOOT_DEVICE', 'Disco di avvio non accessibile: driver storage o impostazioni BIOS (AHCI/RAID).')
    0x7E  = @('SYSTEM_THREAD_EXCEPTION_NOT_HANDLED', 'Driver difettoso.')
    0x7F  = @('UNEXPECTED_KERNEL_MODE_TRAP', 'Spesso hardware: RAM, CPU, surriscaldamento.')
    0x9C  = @('MACHINE_CHECK_EXCEPTION', 'Errore hardware della CPU o della piattaforma.')
    0x9F  = @('DRIVER_POWER_STATE_FAILURE', 'Driver che non gestisce sospensione/ripresa: aggiornare driver e BIOS.')
    0xBE  = @('ATTEMPTED_WRITE_TO_READONLY_MEMORY', 'Driver difettoso.')
    0xC2  = @('BAD_POOL_CALLER', 'Driver difettoso.')
    0xD1  = @('DRIVER_IRQL_NOT_LESS_OR_EQUAL', 'Driver difettoso (spesso rete, Wi-Fi o antivirus).')
    0xEF  = @('CRITICAL_PROCESS_DIED', 'Processo di sistema terminato: file di sistema danneggiati o disco.')
    0xED  = @('UNMOUNTABLE_BOOT_VOLUME', 'Volume di avvio danneggiato: chkdsk e salute del disco.')
    0xF4  = @('CRITICAL_OBJECT_TERMINATION', 'Processo critico terminato: spesso disco in degrado.')
    0xFC  = @('ATTEMPTED_EXECUTE_OF_NOEXECUTE_MEMORY', 'Driver difettoso.')
    0x101 = @('CLOCK_WATCHDOG_TIMEOUT', 'Processore non risponde: BIOS, overclock, CPU.')
    0x109 = @('CRITICAL_STRUCTURE_CORRUPTION', 'Kernel modificato: driver, RAM o software di sicurezza.')
    0x113 = @('VIDEO_DXGKRNL_FATAL_ERROR', 'Driver video.')
    0x116 = @('VIDEO_TDR_FAILURE', 'Scheda video bloccata: driver, temperature o GPU difettosa.')
    0x117 = @('VIDEO_TDR_TIMEOUT_DETECTED', 'Scheda video bloccata: driver o GPU.')
    0x119 = @('VIDEO_SCHEDULER_INTERNAL_ERROR', 'Driver video.')
    0x124 = @('WHEA_UNCORRECTABLE_ERROR', 'Errore hardware: CPU, RAM, temperature, alimentazione o overclock.')
    0x133 = @('DPC_WATCHDOG_VIOLATION', 'Driver bloccato, spesso storage/SSD: aggiornare firmware SSD e driver chipset.')
    0x139 = @('KERNEL_SECURITY_CHECK_FAILURE', 'Driver incompatibile o RAM.')
    0x13A = @('KERNEL_MODE_HEAP_CORRUPTION', 'Driver difettoso (spesso video).')
    0x154 = @('UNEXPECTED_STORE_EXCEPTION', 'Disco o file di sistema: controllare la salute del disco.')
}

$FMDeviceCodes = @{
    1 = 'Configurazione non corretta'; 3 = 'Driver danneggiato o memoria insufficiente'; 10 = 'Il dispositivo non si avvia'
    12 = 'Risorse insufficienti'; 14 = 'Serve un riavvio'; 18 = 'Reinstallare il driver'; 19 = 'Configurazione nel registro danneggiata'
    21 = 'Rimozione in corso'; 22 = 'Dispositivo disattivato'; 24 = 'Dispositivo assente o non funzionante'; 28 = 'Driver non installato'
    29 = 'Disattivato dal firmware'; 31 = 'Il dispositivo non funziona correttamente'; 32 = 'Driver o servizio disattivato'
    37 = 'Il driver non si è inizializzato'; 39 = 'Driver danneggiato o mancante'; 43 = 'Il dispositivo ha segnalato un problema'
    48 = 'Driver bloccato per incompatibilità'; 52 = 'Firma digitale del driver non verificabile'
}

# --- Fine supporto Windows (Home/Pro ; Enterprise/Education) -----------------------------------
$FMLifecycle = @{
    19045 = @('22H2', '2025-10-14', '2025-10-14')
    22000 = @('21H2', '2023-10-10', '2024-10-08')
    22621 = @('22H2', '2024-10-08', '2025-10-14')
    22631 = @('23H2', '2025-11-11', '2026-11-10')
    26100 = @('24H2', '2026-10-13', '2027-10-12')
    26200 = @('25H2', '2027-10-12', '2028-10-10')
}

# --- Struttura del report ---------------------------------------------------------------------
$script:FMSections = New-Object 'System.Collections.Generic.List[object]'
$script:FMEvents = $null
$script:FMNow = Get-Date

function New-FMSection([string]$Id, [string]$Title, [string]$Intro) {
    $s = [pscustomobject]@{ Id = $Id; Title = $Title; Intro = $Intro
        Items = (New-Object 'System.Collections.Generic.List[object]'); Tables = (New-Object 'System.Collections.Generic.List[object]') }
    $script:FMSections.Add($s)
    return $s
}

function Add-FMItem {
    param([object]$Section, [string]$Status, [string]$Title, [string]$Value, [string]$Detail = '', [string]$Advice = '', [bool]$Client = $true)
    $Section.Items.Add([pscustomobject]@{ Status = $Status; Title = $Title; Value = "$Value"; Detail = "$Detail"; Advice = "$Advice"; Client = $Client })
}

function Add-FMTable([object]$Section, [string]$Title, [string[]]$Columns, [object[]]$Rows, [bool]$Client = $false) {
    if (-not $Rows -or $Rows.Count -eq 0) { return }
    $clean = New-Object 'System.Collections.Generic.List[object]'
    foreach ($r in $Rows) { $clean.Add([string[]]@($r | ForEach-Object { "$_" })) }
    $Section.Tables.Add([pscustomobject]@{ Title = $Title; Columns = $Columns; Rows = $clean.ToArray(); Client = $Client })
}

function Format-FMBytes([double]$Bytes) {
    if ($Bytes -ge 1TB) { return ('{0:N1} TB' -f ($Bytes / 1TB)) }
    if ($Bytes -ge 1GB) { return ('{0:N0} GB' -f ($Bytes / 1GB)) }
    if ($Bytes -ge 1MB) { return ('{0:N0} MB' -f ($Bytes / 1MB)) }
    return ('{0:N0} B' -f $Bytes)
}

function Format-FMDate([object]$Date) {
    if ($null -eq $Date -or $Date -isnot [datetime]) { return '' }
    return $Date.ToString('dd/MM/yyyy HH:mm')
}

function Format-FMSpan([timespan]$Span) {
    if ($Span.TotalDays -ge 1) { return ('{0} giorni e {1} ore' -f [int][math]::Floor($Span.TotalDays), $Span.Hours) }
    if ($Span.TotalHours -ge 1) { return ('{0} ore e {1} minuti' -f [int][math]::Floor($Span.TotalHours), $Span.Minutes) }
    return ('{0} minuti' -f [int][math]::Floor($Span.TotalMinutes))
}

function ConvertTo-FMShort([string]$Text, [int]$Max = 400) {
    if (-not $Text) { return '' }
    $t = ($Text -replace '\s+', ' ').Trim()
    if ($t.Length -gt $Max) { $t = $t.Substring(0, $Max) + '...' }
    return $t
}

function Get-FMWorst([string[]]$Statuses) {
    foreach ($s in @('crit', 'warn', 'info', 'ok')) { if ($Statuses -contains $s) { return $s } }
    return 'ok'
}

function Get-FMCim([string]$Class, [string]$Namespace = 'root/cimv2', [string]$Filter = '') {
    $p = @{ ClassName = $Class; Namespace = $Namespace; ErrorAction = 'Stop' }
    if ($Filter) { $p.Filter = $Filter }
    return @(Get-CimInstance @p)
}

function Get-FMEventList([hashtable]$Filter, [int]$Max) {
    try { return @(Get-WinEvent -FilterHashtable $Filter -MaxEvents $Max -ErrorAction Stop) }
    catch {
        if ($_.FullyQualifiedErrorId -match 'NoMatchingEventsFound' -or $_.Exception.Message -match 'No events were found|Nessun evento') { return @() }
        throw
    }
}

function Get-FMEventData([object]$Event) {
    $h = @{}
    try {
        $x = [xml]$Event.ToXml()
        foreach ($d in @($x.Event.EventData.Data)) { if ($d -and $d.Name) { $h[[string]$d.Name] = [string]$d.'#text' } }
    } catch { $null = $_ }
    return $h
}

function Get-FMEventKey([object]$Event) {
    $p = ([string]$Event.ProviderName -replace '^Microsoft-Windows-', '').ToLowerInvariant()
    return ('{0}:{1}' -f $p, $Event.Id)
}

function Get-FMEvents {
    if ($null -ne $script:FMEvents) { return $script:FMEvents }
    $start = $script:FMNow.AddDays(-$FMDays)
    $all = New-Object 'System.Collections.Generic.List[object]'
    foreach ($e in (Get-FMEventList @{ LogName = 'System'; Level = 1, 2, 3; StartTime = $start } 20000)) { $all.Add($e) }
    foreach ($e in (Get-FMEventList @{ LogName = 'Application'; Level = 1, 2; StartTime = $start } 20000)) { $all.Add($e) }
    $script:FMEvents = $all.ToArray()
    return $script:FMEvents
}

function Get-FMBugcheckText([int64]$Code) {
    $c = [int64]($Code -band 0xFFFFFFFFL)
    $hex = '0x{0:X8}' -f $c
    if ($c -le [int]::MaxValue -and $FMBugcheckKb.ContainsKey([int]$c)) { $k = $FMBugcheckKb[[int]$c]; return @($hex, $k[0], $k[1]) }
    return @($hex, 'Codice non in archivio', 'Analizzare il file di dump (es. con WinDbg o BlueScreenView).')
}

function Get-FMSupportInfo([int]$Build, [string]$Caption) {
    if (-not $FMLifecycle.ContainsKey($Build)) {
        if ($Build -lt 19045) { return [pscustomobject]@{ Version = 'obsoleta'; End = [datetime]'2023-06-13'; Known = $true } }
        return [pscustomobject]@{ Version = ''; End = $null; Known = $false }
    }
    $l = $FMLifecycle[$Build]
    $ent = $Caption -match 'Enterprise|Education'
    $end = if ($ent) { [datetime]$l[2] } else { [datetime]$l[1] }
    return [pscustomobject]@{ Version = $l[0]; End = $end; Known = $true }
}

# --- Controlli --------------------------------------------------------------------------------
function Test-FMSystem([object]$S) {
    $os = (Get-FMCim 'Win32_OperatingSystem')[0]
    $cs = (Get-FMCim 'Win32_ComputerSystem')[0]
    $bios = (Get-FMCim 'Win32_BIOS')[0]
    $cv = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
    $build = [int]$os.BuildNumber
    $disp = if ($cv -and $cv.DisplayVersion) { [string]$cv.DisplayVersion } elseif ($cv -and $cv.ReleaseId) { [string]$cv.ReleaseId } else { '' }
    $ubr = if ($cv -and $null -ne $cv.UBR) { ".$($cv.UBR)" } else { '' }
    $mf = ([string]$cs.Manufacturer).Trim(); $model = ([string]$cs.Model).Trim()
    $script:FMInfo.Computer = if ($mf -and $model -notlike "$mf*") { "$mf $model" } else { $model }
    $script:FMInfo.Windows = ("{0} {1}" -f $os.Caption, $disp).Trim()
    $script:FMInfo.Build = $build

    Add-FMItem $S 'info' 'Computer' $script:FMInfo.Computer ("Nome: {0} - Numero di serie: {1}" -f $env:COMPUTERNAME, $bios.SerialNumber)
    $life = Get-FMSupportInfo $build ([string]$os.Caption)
    $st = 'ok'; $adv = ''; $lifeTxt = ''
    if ($life.Known -and $life.End) {
        $days = ($life.End - $script:FMNow).TotalDays
        $lifeTxt = 'Supporto fino al ' + $life.End.ToString('dd/MM/yyyy')
        if ($days -lt 0) {
            $st = 'crit'; $lifeTxt = 'Supporto terminato il ' + $life.End.ToString('dd/MM/yyyy')
            $adv = if ($build -lt 22000) { 'Windows 10 non riceve più aggiornamenti di sicurezza (salvo programma ESU): valutare il passaggio a Windows 11 se il PC è compatibile.' } else { 'Questa versione di Windows 11 non riceve più aggiornamenti: installare la versione più recente da Windows Update.' }
        } elseif ($days -lt 90) { $st = 'warn'; $adv = 'Il supporto termina a breve: pianificare l''aggiornamento alla versione successiva.' }
    } else { $st = 'info'; $lifeTxt = 'Data di fine supporto non in archivio' }
    Add-FMItem $S $st 'Windows' ("{0} (build {1}{2})" -f $script:FMInfo.Windows, $build, $ubr) ($lifeTxt + " - Architettura: $($os.OSArchitecture)") $adv
    if ($os.InstallDate -is [datetime]) { Add-FMItem $S 'info' 'Windows installato il' (Format-FMDate $os.InstallDate) '' '' $false }
    if ($os.LastBootUpTime -is [datetime]) {
        $up = $script:FMNow - $os.LastBootUpTime
        $fast = $false
        try { $fast = ([int](Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' -ErrorAction Stop).HiberbootEnabled) -eq 1 } catch { $null = $_ }
        $ust = 'ok'; $uadv = ''
        if ($up.TotalDays -ge 14) { $ust = 'warn'; $uadv = 'Il PC non viene riavviato da molto tempo: riavviare periodicamente aiuta a completare gli aggiornamenti.' }
        $det = 'Ultimo avvio: ' + (Format-FMDate $os.LastBootUpTime)
        if ($fast) { $det += ' - Avvio rapido attivo: "Arresta il sistema" non azzera questo contatore, solo "Riavvia" lo fa.' }
        Add-FMItem $S $ust 'Acceso da' (Format-FMSpan $up) $det $uadv
    }
    $bdate = $bios.ReleaseDate
    $bst = 'info'; $badv = ''
    if ($bdate -is [datetime] -and ($script:FMNow - $bdate).TotalDays -gt 365 * 3) { $badv = 'BIOS datato: verificare sul sito del produttore se esistono aggiornamenti (correzioni di stabilità e sicurezza).' }
    Add-FMItem $S $bst 'BIOS / UEFI' ("{0} del {1}" -f $bios.SMBIOSBIOSVersion, $(if ($bdate -is [datetime]) { $bdate.ToString('dd/MM/yyyy') } else { '?' })) ("Produttore: $($bios.Manufacturer)") $badv $false
}

function Test-FMHardware([object]$S) {
    $cpu = Get-FMCim 'Win32_Processor'
    foreach ($c in $cpu) {
        Add-FMItem $S 'info' 'Processore' (([string]$c.Name) -replace '\s+', ' ').Trim() ("{0} core, {1} thread, {2} MHz" -f $c.NumberOfCores, $c.NumberOfLogicalProcessors, $c.MaxClockSpeed)
    }
    $cs = (Get-FMCim 'Win32_ComputerSystem')[0]
    $os = (Get-FMCim 'Win32_OperatingSystem')[0]
    $ram = [double]$cs.TotalPhysicalMemory
    $mods = @(Get-FMCim 'Win32_PhysicalMemory')
    $slots = 0; try { foreach ($a in (Get-FMCim 'Win32_PhysicalMemoryArray')) { $slots += [int]$a.MemoryDevices } } catch { $null = $_ }
    $gb = [math]::Round($ram / 1GB)
    $st = 'ok'; $adv = ''
    if ($gb -lt 4) { $st = 'crit'; $adv = 'Memoria insufficiente per Windows 10/11: aggiungere RAM.' }
    elseif ($gb -lt 8) { $st = 'warn'; $adv = 'Con meno di 8 GB il PC rallenta con browser e programmi moderni: consigliato portare la RAM ad almeno 8-16 GB.' }
    $free = if ($slots -gt $mods.Count) { $slots - $mods.Count } else { 0 }
    $used = ''
    if ($os.TotalVisibleMemorySize) { $used = ' - In uso ora: {0}%' -f [math]::Round(100 - (100 * [double]$os.FreePhysicalMemory / [double]$os.TotalVisibleMemorySize)) }
    $det = "Moduli installati: $($mods.Count)" + $(if ($slots) { " su $slots slot ($free liberi)" } else { '' }) + $used
    if ($gb -lt 16 -and $free -gt 0) { if ($adv) { $adv += ' ' }; $adv += "C'è uno slot libero: si può espandere la memoria." }
    Add-FMItem $S $st 'Memoria RAM' "$gb GB" $det $adv
    $rows = New-Object 'System.Collections.Generic.List[object]'; foreach ($m in $mods) { $rows.Add(@([string]$m.DeviceLocator, (Format-FMBytes ([double]$m.Capacity)), ("{0} MHz" -f $m.Speed), [string]$m.Manufacturer, ([string]$m.PartNumber).Trim())) }
    Add-FMTable $S 'Moduli di memoria' @('Slot', 'Capacità', 'Velocità', 'Produttore', 'Codice') $rows.ToArray()
    foreach ($g in (Get-FMCim 'Win32_VideoController')) {
        $name = [string]$g.Name
        $gst = 'info'; $gadv = ''
        if ($name -match 'Microsoft Basic Display|Scheda video di base Microsoft') { $gst = 'crit'; $gadv = 'Manca il driver video: installare il driver dal sito del produttore del PC o della scheda video.' }
        $dd = if ($g.DriverDate -is [datetime]) { $g.DriverDate.ToString('dd/MM/yyyy') } else { '?' }
        $res = if ($g.CurrentHorizontalResolution) { " - Risoluzione: $($g.CurrentHorizontalResolution)x$($g.CurrentVerticalResolution)" } else { '' }
        Add-FMItem $S $gst 'Scheda video' $name ("Driver {0} del {1}{2}" -f $g.DriverVersion, $dd, $res) $gadv
    }
}

function Test-FMDisks([object]$S) {
    $sysNum = $null
    try { $sysNum = (Get-Partition -DriveLetter ($env:SystemDrive.TrimEnd(':')) -ErrorAction Stop | Get-Disk -ErrorAction Stop).Number } catch { $null = $_ }
    $predict = @()
    try { $predict = @(Get-FMCim 'MSStorageDriver_FailurePredictStatus' 'root/wmi' | Where-Object { $_.PredictFailure }) } catch { $null = $_ }
    if ($predict.Count) { Add-FMItem $S 'crit' 'Allarme SMART' "$($predict.Count) disco/i segnala un guasto imminente" 'Il firmware del disco prevede un guasto (SMART PredictFailure).' 'Fare subito il backup dei dati e sostituire il disco.' }
    $rows = New-Object 'System.Collections.Generic.List[object]'
    foreach ($d in @(Get-PhysicalDisk -ErrorAction Stop)) {
        $rel = $null
        try { $rel = Get-StorageReliabilityCounter -PhysicalDisk $d -ErrorAction Stop } catch { $null = $_ }
        $media = [string]$d.MediaType; $bus = [string]$d.BusType
        $kind = if ($media -eq 'SSD' -or $bus -eq 'NVMe') { 'SSD' } elseif ($media -eq 'HDD') { 'HDD meccanico' } else { 'disco' }
        $isSys = ($null -ne $sysNum -and [string]$d.DeviceId -eq [string]$sysNum)
        $title = 'Disco {0}{1}' -f $d.DeviceId, $(if ($isSys) { ' (sistema)' } else { '' })
        $statuses = New-Object 'System.Collections.Generic.List[string]'
        $notes = New-Object 'System.Collections.Generic.List[string]'
        $advice = New-Object 'System.Collections.Generic.List[string]'
        $health = [string]$d.HealthStatus
        $notes.Add("Stato: $health")
        if ($health -eq 'Unhealthy') { $statuses.Add('crit'); $advice.Add('Windows segnala il disco come guasto: backup immediato e sostituzione.') }
        elseif ($health -eq 'Warning') { $statuses.Add('warn'); $advice.Add('Windows segnala un problema sul disco: fare il backup e verificarlo.') }
        $wear = $null; $temp = $null; $hours = $null; $rerr = $null
        if ($rel) {
            if ($null -ne $rel.Wear) { $wear = [int]$rel.Wear; $notes.Add("Usura: $wear%") }
            if ($null -ne $rel.Temperature -and [int]$rel.Temperature -gt 0) { $temp = [int]$rel.Temperature; $notes.Add("Temperatura: $temp C" + $(if ($rel.TemperatureMax) { " (max registrata $($rel.TemperatureMax) C)" } else { '' })) }
            if ($null -ne $rel.PowerOnHours) { $hours = [int]$rel.PowerOnHours; $notes.Add("Ore di accensione: $hours") }
            if ($null -ne $rel.ReadErrorsUncorrected) { $rerr = [int64]$rel.ReadErrorsUncorrected; $notes.Add("Errori di lettura non corretti: $rerr") }
        } else { $notes.Add('Contatori di affidabilità non disponibili per questo disco') }
        if ($null -ne $wear) {
            if ($wear -ge 90) { $statuses.Add('crit'); $advice.Add("SSD quasi a fine vita ($wear% di usura): pianificare la sostituzione.") }
            elseif ($wear -ge 70) { $statuses.Add('warn'); $advice.Add("SSD con usura elevata ($wear%): tenere sotto controllo e fare backup regolari.") }
        }
        if ($null -ne $temp) {
            if ($temp -ge 70) { $statuses.Add('crit'); $advice.Add('Temperatura del disco troppo alta: controllare ventilazione e dissipazione.') }
            elseif ($temp -ge 60) { $statuses.Add('warn'); $advice.Add('Temperatura del disco elevata.') }
        }
        if ($null -ne $rerr -and $rerr -gt 0) { $statuses.Add($(if ($rerr -ge 10) { 'crit' } else { 'warn' })); $advice.Add('Il disco ha avuto errori di lettura non recuperati: backup e verifica.') }
        if ($kind -eq 'HDD meccanico' -and $isSys) { $statuses.Add('info'); $advice.Add('Windows è su un disco meccanico: passare a un SSD renderebbe il PC molto più veloce.') }
        if ($statuses.Count -eq 0) { $statuses.Add('ok') }
        $value = '{0} - {1} {2}, {3}' -f ([string]$d.FriendlyName).Trim(), $kind, $bus, (Format-FMBytes ([double]$d.Size))
        Add-FMItem $S (Get-FMWorst $statuses.ToArray()) $title $value ($notes -join ' - ') ($advice -join ' ')
        $rows.Add(@([string]$d.DeviceId, ([string]$d.FriendlyName).Trim(), $kind, $bus, (Format-FMBytes ([double]$d.Size)), $health, $(if ($null -ne $wear) { "$wear%" } else { '-' }), $(if ($null -ne $temp) { "$temp C" } else { '-' }), $(if ($null -ne $hours) { "$hours" } else { '-' })))
    }
    Add-FMTable $S 'Dischi fisici' @('N.', 'Modello', 'Tipo', 'Bus', 'Capacità', 'Stato', 'Usura', 'Temp.', 'Ore') $rows.ToArray()
    foreach ($v in (Get-FMCim 'Win32_LogicalDisk' 'root/cimv2' 'DriveType=3')) {
        if (-not $v.Size) { continue }
        $size = [double]$v.Size; $free = [double]$v.FreeSpace
        $pct = [math]::Round(100 * $free / $size)
        $isSys = ([string]$v.DeviceID -eq $env:SystemDrive)
        $st = 'ok'; $adv = ''
        if ($isSys) {
            if ($pct -lt 5 -or $free -lt 5GB) { $st = 'crit'; $adv = 'Spazio quasi esaurito sul disco di sistema: aggiornamenti e programmi possono bloccarsi. Liberare spazio subito.' }
            elseif ($pct -lt 15 -or $free -lt 15GB) { $st = 'warn'; $adv = 'Poco spazio libero sul disco di sistema: liberare spazio (Pulizia disco, file temporanei, Download).' }
        } elseif ($pct -lt 5) { $st = 'warn'; $adv = 'Volume quasi pieno.' }
        $label = if ($v.VolumeName) { " ($($v.VolumeName))" } else { '' }
        Add-FMItem $S $st ("Volume {0}{1}" -f $v.DeviceID, $label) ("{0} liberi su {1} ({2}%)" -f (Format-FMBytes $free), (Format-FMBytes $size), $pct) ("File system: $($v.FileSystem)") $adv
    }
}

function Get-FMBatteryReport {
    $file = Join-Path $env:TEMP ('fm-battery-' + [guid]::NewGuid().ToString('N') + '.xml')
    try {
        & powercfg.exe /batteryreport /xml /output $file 2>&1 | Out-Null
        if (-not (Test-Path -LiteralPath $file)) { return $null }
        return [xml](Get-Content -LiteralPath $file -Raw)
    } finally { Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue }
}

function Test-FMBattery([object]$S) {
    $bats = @(Get-FMCim 'Win32_Battery')
    if (-not $bats.Count) { return $false }
    $list = New-Object 'System.Collections.Generic.List[object]'
    try {
        $x = Get-FMBatteryReport
        if ($x) { foreach ($b in @($x.BatteryReport.Batteries.Battery)) { if ($b) { $list.Add([pscustomobject]@{ Name = (("{0} {1}" -f $b.Manufacturer, $b.Id).Trim()); Chem = [string]$b.Chemistry; Design = [double]$b.DesignCapacity; Full = [double]$b.FullChargeCapacity; Cycles = [string]$b.CycleCount }) } } }
    } catch { $null = $_ }
    if (-not $list.Count) {
        try {
            $sd = @(Get-FMCim 'BatteryStaticData' 'root/wmi'); $fc = @(Get-FMCim 'BatteryFullChargedCapacity' 'root/wmi')
            $cc = @(); try { $cc = @(Get-FMCim 'BatteryCycleCount' 'root/wmi') } catch { $null = $_ }
            for ($i = 0; $i -lt $sd.Count; $i++) {
                $full = if ($i -lt $fc.Count) { [double]$fc[$i].FullChargedCapacity } else { 0 }
                $cyc = if ($i -lt $cc.Count) { [string]$cc[$i].CycleCount } else { '' }
                $list.Add([pscustomobject]@{ Name = ([string]$sd[$i].DeviceName).Trim(); Chem = ''; Design = [double]$sd[$i].DesignedCapacity; Full = $full; Cycles = $cyc })
            }
        } catch { $null = $_ }
    }
    $charge = $bats[0].EstimatedChargeRemaining
    if (-not $list.Count) {
        Add-FMItem $S 'info' 'Batteria' "Carica attuale: $charge%" 'Capacità di progetto non disponibile su questo modello.' ''
        return $true
    }
    $n = 0
    foreach ($b in $list) {
        $n++
        $title = if ($list.Count -gt 1) { "Batteria $n" } else { 'Batteria' }
        if ($b.Design -le 0 -or $b.Full -le 0) { Add-FMItem $S 'info' $title 'Capacità non leggibile' $b.Name ''; continue }
        $pct = [math]::Round(100 * $b.Full / $b.Design)
        $st = 'ok'; $adv = ''
        if ($pct -lt 50) { $st = 'crit'; $adv = "La batteria trattiene solo il $pct% della carica originale: autonomia molto ridotta, consigliata la sostituzione." }
        elseif ($pct -lt 70) { $st = 'warn'; $adv = "La batteria trattiene il $pct% della carica originale: autonomia ridotta, valutare la sostituzione." }
        elseif ($pct -lt 80) { $st = 'info'; $adv = 'Usura normale per l''età della batteria.' }
        $det = 'Capacità attuale {0:N0} mWh su {1:N0} mWh di progetto' -f $b.Full, $b.Design
        if ($b.Cycles -and $b.Cycles -ne '0') { $det += " - Cicli di carica: $($b.Cycles)" }
        if ($b.Chem) { $det += " - Chimica: $($b.Chem)" }
        $det += " - Carica attuale: $charge%"
        Add-FMItem $S $st $title "Salute $pct%" $det $adv
    }
    return $true
}

function Test-FMStability([object]$S) {
    try {
        $rel = @(Get-FMCim 'Win32_ReliabilityStabilityMetrics' | Sort-Object TimeGenerated -Descending | Select-Object -First 1)
        if ($rel.Count) {
            $idx = [math]::Round([double]$rel[0].SystemStabilityIndex, 1)
            $st = if ($idx -ge 7) { 'ok' } elseif ($idx -ge 4) { 'warn' } else { 'crit' }
            Add-FMItem $S $st 'Indice di affidabilità' "$idx / 10" 'Calcolato da Windows su arresti anomali, errori e installazioni recenti (Monitoraggio affidabilità).' $(if ($st -ne 'ok') { 'Aprire "Monitoraggio affidabilità" (perfmon /rel) per vedere il dettaglio giorno per giorno.' } else { '' })
        }
    } catch { $null = $_ }
    $ev = Get-FMEvents
    $bsod = @($ev | Where-Object { $k = Get-FMEventKey $_; $k -eq 'wer-systemerrorreporting:1001' -or $k -eq 'bugcheck:1001' })
    $kp = @($ev | Where-Object { (Get-FMEventKey $_) -eq 'kernel-power:41' })
    $rows = New-Object 'System.Collections.Generic.List[object]'
    $codes = @{}
    foreach ($e in $bsod) {
        $d = Get-FMEventData $e
        $msg = ''; try { $msg = [string]$e.Message } catch { $null = $_ }
        $raw = [string]$d['param1'] + ' ' + $msg
        if ($raw -match '0x([0-9a-fA-F]{1,16})') {
            $info = Get-FMBugcheckText ([Convert]::ToInt64($Matches[1], 16))
            $codes[$info[0]] = $info
            $rows.Add(@((Format-FMDate $e.TimeCreated), $info[0], $info[1], $info[2]))
        }
    }
    foreach ($e in $kp) {
        $d = Get-FMEventData $e
        $bc = 0L; [void][int64]::TryParse([string]$d['BugcheckCode'], [ref]$bc)
        if ($bc -ne 0 -and -not $bsod.Count) {
            $info = Get-FMBugcheckText $bc
            $codes[$info[0]] = $info
            $rows.Add(@((Format-FMDate $e.TimeCreated), $info[0], $info[1], $info[2]))
        }
    }
    $dumps = @()
    try { $dumps = @(Get-ChildItem -LiteralPath (Join-Path $env:windir 'Minidump') -Filter '*.dmp' -ErrorAction Stop) } catch { $null = $_ }
    $n = $rows.Count
    if ($n -eq 0) {
        Add-FMItem $S 'ok' 'Schermate blu' "Nessuna negli ultimi $FMDays giorni" $(if ($dumps.Count) { "File di dump presenti in Minidump: $($dumps.Count) (anche di periodi precedenti)." } else { '' }) ''
    } else {
        $top = ($codes.Values | ForEach-Object { "$($_[1]) ($($_[0])): $($_[2])" }) -join ' | '
        Add-FMItem $S $(if ($n -ge 2) { 'crit' } else { 'warn' }) 'Schermate blu' "$n negli ultimi $FMDays giorni" $top 'Le schermate blu indicano un problema di driver o hardware: vedere le cause probabili per ciascun codice.'
        Add-FMTable $S 'Schermate blu' @('Data', 'Codice', 'Nome', 'Causa probabile') $rows.ToArray()
    }
    if ($kp.Count) {
        $btn = 0; $crash = 0
        foreach ($e in $kp) {
            $d = Get-FMEventData $e
            $bc = 0L; [void][int64]::TryParse([string]$d['BugcheckCode'], [ref]$bc)
            $pb = 0L; [void][int64]::TryParse([string]$d['PowerButtonTimestamp'], [ref]$pb)
            if ($bc -ne 0) { $crash++ } elseif ($pb -ne 0) { $btn++ }
        }
        $other = $kp.Count - $btn - $crash
        $det = "Per schermata blu: $crash - Pulsante di accensione tenuto premuto: $btn - Blocco o mancanza di corrente: $other"
        Add-FMItem $S $(if ($kp.Count -ge 3) { 'crit' } elseif ($other -gt 0) { 'warn' } else { 'info' }) 'Spegnimenti improvvisi' "$($kp.Count) negli ultimi $FMDays giorni" $det $(if ($other -gt 0) { 'Blocchi senza schermata blu: verificare alimentazione/batteria, temperature e RAM.' } else { '' })
    } else { Add-FMItem $S 'ok' 'Spegnimenti improvvisi' "Nessuno negli ultimi $FMDays giorni" '' '' }
    $whea = @($ev | Where-Object { ([string]$_.ProviderName) -eq 'Microsoft-Windows-WHEA-Logger' })
    if ($whea.Count) {
        $fatal = @($whea | Where-Object { $_.Id -eq 18 -or $_.Id -eq 1 }).Count
        Add-FMItem $S $(if ($fatal) { 'crit' } else { 'warn' }) 'Errori hardware (WHEA)' "$($whea.Count) negli ultimi $FMDays giorni" "Fatali: $fatal - Corretti: $($whea.Count - $fatal)" 'Errori segnalati direttamente dall''hardware: vedere il dettaglio nella sezione Registro eventi.'
    } else { Add-FMItem $S 'ok' 'Errori hardware (WHEA)' 'Nessuno' '' '' $false }
    $apps = @{}
    foreach ($e in @($ev | Where-Object { $_.LogName -eq 'Application' -and (($_.ProviderName -eq 'Application Error' -and $_.Id -eq 1000) -or ($_.ProviderName -eq 'Application Hang' -and $_.Id -eq 1002)) })) {
        $name = ''
        try { $name = [string]$e.Properties[0].Value } catch { $null = $_ }
        if (-not $name) { $name = '(sconosciuta)' }
        if (-not $apps.ContainsKey($name)) { $apps[$name] = [pscustomobject]@{ Name = $name; Crash = 0; Hang = 0; Last = $e.TimeCreated } }
        if ($e.Id -eq 1000) { $apps[$name].Crash++ } else { $apps[$name].Hang++ }
        if ($e.TimeCreated -gt $apps[$name].Last) { $apps[$name].Last = $e.TimeCreated }
    }
    $list = @($apps.Values | Sort-Object { $_.Crash + $_.Hang } -Descending)
    $tot = 0; foreach ($a in $list) { $tot += $a.Crash + $a.Hang }
    if ($tot) {
        $worst = $list[0]
        $st = if (($worst.Crash + $worst.Hang) -ge 5) { 'warn' } else { 'info' }
        Add-FMItem $S $st 'Programmi che si bloccano' "$tot chiusure anomale in $($list.Count) programmi" ("Piu' frequente: {0} ({1})" -f $worst.Name, ($worst.Crash + $worst.Hang)) $(if ($st -eq 'warn') { 'Aggiornare o reinstallare i programmi più instabili.' } else { '' })
        $rows = New-Object 'System.Collections.Generic.List[object]'; foreach ($a in ($list | Select-Object -First 10)) { $rows.Add(@($a.Name, "$($a.Crash)", "$($a.Hang)", (Format-FMDate $a.Last))) }
        Add-FMTable $S 'Programmi con chiusure anomale' @('Programma', 'Arresti', 'Blocchi', 'Ultimo') $rows.ToArray()
    } else { Add-FMItem $S 'ok' 'Programmi che si bloccano' 'Nessuna chiusura anomala registrata' '' '' $false }
}

function Test-FMDevices([object]$S) {
    $bad = @(Get-FMCim 'Win32_PnPEntity' 'root/cimv2' 'ConfigManagerErrorCode <> 0' | Where-Object { [int]$_.ConfigManagerErrorCode -ne 45 })
    $disabled = @($bad | Where-Object { [int]$_.ConfigManagerErrorCode -eq 22 })
    $broken = @($bad | Where-Object { [int]$_.ConfigManagerErrorCode -ne 22 })
    if ($broken.Count) {
        $names = ($broken | Select-Object -First 5 | ForEach-Object { [string]$_.Name }) -join ', '
        Add-FMItem $S 'warn' 'Dispositivi con problemi' "$($broken.Count)" $names 'Installare o aggiornare i driver indicati (sito del produttore del PC); il codice spiega il problema.'
    } else { Add-FMItem $S 'ok' 'Dispositivi con problemi' 'Nessuno' 'Tutti i dispositivi collegati hanno il driver e funzionano.' '' }
    if ($disabled.Count) { Add-FMItem $S 'info' 'Dispositivi disattivati' "$($disabled.Count)" (($disabled | ForEach-Object { [string]$_.Name }) -join ', ') 'Disattivati manualmente: verificare che sia voluto.' $false }
    $rows = New-Object 'System.Collections.Generic.List[object]'
    foreach ($d in $bad) {
        $c = [int]$d.ConfigManagerErrorCode
        $txt = if ($FMDeviceCodes.ContainsKey($c)) { $FMDeviceCodes[$c] } else { 'Codice non in archivio' }
        $name = if ($d.Name) { [string]$d.Name } else { [string]$d.DeviceID }
        $rows.Add(@($name, [string]$d.PNPClass, "$c", $txt))
    }
    Add-FMTable $S 'Dispositivi da controllare' @('Dispositivo', 'Classe', 'Codice', 'Significato') $rows.ToArray()
}

function Get-FMRestorePoints { return @(Get-ComputerRestorePoint -ErrorAction Stop) }

function Test-FMSecurity([object]$S) {
    $avs = @()
    try { $avs = @(Get-FMCim 'AntiVirusProduct' 'root/SecurityCenter2') } catch { $null = $_ }
    $active = New-Object 'System.Collections.Generic.List[string]'
    $stale = New-Object 'System.Collections.Generic.List[string]'
    foreach ($a in $avs) {
        $hex = '{0:X6}' -f [int]$a.productState
        $on = $hex.Substring(2, 2) -eq '10' -or $hex.Substring(2, 2) -eq '11'
        $upd = $hex.Substring(4, 2) -eq '00'
        if ($on) { $active.Add([string]$a.displayName); if (-not $upd) { $stale.Add([string]$a.displayName) } }
    }
    $names = ($avs | ForEach-Object { [string]$_.displayName }) -join ', '
    if ($active.Count -eq 0) {
        Add-FMItem $S 'crit' 'Antivirus' 'Nessun antivirus attivo' ("Installati: " + $(if ($names) { $names } else { 'nessuno' })) 'Attivare Microsoft Defender o l''antivirus del cliente.'
    } elseif ($active.Count -gt 1) {
        Add-FMItem $S 'warn' 'Antivirus' ($active -join ' + ') 'Più antivirus attivi insieme rallentano il PC e possono entrare in conflitto.' 'Tenerne uno solo.'
    } else {
        $st = if ($stale.Count) { 'warn' } else { 'ok' }
        Add-FMItem $S $st 'Antivirus' $active[0] $(if ($stale.Count) { 'Definizioni non aggiornate secondo Sicurezza di Windows.' } else { 'Attivo e aggiornato secondo Sicurezza di Windows.' }) $(if ($stale.Count) { 'Aggiornare le definizioni dell''antivirus.' } else { '' })
    }
    if ($avs | Where-Object { [string]$_.displayName -match 'McAfee|Norton|Avast|AVG|Avira|TotalAV' }) {
        Add-FMItem $S 'info' 'Antivirus di terze parti' $names 'Spesso preinstallati in prova: a scadenza smettono di proteggere e mostrano pubblicità.' 'Se è una prova non acquistata, valutare la rimozione con FM Debloat e l''uso di Microsoft Defender.' $false
    }
    try {
        $mp = Get-MpComputerStatus -ErrorAction Stop
        if ($mp.AntivirusEnabled -and $mp.RealTimeProtectionEnabled) {
            $age = [int]$mp.AntivirusSignatureAge
            $qs = if ($null -ne $mp.QuickScanAge -and [int]$mp.QuickScanAge -lt 10000) { "$($mp.QuickScanAge) giorni fa" } else { 'mai' }
            Add-FMItem $S $(if ($age -gt 7) { 'warn' } else { 'ok' }) 'Microsoft Defender' 'Protezione in tempo reale attiva' "Definizioni di $age giorni - Ultima analisi rapida: $qs" $(if ($age -gt 7) { 'Aggiornare le definizioni da Sicurezza di Windows.' } else { '' }) $false
        }
    } catch { $null = $_ }
    try {
        $off = @(Get-NetFirewallProfile -ErrorAction Stop | Where-Object { -not $_.Enabled })
        if ($off.Count) { Add-FMItem $S 'warn' 'Firewall' ("Disattivato sui profili: " + (($off | ForEach-Object { $_.Name }) -join ', ')) '' 'Riattivare il firewall di Windows (o verificare che un firewall di terze parti sia attivo).' }
        else { Add-FMItem $S 'ok' 'Firewall' 'Attivo su tutti i profili' '' '' }
    } catch { $null = $_ }
    try {
        $lua = (Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System' -ErrorAction Stop).EnableLUA
        if ($null -ne $lua -and [int]$lua -eq 0) { Add-FMItem $S 'warn' 'Controllo account utente (UAC)' 'Disattivato' 'Qualsiasi programma può modificare il sistema senza chiedere conferma.' 'Riattivare il Controllo account utente.' }
        else { Add-FMItem $S 'ok' 'Controllo account utente (UAC)' 'Attivo' '' '' $false }
    } catch { $null = $_ }
    $uefi = $null; $sb = $null
    try { $sb = [bool](Confirm-SecureBootUEFI -ErrorAction Stop); $uefi = $true } catch { if ($_.Exception.Message -match 'not supported|non support') { $uefi = $false } }
    if ($null -ne $uefi) {
        if (-not $uefi) { Add-FMItem $S 'warn' 'Avvio protetto (Secure Boot)' 'Non disponibile: avvio in modalità BIOS legacy' '' 'Windows 11 richiede UEFI con Secure Boot.' $false }
        elseif ($sb) { Add-FMItem $S 'ok' 'Avvio protetto (Secure Boot)' 'Attivo' '' '' $false }
        else { Add-FMItem $S 'warn' 'Avvio protetto (Secure Boot)' 'Disattivato' 'Il firmware è UEFI ma Secure Boot è spento.' 'Attivarlo dal BIOS/UEFI se non serve diversamente.' $false }
    }
    $tpmVer = ''
    try {
        $t = @(Get-FMCim 'Win32_Tpm' 'root/cimv2/Security/MicrosoftTpm')
        if ($t.Count) {
            $tpmVer = (([string]$t[0].SpecVersion) -split ',')[0].Trim()
            $ready = $t[0].IsEnabled_InitialValue -and $t[0].IsActivated_InitialValue
            Add-FMItem $S $(if ($tpmVer -like '2*') { 'ok' } else { 'warn' }) 'Chip di sicurezza TPM' "Versione $tpmVer" $(if ($ready) { 'Attivo' } else { 'Presente ma non attivo' }) $(if ($tpmVer -notlike '2*') { 'Windows 11 richiede TPM 2.0.' } else { '' }) $false
        } else { Add-FMItem $S 'warn' 'Chip di sicurezza TPM' 'Non rilevato' 'Potrebbe essere disattivato nel BIOS (fTPM/PTT).' 'Windows 11 richiede TPM 2.0: verificare nel BIOS.' $false }
    } catch { $null = $_ }
    try {
        $vols = @(Get-FMCim 'Win32_EncryptableVolume' 'root/cimv2/Security/MicrosoftVolumeEncryption')
        $prot = @($vols | Where-Object { [int]$_.ProtectionStatus -eq 1 })
        if ($prot.Count) {
            Add-FMItem $S 'info' 'Crittografia BitLocker' ("Attiva su " + (($prot | ForEach-Object { $_.DriveLetter }) -join ', ')) 'I dati sono protetti, ma senza la chiave di ripristino diventano irrecuperabili se cambiano BIOS, scheda madre o disco.' 'Prima di interventi su BIOS o disco salvare la chiave di ripristino (account Microsoft del cliente o FM Cassaforte).'
        } else { Add-FMItem $S 'info' 'Crittografia BitLocker' 'Non attiva' '' '' $false }
    } catch { $null = $_ }
    try {
        $lic = @(Get-FMCim 'SoftwareLicensingProduct' 'root/cimv2' "ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f' AND PartialProductKey IS NOT NULL")
        if ($lic.Count) {
            $l = $lic[0]
            $states = @{ 0 = 'Senza licenza'; 1 = 'Attivato'; 2 = 'Periodo di tolleranza iniziale'; 3 = 'Periodo di tolleranza aggiuntivo'; 4 = 'Tolleranza per copia non originale'; 5 = 'Notifica: non attivato'; 6 = 'Tolleranza estesa' }
            $ls = [int]$l.LicenseStatus
            $chan = if ([string]$l.Description -match ',\s*(\S+)\s+channel') { $Matches[1] } else { '' }
            $txt = if ($states.ContainsKey($ls)) { $states[$ls] } else { "Stato $ls" }
            Add-FMItem $S $(if ($ls -eq 1) { 'ok' } else { 'crit' }) 'Licenza di Windows' $txt $(if ($chan) { "Canale: $chan - Chiave che termina con $($l.PartialProductKey)" } else { '' }) $(if ($ls -ne 1) { 'Windows non è attivato: verificare la licenza (Impostazioni > Attivazione).' } else { '' })
        }
    } catch { $null = $_ }
    try {
        $rp = @(Get-FMRestorePoints)
        if ($rp.Count) {
            $last = $rp | Sort-Object SequenceNumber -Descending | Select-Object -First 1
            $when = ''
            try { $when = [Management.ManagementDateTimeConverter]::ToDateTime([string]$last.CreationTime).ToString('dd/MM/yyyy') } catch { $when = [string]$last.CreationTime }
            Add-FMItem $S 'ok' 'Punti di ripristino' "$($rp.Count) disponibili" "Ultimo: $when - $($last.Description)" '' $false
        } else { Add-FMItem $S 'info' 'Punti di ripristino' 'Nessuno' 'La protezione del sistema potrebbe essere disattivata.' 'Attivare la protezione del sistema sul disco C: e creare un punto di ripristino prima degli interventi.' $false }
    } catch { $null = $_ }
    if ([int]$script:FMInfo.Build -gt 0 -and [int]$script:FMInfo.Build -lt 22000) {
        $req = New-Object 'System.Collections.Generic.List[string]'
        $okAll = $true
        if ($tpmVer -notlike '2*') { $okAll = $false; $req.Add('TPM 2.0 mancante') }
        if ($uefi -eq $false) { $okAll = $false; $req.Add('UEFI/Secure Boot non disponibili') }
        $cs = (Get-FMCim 'Win32_ComputerSystem')[0]
        if ([double]$cs.TotalPhysicalMemory -lt 3.9GB) { $okAll = $false; $req.Add('meno di 4 GB di RAM') }
        $txt = if ($okAll) { 'Requisiti base soddisfatti (TPM 2.0, UEFI, RAM)' } else { 'Requisiti mancanti: ' + ($req -join ', ') }
        Add-FMItem $S $(if ($okAll) { 'info' } else { 'warn' }) 'Compatibilità con Windows 11' $txt 'Il processore va verificato con l''app Controllo integrità PC di Microsoft.' $(if ($okAll) { 'Il PC può probabilmente passare a Windows 11: verificare la CPU e proporre l''aggiornamento.' } else { 'Il PC non soddisfa tutti i requisiti di Windows 11.' })
    }
}

function Get-FMUpdateHistory {
    $session = New-Object -ComObject 'Microsoft.Update.Session'
    $searcher = $session.CreateUpdateSearcher()
    $count = $searcher.GetTotalHistoryCount()
    if ($count -le 0) { return @() }
    $take = [math]::Min($count, 100)
    return @($searcher.QueryHistory(0, $take) | ForEach-Object { [pscustomobject]@{ Date = $_.Date; Title = [string]$_.Title; Result = [int]$_.ResultCode; Operation = [int]$_.Operation } })
}

function Test-FMUpdates([object]$S) {
    $pending = New-Object 'System.Collections.Generic.List[string]'
    if (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending') { $pending.Add('manutenzione componenti') }
    if (Test-Path -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired') { $pending.Add('Windows Update') }
    try { if ((Get-ItemProperty -LiteralPath 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -ErrorAction Stop).PendingFileRenameOperations) { $pending.Add('file da sostituire') } } catch { $null = $_ }
    if ($pending.Count) { Add-FMItem $S 'warn' 'Riavvio in sospeso' 'Si' ("Richiesto da: " + ($pending -join ', ')) 'Riavviare il PC per completare aggiornamenti e installazioni prima di altri interventi.' }
    else { Add-FMItem $S 'ok' 'Riavvio in sospeso' 'No' '' '' $false }
    $hist = @()
    try { $hist = @(Get-FMUpdateHistory) } catch { $null = $_ }
    $ok = @($hist | Where-Object { $_.Result -eq 2 -and $_.Date -is [datetime] } | Sort-Object Date -Descending)
    $recentFail = @($hist | Where-Object { ($_.Result -eq 4 -or $_.Result -eq 5) -and $_.Date -is [datetime] -and ($script:FMNow - $_.Date).TotalDays -le $FMDays })
    $last = $null
    if ($ok.Count) { $last = $ok[0].Date }
    else {
        try { $hf = @(Get-HotFix -ErrorAction Stop | Where-Object { $_.InstalledOn } | Sort-Object InstalledOn -Descending); if ($hf.Count) { $last = $hf[0].InstalledOn } } catch { $null = $_ }
    }
    if ($last -is [datetime]) {
        $age = [int]($script:FMNow - $last).TotalDays
        $st = if ($age -gt 60) { 'crit' } elseif ($age -gt 35) { 'warn' } else { 'ok' }
        Add-FMItem $S $st 'Ultimo aggiornamento installato' ("{0} ({1} giorni fa)" -f $last.ToString('dd/MM/yyyy'), $age) $(if ($ok.Count) { ConvertTo-FMShort $ok[0].Title 160 } else { '' }) $(if ($st -ne 'ok') { 'Windows non si aggiorna da tempo: aprire Windows Update e installare gli aggiornamenti.' } else { '' })
    } else { Add-FMItem $S 'info' 'Ultimo aggiornamento installato' 'Non determinabile' '' 'Verificare manualmente in Windows Update.' }
    if ($recentFail.Count) {
        $titles = ($recentFail | Select-Object -First 3 | ForEach-Object { ConvertTo-FMShort $_.Title 90 }) -join ' | '
        Add-FMItem $S 'warn' 'Aggiornamenti non riusciti' "$($recentFail.Count) negli ultimi $FMDays giorni" $titles 'Riprovare da Windows Update; se l''errore si ripete usare FM Pronto Soccorso (reset di Windows Update).'
        $rows = New-Object 'System.Collections.Generic.List[object]'; foreach ($u in ($recentFail | Select-Object -First 10)) { $rows.Add(@((Format-FMDate $u.Date), (ConvertTo-FMShort $u.Title 140))) }
        Add-FMTable $S 'Aggiornamenti non riusciti' @('Data', 'Aggiornamento') $rows.ToArray()
    }
}

function Get-FMActivePowerScheme { return ((& powercfg.exe /getactivescheme 2>$null) | Out-String).Trim() }

function Test-FMStartup([object]$S) {
    try {
        $boots = @(Get-FMEventList @{ LogName = 'Microsoft-Windows-Diagnostics-Performance/Operational'; Id = 100 } 5)
        $times = New-Object 'System.Collections.Generic.List[double]'
        foreach ($b in $boots) { $d = Get-FMEventData $b; $ms = 0.0; if ([double]::TryParse([string]$d['MainPathBootTime'], [ref]$ms) -and $ms -gt 0) { $times.Add($ms / 1000) } }
        if ($times.Count) {
            $avg = [math]::Round(($times | Measure-Object -Average).Average)
            $st = if ($avg -gt 120) { 'crit' } elseif ($avg -gt 60) { 'warn' } else { 'ok' }
            Add-FMItem $S $st 'Tempo di avvio' "circa $avg secondi" "Media degli ultimi $($times.Count) avvii completi (fino al desktop)." $(if ($st -ne 'ok') { 'Avvio lento: ridurre i programmi in avvio automatico con FM Controllo avvio; se il disco è meccanico valutare un SSD.' } else { '' })
        }
    } catch { $null = $_ }
    $items = @()
    try { $items = @(Get-FMCim 'Win32_StartupCommand') } catch { $null = $_ }
    if ($items.Count) {
        $st = if ($items.Count -gt 20) { 'warn' } else { 'ok' }
        Add-FMItem $S $st 'Programmi in avvio automatico' "$($items.Count)" (($items | Select-Object -First 8 | ForEach-Object { [string]$_.Name }) -join ', ') $(if ($st -eq 'warn') { 'Molti programmi partono con Windows: spegnere i superflui con FM Controllo avvio (Ottimizzazione), che indica cosa si può spegnere e cosa lasciare.' } else { '' })
        $rows = New-Object 'System.Collections.Generic.List[object]'; foreach ($i in $items) { $rows.Add(@([string]$i.Name, [string]$i.Location, [string]$i.User, (ConvertTo-FMShort ([string]$i.Command) 160))) }
        Add-FMTable $S 'Avvio automatico' @('Nome', 'Posizione', 'Utente', 'Comando') $rows.ToArray()
    }
    try {
        $scheme = Get-FMActivePowerScheme
        if ($scheme -match '\(([^)]+)\)\s*$') { Add-FMItem $S 'info' 'Combinazione per il risparmio di energia' $Matches[1] '' '' $false }
    } catch { $null = $_ }
}

function Test-FMNetwork([object]$S) {
    try {
        $ads = @(Get-NetAdapter -Physical -ErrorAction Stop | Where-Object { $_.Status -eq 'Up' })
        if ($ads.Count) {
            foreach ($a in $ads) { Add-FMItem $S 'info' ("Rete: " + [string]$a.Name) ([string]$a.LinkSpeed) ([string]$a.InterfaceDescription) '' $false }
        } else { Add-FMItem $S 'warn' 'Connessione di rete' 'Nessuna scheda di rete collegata' '' 'Collegare il PC alla rete per aggiornamenti e attivazione.' }
    } catch { $null = $_ }
    try {
        $wl = (& netsh.exe wlan show interfaces 2>$null) | Out-String
        if ($wl -match '(?m)^\s*(Signal|Segnale)\s*:\s*(\d+)%') {
            $sig = [int]$Matches[2]
            $ssid = if ($wl -match '(?m)^\s*SSID\s*:\s*(.+)$') { $Matches[1].Trim() } else { '' }
            $st = if ($sig -lt 40) { 'warn' } else { 'ok' }
            Add-FMItem $S $st 'Segnale Wi-Fi' "$sig%" $(if ($ssid) { "Rete: $ssid" } else { '' }) $(if ($st -eq 'warn') { 'Segnale debole: avvicinare il router o valutare un ripetitore.' } else { '' })
        }
    } catch { $null = $_ }
    $online = $false
    try { $online = @([System.Net.Dns]::GetHostAddresses('www.microsoft.com')).Count -gt 0 } catch { $null = $_ }
    Add-FMItem $S $(if ($online) { 'ok' } else { 'warn' }) 'Accesso a Internet' $(if ($online) { 'Funzionante' } else { 'Non disponibile' }) $(if ($online) { 'Risoluzione dei nomi verso Internet riuscita.' } else { 'Impossibile risolvere nomi Internet.' }) '' $false
}

function Test-FMEventLog([object]$S) {
    $kb = @{}; foreach ($k in $FMEventKb) { $kb[$k.K] = $k }
    $groups = @{}
    foreach ($e in (Get-FMEvents)) {
        $key = Get-FMEventKey $e
        $entry = $kb[$key]
        if (-not $entry -and ([int]$e.Level -gt 2 -or $e.LogName -ne 'System')) { continue }
        $split = ''
        if ($entry -and $entry.P) { $d = Get-FMEventData $e; $split = [string]$d[$entry.P] }
        $gk = "$key|$split"
        if (-not $groups.ContainsKey($gk)) { $groups[$gk] = [pscustomobject]@{ Key = $key; Split = $split; Entry = $entry; Count = 0; First = $e.TimeCreated; Last = $e.TimeCreated; Sample = ''; Provider = [string]$e.ProviderName; Id = $e.Id } }
        $g = $groups[$gk]
        $g.Count++
        if ($e.TimeCreated -lt $g.First) { $g.First = $e.TimeCreated }
        if ($e.TimeCreated -ge $g.Last -or -not $g.Sample) { $g.Last = $e.TimeCreated; $msg = ''; try { $msg = [string]$e.Message } catch { $null = $_ }; if ($msg) { $g.Sample = ConvertTo-FMShort $msg } }
    }
    $known = @($groups.Values | Where-Object { $_.Entry -and $_.Entry.S -ne 'noise' } | Sort-Object @{ Expression = { if ($_.Entry.D) { 3 } else { switch ($_.Entry.S) { 'crit' { 0 } 'warn' { 1 } default { 2 } } } } }, @{ Expression = { $_.Count }; Descending = $true })
    foreach ($g in $known) {
        $en = $g.Entry
        $st = $en.S
        if ($st -eq 'warn' -and $en.E -gt 0 -and $g.Count -ge $en.E) { $st = 'crit' }
        $title = $en.T + $(if ($g.Split) { ": $($g.Split)" } else { '' })
        $when = if ($g.Count -gt 1) { "dal {0} al {1}" -f (Format-FMDate $g.First), (Format-FMDate $g.Last) } else { Format-FMDate $g.Last }
        $det = "{0} - {1} ({2} {3}, ID {4})" -f $en.M, $when, $en.A, $g.Provider, $g.Id
        if ($g.Sample) { $det += " - Messaggio: " + $g.Sample }
        if ($en.D) { $st = 'info' }   # gia' riassunto nella sezione Stabilita'
        $client = $st -ne 'info' -and $en.A -ne 'Servizi'
        $adv = if ($en.D) { '' } else { $en.C }
        Add-FMItem $S $st $title $(if ($g.Count -eq 1) { '1 volta' } else { "$($g.Count) volte" }) $det $adv $client
    }
    $noise = @($groups.Values | Where-Object { $_.Entry -and $_.Entry.S -eq 'noise' })
    if ($noise.Count) {
        $txt = ($noise | Sort-Object Count -Descending | ForEach-Object { "{0} ({1})" -f $_.Entry.T, $_.Count }) -join ', '
        Add-FMItem $S 'ok' 'Avvisi comuni senza conseguenze' "$(($noise | Measure-Object Count -Sum).Sum) eventi" $txt 'Presenti su quasi tutti i PC Windows: non richiedono interventi.' $false
    }
    $unknown = @($groups.Values | Where-Object { -not $_.Entry } | Sort-Object Count -Descending)
    if ($unknown.Count) {
        $rows = New-Object 'System.Collections.Generic.List[object]'; foreach ($g in ($unknown | Select-Object -First 15)) { $rows.Add(@("$($g.Count)", $g.Provider, "$($g.Id)", (Format-FMDate $g.Last), $g.Sample)) }
        Add-FMTable $S 'Altri errori di sistema (non in archivio)' @('Volte', 'Origine', 'ID', 'Ultimo', 'Messaggio') $rows.ToArray()
    }
    if (-not @($known | Where-Object { -not $_.Entry.D }).Count) { Add-FMItem $S 'ok' 'Eventi rilevanti' "Nessun problema noto negli ultimi $FMDays giorni" '' '' }
}

# --- Report -----------------------------------------------------------------------------------
function Get-FMReportData {
    $sections = foreach ($s in $script:FMSections) {
        $items = @($s.Items.ToArray())
        [pscustomobject]@{ Id = $s.Id; Title = $s.Title; Intro = $s.Intro; Status = $(($w = Get-FMWorst @($items | ForEach-Object { $_.Status })); if ($w -eq 'info') { 'ok' } else { $w }); Items = $items; Tables = @($s.Tables.ToArray()) }
    }
    $all = @($script:FMSections | ForEach-Object { $_.Items } | ForEach-Object { $_ })
    $crit = @($all | Where-Object { $_.Status -eq 'crit' }).Count
    $warn = @($all | Where-Object { $_.Status -eq 'warn' }).Count
    $score = [math]::Max(0, 100 - 15 * $crit - 5 * $warn)
    $overall = if ($crit) { 'crit' } elseif ($warn) { 'warn' } else { 'ok' }
    return [pscustomobject]@{
        Tool = 'FM Radiografia'; Version = $FMVersion; Generated = $script:FMNow.ToString('dd/MM/yyyy HH:mm'); Id = $script:FMNow.ToString('yyyyMMddHHmmss') + '-' + $env:COMPUTERNAME
        ComputerName = $env:COMPUTERNAME; Computer = [string]$script:FMInfo.Computer; Windows = [string]$script:FMInfo.Windows; Days = $FMDays
        Overall = $overall; Score = $score; Critical = $crit; Warnings = $warn; Sections = @($sections)
    }
}

function ConvertTo-FMHtml([object]$Data) {
    $json = $Data | ConvertTo-Json -Depth 12 -Compress
    $json = $json.Replace('</', '<\/').Replace('<!--', '<\!--')
    $title = ('Radiografia {0} - {1}' -f $Data.ComputerName, $Data.Generated)
    $enc = [System.Net.WebUtility]::HtmlEncode($title)
    return $FMReportTemplate.Replace('__FM_TITLE__', $enc).Replace('__FM_JSON__', $json)
}

function Save-FMReport([object]$Data) {
    $desk = [Environment]::GetFolderPath('Desktop')
    $dir = ([string](Read-Host "Cartella per il report [Invio = Desktop: $desk]")).Trim().Trim('"')
    if (-not $dir) { $dir = $desk }
    if (-not (Test-Path -LiteralPath $dir -PathType Container)) { Write-Warning "Cartella non trovata, uso il Desktop: $desk"; $dir = $desk }
    $base = 'FM_Radiografia_{0}_{1}' -f ($env:COMPUTERNAME -replace '[^A-Za-z0-9_-]', '_'), $script:FMNow.ToString('yyyyMMdd_HHmmss')
    $html = Join-Path $dir ($base + '.html')
    $jsonPath = Join-Path $dir ($base + '.json')
    $utf8 = New-Object System.Text.UTF8Encoding $true
    [System.IO.File]::WriteAllText($html, (ConvertTo-FMHtml $Data), $utf8)
    [System.IO.File]::WriteAllText($jsonPath, ($Data | ConvertTo-Json -Depth 12), $utf8)
    return $html
}

function Test-FMHost {
    if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { Write-Warning 'Avviare come amministratore: alcuni controlli (dischi, BitLocker, TPM) lo richiedono.'; return $false }
    if ($PSVersionTable.PSVersion.Major -lt 5 -or $PSVersionTable.PSEdition -eq 'Core') { Write-Warning 'Serve Windows PowerShell 5.1.'; return $false }
    if ([Environment]::Is64BitOperatingSystem -and -not [Environment]::Is64BitProcess) {
        $native = Join-Path $env:windir 'Sysnative\WindowsPowerShell\v1.0\powershell.exe'
        if (-not $PSCommandPath -or -not (Test-Path -LiteralPath $native)) { Write-Warning 'Avviare con Windows PowerShell nativo a 64 bit.'; return $false }
        & $native -NoProfile -ExecutionPolicy Bypass -File $PSCommandPath
        return $false
    }
    return $true
}

function Invoke-FMRadiografia {
    Write-Host ('FM RADIOGRAFIA {0} - check-up del PC in sola lettura' -f $FMVersion) -ForegroundColor Cyan
    if (-not (Test-FMHost)) { return }
    $script:FMNow = Get-Date
    $script:FMEvents = $null
    $script:FMSections = New-Object 'System.Collections.Generic.List[object]'
    $script:FMInfo = @{ Computer = ''; Windows = ''; Build = 0 }
    $checks = @(
        , @('sistema', 'Sistema', 'Identità del PC, versione di Windows e stato di supporto.', 'Test-FMSystem')
        , @('hardware', 'Hardware', 'Processore, memoria e scheda video.', 'Test-FMHardware')
        , @('dischi', 'Dischi e spazio', 'Salute dei dischi (SMART, usura, temperatura) e spazio libero.', 'Test-FMDisks')
        , @('batteria', 'Batteria', 'Usura della batteria rispetto alla capacità originale.', 'Test-FMBattery')
        , @('stabilita', 'Stabilità', "Schermate blu, spegnimenti improvvisi, errori hardware e programmi instabili (ultimi $FMDays giorni).", 'Test-FMStability')
        , @('driver', 'Driver e dispositivi', 'Dispositivi senza driver o con errori.', 'Test-FMDevices')
        , @('sicurezza', 'Sicurezza e licenza', 'Antivirus, firewall, Secure Boot, TPM, BitLocker, licenza e punti di ripristino.', 'Test-FMSecurity')
        , @('aggiornamenti', 'Aggiornamenti', 'Windows Update e riavvii in sospeso.', 'Test-FMUpdates')
        , @('avvio', 'Avvio e prestazioni', 'Tempo di avvio e programmi che partono con Windows.', 'Test-FMStartup')
        , @('rete', 'Rete', 'Schede di rete, Wi-Fi e accesso a Internet.', 'Test-FMNetwork')
        , @('eventi', 'Registro eventi', "Eventi rilevanti degli ultimi $FMDays giorni, spiegati in italiano.", 'Test-FMEventLog')
    )
    $i = 0
    foreach ($c in $checks) {
        $i++
        Write-Host ('[{0}/{1}] {2}...' -f $i, $checks.Count, $c[1])
        $s = New-FMSection $c[0] $c[1] $c[2]
        try {
            $r = & $c[3] $s
            if ($r -eq $false) { [void]$script:FMSections.Remove($s) }
        } catch {
            Add-FMItem $s 'info' 'Controllo non completato' (ConvertTo-FMShort $_.Exception.Message 200) '' '' $false
        }
    }
    $data = Get-FMReportData
    $script:FMReportData = $data
    Write-Host ''
    $color = @{ crit = 'Red'; warn = 'Yellow'; ok = 'Green' }[$data.Overall]
    $label = @{ crit = 'ROSSO - problemi da risolvere'; warn = 'GIALLO - punti di attenzione'; ok = 'VERDE - nessun problema rilevato' }[$data.Overall]
    Write-Host ("Esito: {0}   (critici: {1}, attenzione: {2}, punteggio {3}/100)" -f $label, $data.Critical, $data.Warnings, $data.Score) -ForegroundColor $color
    foreach ($s in $data.Sections) {
        foreach ($it in $s.Items) {
            if ($it.Status -eq 'crit' -or $it.Status -eq 'warn') {
                Write-Host ("  [{0}] {1}: {2} - {3}" -f $(if ($it.Status -eq 'crit') { 'CRITICO' } else { 'ATTENZ.' }), $s.Title, $it.Title, $it.Value) -ForegroundColor $(if ($it.Status -eq 'crit') { 'Red' } else { 'Yellow' })
            }
        }
    }
    try {
        $html = Save-FMReport $data
        $script:FMReportPath = $html
        Write-Host "`nReport salvato: $html" -ForegroundColor Green
        Write-Host 'Il report si apre nel browser: vista Cliente/Tecnico, filtri, note e stampa in PDF.'
        Start-Process -FilePath $html
    } catch { Write-Warning ('Report non salvato: ' + $_.Exception.Message) }
    Write-Host 'Nessuna modifica è stata apportata al PC.'
}

Invoke-FMRadiografia
