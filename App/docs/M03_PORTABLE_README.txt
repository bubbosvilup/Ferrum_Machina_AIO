Ferrum Machina (FM) 0.1.0 - Nicco
M03: banco di lavoro, Windows i386 / Lazarus LCL Win32.

Le nuove lavorazioni partono vuote. Importa una card DEMO dalla ricerca oppure
la procedura DEMO con le sei categorie. Sono dati dimostrativi, non un catalogo reale.
Esegui e l'esportazione TXT sono disabilitati (milestone M05/M06).
Copia usa il comando corrente, anche modificato e multilinea.

Trascina la card dall'intestazione: al rilascio si aggancia alla griglia 24 px.
Destinazione occupata: card lasciata alla posizione precedente.
Con il focus sull'intestazione, le frecce spostano la card sulla griglia.
I controlli N e v aprono note ed esito nel pannello temporaneo associato a destra.
Le card mantengono dimensioni e coordinate; il pannello non le sovrappone.
La X della card richiede conferma. Annulla ultima rimozione conserva anche lo
stato e le note; se la posizione originale è occupata, spostare l'occupante e riprovare.

Autosalvataggio dopo 800 ms di pausa; durante il trascinamento nessuna scrittura.
In caso di errore il banco resta aperto con le modifiche: correggere la causa
e riprovare tornando al menu o chiudendo la finestra.
JSON e backup in Lavorazioni, recupero soltanto dopo conferma.
Una sola istanza scrivente per cartella, massimo 1 MiB per JSON.
Nessuna garanzia contro perdita di alimentazione o rimozione del supporto.

Gli OS delle lavorazioni non certificano la compatibilità di FM.
XP/USB reali e DPI diversi ancora da collaudare; regressioni R3 pendenti e non bloccanti.
Offline, nessuna dipendenza runtime da installare, eseguibile non firmato.
