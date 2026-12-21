program fm_storage_tests;

{$mode objfpc}{$H+}{$codepage utf8}

uses Classes, SysUtils, LazUTF8, LazFileUtils, fm_storage;

procedure Check(Condition: Boolean; const MessageText: string);
begin
  if not Condition then raise Exception.Create(MessageText);
end;

procedure Run;
var Dir, Path, Original, Backup: string; A, B: TCardState; Rejected: Boolean; Locked: TFileStream;
begin
  Dir := DistributionDirectory + UTF8String('test dati città Ω ') + FormatDateTime('yyyymmdd-hhnnss-zzz', Now) + DirectorySeparator;
  Check(ForceDirectoriesUTF8(Dir), 'Creazione cartella test fallita');
  Path := Dir + 'stato prova.json';
  A.X := 48; A.Y := 96;
  A.Note := 'perché città più Ω 日本語' + LineEnding + 'seconda riga "virgolette"';
  SaveState(Path, A);
  B := LoadState(Path);
  Check((A.X = B.X) and (A.Y = B.Y) and (A.Note = B.Note), 'Round-trip JSON/UTF-8 fallito');
  Check(ReadUTF8(Path + '.bak') = ReadUTF8(Path), 'Backup iniziale non valido');
  Backup := ReadUTF8(Path);
  A.X := 240; A.Y := 480;
  SaveState(Path, A);
  B := LoadState(Path);
  Check((B.X = 240) and (B.Y = 480), 'Ripristino posizione fallito');
  Check(ReadUTF8(Path + '.bak') = Backup, 'Backup non contiene la versione valida precedente');
  Check((SnapCoordinate(-1) = 0) and (SnapCoordinate(37) = 48) and
    (SnapCoordinate(1000) = 480), 'Aggancio a griglia fallito');
  WriteAtomicUTF8(Dir + 'riepilogo.txt', StateSummary(B));
  Check(Pos(A.Note, ReadUTF8(Dir + 'riepilogo.txt')) > 0, 'TXT UTF-8 fallito');
  Original := ReadUTF8(Path);
  A.X := 1;
  Rejected := False;
  try SaveState(Path, A); except on E: Exception do Rejected := True; end;
  Check(Rejected and (ReadUTF8(Path) = Original), 'Stato invalido ha alterato il file');
  WriteAtomicUTF8(Dir + 'corrotto.json', '{');
  Rejected := False;
  try B := LoadState(Dir + 'corrotto.json'); except on E: Exception do Rejected := True; end;
  Check(Rejected, 'JSON corrotto accettato');
  WriteAtomicUTF8(Dir + 'schema.json', '{"schema":2,"app":"Ferrum Machina","x":0,"y":0,"note":""}');
  Rejected := False;
  try B := LoadState(Dir + 'schema.json'); except on E: Exception do Rejected := True; end;
  Check(Rejected, 'Schema futuro accettato');
  Check(ForceDirectoriesUTF8(Dir + 'destinazione.json'), 'Creazione ostacolo fallita');
  Rejected := False;
  try WriteAtomicUTF8(Dir + 'destinazione.json', 'test'); except on E: Exception do Rejected := True; end;
  Check(Rejected, 'Errore sostituzione non segnalato');
  Check(not FileExistsUTF8(Dir + 'destinazione.json.tmp'), 'Temporaneo non ripulito');
  Rejected := False;
  try WriteAtomicUTF8(Dir + 'directory assente' + DirectorySeparator + 'stato.json', 'test');
  except on E: Exception do Rejected := True; end;
  Check(Rejected, 'Errore apertura scrittura non segnalato');
  // File principale corrotto: il salvataggio deve lasciare intatto il backup.
  Backup := ReadUTF8(Path + '.bak');
  WriteAtomicUTF8(Path, '{');
  A.X := 240;
  Rejected := False;
  try SaveState(Path, A); except on E: Exception do Rejected := True; end;
  Check(Rejected and (ReadUTF8(Path + '.bak') = Backup) and (ReadUTF8(Path) = '{'),
    'JSON corrotto ha sovrascritto un backup valido');
  RecoverStateFromBackup(Path); // Il consenso viene provato separatamente nella GUI.
  B := LoadState(Path);
  Check((B.X = 48) and (B.Y = 96) and (ReadUTF8(Path + '.bak') = Backup), 'Recupero backup fallito');
  // Temporaneo residuo: non caricarlo e non sovrascriverlo silenziosamente.
  Original := ReadUTF8(Path);
  WriteAtomicUTF8(Path + '.tmp', 'residuo di prova');
  Rejected := False;
  try SaveState(Path, A); except on E: Exception do Rejected := True; end;
  Check(Rejected and (ReadUTF8(Path) = Original) and
    (ReadUTF8(Path + '.tmp') = 'residuo di prova'), 'Residuo non protetto');
  Check(DeleteFileUTF8(Path + '.tmp'), 'Pulizia residuo di test fallita');
  // Handle aperto: la sostituzione Windows fallisce dopo preparazione e flush.
  {$IFDEF MSWINDOWS}
  Locked := TFileStream.Create(Path, fmOpenRead or fmShareDenyWrite);
  try
    Rejected := False;
    try SaveState(Path, A); except on E: Exception do Rejected := True; end;
    Check(Rejected, 'Sostituzione di file bloccato non ha segnalato errore');
  finally Locked.Free; end;
  Check((ReadUTF8(Path) = Original) and not FileExistsUTF8(Path + '.tmp'),
    'Errore sostituzione ha alterato il principale o lasciato temporanei');
  B := LoadState(Path + '.bak');
  Check(B.Note = A.Note, 'Backup invalido dopo errore sostituzione');
  {$ENDIF}
  WriteAtomicUTF8(Dir + 'utf8-invalido.json', '{"note":"' + #$FF + '"}');
  Rejected := False;
  try B := LoadState(Dir + 'utf8-invalido.json'); except on E: Exception do Rejected := True; end;
  Check(Rejected, 'UTF-8 invalido accettato');
  Check(DistributionDirectory = IncludeTrailingPathDelimiter(ExtractFilePath(ParamStrUTF8(0))),
    'Directory dati diversa da quella eseguibile');
  WriteLn('OK: backup iniziale/precedente, corruzione, recupero, residui, sostituzione fallita.');
  WriteLn('Cartella prove: ', Dir);
  WriteLn('OK: JSON, UTF-8, posizione, griglia, percorsi con spazi, TXT, schema ed errori I/O.');
  WriteLn('Dati di test conservati accanto al programma. Nessuna GUI o shell avviata dai test.');
end;

begin
  try
    if (ParamCount = 2) and (ParamStr(1) = '--expect-write-denied') then begin
      // La directory deve essere predisposta appositamente dal collaudatore.
      try
        WriteAtomicUTF8(IncludeTrailingPathDelimiter(ParamStrUTF8(2)) + 'scrittura-vietata.txt', 'test');
      except on E: Exception do begin
        WriteLn('OK: scrittura negata segnalata: ', E.Message);
        Halt(0);
      end; end;
      raise Exception.Create('La directory consente la scrittura: test negazione fallito');
    end;
    Run;
  except on E: Exception do begin WriteLn(StdErr, 'ERRORE: ', E.Message); Halt(1); end; end;
end.
