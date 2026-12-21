# M06 — esportazione TXT

Approvazione del proprietario: M06 approvata dopo una sola revisione diagnostica. Dal TXT esclusi coordinate ed eventi card_moved, mantenuti nel JSON operativo; restano i contenuti diagnostici e gli eventi significativi. Test mirato aggiornato e superato. Autorizzati consolidamento M06 e successiva M07.

- M05 consolidata e verificata su origin/main: `7e5869738506960fa045efdecea794f704b8d5f0`. Commit/fast-forward/push ordinari da `4d1923f`; fetch e ls-remote concordanti. Prima dell'integrazione superati build i386 e test console whoami. Altre funzionalità M05 collaudate positivamente dal proprietario; whoami R2 manuale ancora pendente. Creato feature/m06-export.
- Pulsante TXT esistente operativo, senza cambio di layout: riepilogo UTF-8 in `Lavorazioni/NUMERO_riepilogo.txt`, percorso nello stato e tooltip, errore esplicito, nessun Salva con nome. Lettura di una copia in memoria, inclusi cambiamenti pendenti; nessun salvataggio JSON, cambio degli esiti o consolidamento dello storico causato dall'esportazione.
- Riepilogo completo: identità/date, problema, procedure, conteggi e gruppi dei quattro esiti manuali, dati di ogni card anche compatta, comandi originali/correnti, note, richieste e risultati shell con timestamp/dettagli, storico completo e rimozioni conservate. Multilinea e Unicode mantenuti; nessuna interpretazione delle note o risultato diagnostico inventato. Avvio accettato esplicitamente distinto da completamento/successo.
- Riutilizzata WriteAtomicUTF8: temporaneo accanto al TXT, flush e sostituzione controllata. TXT precedente conservato sugli errori verificati; nessuna modifica al meccanismo JSON/backup. Protezione invariata e limiti su interruzioni di alimentazione/USB non promossi a garanzia.
- Build Windows i386 riuscita, Lazarus 4.8/FPC 3.2.2/LCL Win32; solo warning preesistente MainFormOnTaskBar non portabile. Nessuna dipendenza aggiuntiva.
- Test console fm_export_tests superato: vuota, quattro stati, Unicode/multilinea, originale/corrente/storico avviato, compatte, rimosse, procedure/note, modifiche non salvate, sovrascrittura, dati UTF-8 invalidi, errore reale con TXT in sola lettura e temporaneo residuo. Verificati TXT precedente, JSON/backup e stato/pending invariati. Nessuna GUI o shell, nessuna regressione generale ripetuta. Riproduzione: `scripts/test-export.ps1 -Build`.
- Portable: `C:\Users\be_fr\ITHelper\dist\Ferrum Machina M06\FerrumMachina.exe`, Catalogo, LEGGIMI e SHA256, generata con scripts/package-m06.ps1. Esempio generato dal test: [TXT sintetico](examples/M06_SYNTHETIC_riepilogo.txt); gli eventi di avvio nell'esempio sono fittizi, nessun processo lanciato.

## Checklist manuale

1. Premere TXT su lavorazione vuota e completa, anche subito dopo una modifica: leggere percorso/conferma e contenuti correnti, senza Salva con nome.
2. Controllare card compatte, quattro esiti, multilinea/Unicode, note, procedure, storico avvii/errori e rimozioni conservate. Esportare nuovamente e verificare la sostituzione.
3. Su copia di prova, rendere il TXT non scrivibile: errore chiaro e precedente conservato. Verificare che il pulsante non esegua comandi o assegni esiti.

Limiti: rimozioni più vecchie possono conservare solo titolo/ID/eventi, non l'intera card; l'ultimo checkpoint rimosso viene esportato integralmente. Annullamenti non registrati in M05 non vengono ricostruiti. Timestamp degli eventi pendenti non inventati. Collaudo GUI M06, whoami R2 manuale e regressioni XP/USB pendenti. Nessun commit/push/merge M06; M07 non iniziata.
