# Regole per gli agenti

## Formato

- Utilizzare esclusivamente FMP Schema 1 secondo [FMP_FORMAT.md](FMP_FORMAT.md).
- Salvare i pacchetti come JSON UTF-8 con estensione `.fmp`.
- Rispettare tutti i campi obbligatori ed evitare campi arbitrari.
- Assegnare ID stabili e univoci e conservarli negli aggiornamenti.
- Incrementare la versione del pacchetto a ogni modifica.
- Utilizzare nomi di file descrittivi e coerenti con prefisso `FM_`, senza numero di versione.

## Qualità tecnica

- Verificare sintassi e funzionamento dei comandi nel rispetto del protocollo a basso consumo.
- Consultare fonti documentali attendibili e dichiarare soltanto la compatibilità con versioni del sistema operativo documentate.
- Distinguere la compatibilità teorica dal collaudo reale.
- Utilizzare descrizioni, parole chiave e sintomi in italiano.
- Impostare correttamente requisiti di amministratore e di accesso a Internet, rischio e prerequisiti.
- Utilizzare i parametri nativi di Ferrum Machina quando opportuno.
- Evitare percorsi fissi, nomi di profilo presunti e dipendenze esterne non necessarie.
- Preferire strumenti nativi e funzionamento offline.
- Vietare il download seguito dall'esecuzione automatica di script remoti.
- Richiedere conferma esplicita per le operazioni distruttive.
- Prevedere annullamento, gestione degli errori e riepilogo negli script interattivi.

## Compatibilità Ferrum Machina

- Supportare comandi semplici e script multilinea complessi.
- Tenere conto del parser dei segnaposto di Ferrum Machina, evitare delimitatori consecutivi ambigui quando non necessari e rispettare le regole di quoting dei parametri.
- Conservare la configurazione globale di sicurezza del sistema.
- Aggiungere i pacchetti senza richiedere modifiche al codice di Ferrum Machina.

## Procedure standard

- Definire le procedure come playlist ordinate di comandi e preferire pacchetti autosufficienti.
- Vietare l'esecuzione automatica delle playlist.
- Verificare tutti i riferimenti tra procedure e comandi.
- Inserire i controlli diagnostici prima delle operazioni correttive, quando appropriato.

## Versionamento

- Incrementare la patch per aggiornamenti compatibili o piccole correzioni.
- Incrementare la minor per nuove funzionalità significative.
- Incrementare la major per modifiche sostanziali.
- Documentare sinteticamente le modifiche nei messaggi di commit.
- Aggiornare [INDEX.md](INDEX.md) quando si aggiunge o modifica un pacchetto.

## Privacy

- Escludere dati dei clienti, lavorazioni FM, credenziali, password, token e informazioni aziendali riservate.
- Escludere output diagnostici reali contenenti dati personali.

## Protocollo a basso consumo

- Limitare le verifiche alla validazione strutturale e ai controlli statici pertinenti.
- Escludere Computer Use, interazioni con il desktop, screenshot, esecuzione reale di comandi di manutenzione e collaudi distruttivi.
- Evitare documentazione ridondante.
- Riservare il collaudo reale in laboratorio al proprietario.
- Dichiarare superati soltanto i collaudi effettivamente svolti e superati.
