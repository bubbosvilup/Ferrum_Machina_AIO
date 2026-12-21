# M01 — verifiche dirette dell'agente, 7 dicembre 2026

Sistema di sviluppo Windows 11; eseguibile provato direttamente dalla cartella
`dist/Ferrum Machina M01/FerrumMachina.exe`, mediante skill Computer Use.
Nessuna conferma manuale del proprietario attribuita a queste prove.

- Menu visibile, finestra normale verticale; screenshot originale salvato come
  [m01-menu.jpg](m01-menu.jpg), senza modifiche grafiche.
- NUOVA: clic sul pulsante reale, dialogo con testo «Nuova lavorazione:
  funzionalità prevista in M02.»; Invio chiude il dialogo.
- Tab: focus da NUOVA a CARICA; Spazio mostra «Carica lavorazione:
  selezione prevista in M02.»; Invio ritorna al menu.
- Tab da CARICA a EXIT, Maiusc+Tab torna a CARICA; focus confermato
  dall'albero di accessibilità.
- Massimizza e Ripristina della finestra: layout verificato visivamente.
- Tentativo di trascinamento del bordo senza variazione osservata: nessun
  risultato positivo attribuito. La copertura delle dimensioni 320×360 e
  800×600 è fornita separatamente dal test LCL in m01-menu-test.log.
- Clic EXIT: processo FerrumMachina non più presente nel controllo successivo.
- Nuovo avvio portable: menu nuovamente visibile e NUOVA inizialmente a fuoco.
- Clic X nativa: controllo successivo conferma processo terminato.

Nessuna automazione di terminali, acquisizione di output CMD o nuova prova
XP/USB effettuata. Nessun dato operativo scritto dal menu.
