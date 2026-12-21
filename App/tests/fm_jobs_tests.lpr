program fm_jobs_tests;
{$mode objfpc}{$H+}{$codepage utf8}
uses Classes, SysUtils, fpjson, jsonparser, LazFileUtils, fm_jobs, fm_storage;

procedure Check(Condition: Boolean; const Text: string);
begin if not Condition then raise Exception.Create(Text); end;

procedure PutRaw(const Path, Content: string);
var S: TFileStream;
begin
  S := TFileStream.Create(Path, fmCreate);
  try if Content <> '' then S.WriteBuffer(Content[1], Length(Content)); finally S.Free; end;
end;

procedure ValidJSON(const Content: string);
var Data: TJSONData;
begin Data := GetJSON(Content); Data.Free; end;

procedure RejectNumber(const Value: string);
var Failed: Boolean;
begin
  Failed := False;
  try ValidateJobNumber(Value); except Failed := True; end;
  Check(Failed, 'Identificativo accettato: ' + Value);
end;

procedure RejectLoad(const Path: string);
var Job: TJob; Failed: Boolean;
begin
  Failed := False;
  try Job := TJob.LoadJob(Path); Job.Free; except Failed := True; end;
  Check(Failed, 'File non valido accettato: ' + Path);
end;

// Script PowerShell estesi (Debloat, Radiografia...) restano nella card e nello storico:
// una lavorazione realistica supera 1 MiB e deve restare salvabile fino a MaxJobBytes.
procedure LargeJobChecks;
var Big: TJob; Again: TJob; Text, BigPath: string; Failed: Boolean;
begin
  Big := TJob.CreateJob('grande', 'Fisso', 'Windows', '11');
  try
    BigPath := Big.Path;
    Text := StringOfChar('x', 3 * 1048576);
    Big.Save(Text, 'note');
    Check(Length(ReadUTF8(BigPath, MaxJobBytes)) > 3 * 1048576, 'Lavorazione da 3 MiB non salvata');
    Again := TJob.LoadJob(BigPath);
    try Check(Again.Description = Text, 'Lavorazione grande non riletta'); finally Again.Free; end;
    Check(HasValidJobBackup(BigPath), 'Backup della lavorazione grande non valido');
    Failed := False;
    try Big.Save(StringOfChar('y', MaxJobBytes), 'note'); except Failed := True; end;
    Check(Failed and (Big.Description = Text), 'Lavorazione oltre MaxJobBytes accettata');
  finally Big.Free; end;
end;

procedure Run;
var Job, Reloaded: TJob; Path, Before, Backup, Content: string;
  Obj: TJSONObject; Versions: TStringList; Failed: Boolean; Lock: TFileStream;
begin
  Check(not DirectoryExistsUTF8(WorkDirectory), 'Eseguire in una nuova cartella dedicata.');
  RejectNumber(''); RejectNumber('../x'); RejectNumber('..\x'); RejectNumber('C:\x');
  RejectNumber('/tmp/x'); RejectNumber('a:b'); RejectNumber('CON'); RejectNumber('con.txt');
  RejectNumber('NUL'); RejectNumber('PRN'); RejectNumber('AUX'); RejectNumber('COM1');
  RejectNumber('LPT9.txt'); RejectNumber('COM¹'); RejectNumber('a?'); RejectNumber('a*');
  RejectNumber('a|b'); RejectNumber('a"b'); RejectNumber('a<'); RejectNumber('a>');
  RejectNumber('a.'); RejectNumber('a '); RejectNumber(' a'); RejectNumber('.');
  RejectNumber('..'); RejectNumber('a'#10'b'); RejectNumber(StringOfChar('x', 81));
  ValidateJobNumber('00010482'); ValidateJobNumber('prova città Ω');
  Path := JobPath('00010482');
  Job := TJob.CreateJob('00010482', 'Notebook', 'Windows', 'XP');
  try
    Check(Job.Number = '00010482', 'Zeri iniziali persi');
    Check(FileExistsUTF8(Path) and FileExistsUTF8(Path + '.bak'), 'Percorso o backup iniziale errato');
    Before := ReadUTF8(Path);
    Failed := False;
    try WriteValidatedUTF8(Path, Before, @ValidJSON, False); except Failed := True; end;
    Check(Failed and (ReadUTF8(Path) = Before), 'Pubblicazione senza sostituzione non rispettata');
    LargeJobChecks;
    Obj := TJSONObject(GetJSON(Before));
    try
      Check((TJSONArray(Obj.Find('history')).Count = 0) and
        (TJSONArray(Obj.Find('procedures')).Count = 0) and
        (TJSONArray(Obj.Find('cards')).Count = 0) and
        (TJSONObject(Obj.Find('checkpoint')).Count = 0), 'Stato iniziale non vuoto');
      Check((Obj.Get('created_at', '') <> '') and
        (Obj.Get('created_at', '') = Obj.Get('modified_at', '')), 'Timestamp iniziali errati');
    finally Obj.Free; end;
    Check(Job.Description = '', 'Descrizione iniziale non vuota');
    Failed := False;
    try Reloaded := TJob.CreateJob('00010482', 'Fisso', 'Mac', 'Tahoe 26'); Reloaded.Free;
    except on E: EJobExists do Failed := True; end;
    Check(Failed and (ReadUTF8(Path) = Before), 'Duplicato sovrascritto');
    Job.Save('Problema città Ω', 'Note UTF-8: 日本語, è, Ω');
    Check(ReadUTF8(Path + '.bak') = Before, 'Backup precedente non conservato');
    Reloaded := TJob.LoadJob(Path);
    try
      Check((Reloaded.Description = UTF8String('Problema città Ω')) and
        (Reloaded.Notes = UTF8String('Note UTF-8: 日本語, è, Ω')), 'Unicode/ripristino alterato');
      Before := ReadUTF8(Path); Reloaded.Save(Reloaded.Description, Reloaded.Notes);
      Check(ReadUTF8(Path) = Before, 'Caricamento/salvataggio invariato modifica il file');
    finally Reloaded.Free; end;
    Backup := ReadUTF8(Path + '.bak'); PutRaw(Path, '{corrotto');
    Check(HasValidJobBackup(Path), 'Backup valido non riconosciuto'); RejectLoad(Path);
    Failed := False;
    try Job.Save('Non salvare', 'Corrotto'); except Failed := True; end;
    Check(Failed and (ReadUTF8(Path + '.bak') = Backup), 'Corrotto ha sostituito il backup');
    Check(ReadUTF8(Path) = '{corrotto', 'Corrotto sovrascritto senza recupero');
    RecoverJobBackup(Path); Check(ReadUTF8(Path) = Backup, 'Recupero non fedele');
    DeleteFileUTF8(Path); RejectLoad(Path);
    Check(HasValidJobBackup(Path), 'Recupero principale mancante');
    RecoverJobBackup(Path);
  finally Job.Free; end;

  Job := TJob.LoadJob(Path);
  try
    Before := ReadUTF8(Path); Backup := ReadUTF8(Path + '.bak');
    Lock := TFileStream.Create(Path, fmOpenReadWrite or fmShareExclusive);
    try RejectLoad(Path); finally Lock.Free; end;
    PutRaw(Path + '.bak', '{backup corrotto');
    Check(not HasValidJobBackup(Path), 'Backup corrotto accettato');
    Failed := False;
    try RecoverJobBackup(Path); except Failed := True; end;
    Check(Failed and (ReadUTF8(Path) = Before), 'Recupero invalido ha alterato il principale');
    PutRaw(Path + '.bak', Backup);
    PutRaw(Path + '.tmp', 'residuo'); Failed := False;
    try Job.Save('nuovo', 'note'); except Failed := True; end;
    Check(Failed and (ReadUTF8(Path) = Before) and
      (ReadUTF8(Path + '.bak') = Backup), 'Temporaneo non protegge principale/backup');
    DeleteFileUTF8(Path + '.tmp');
    Lock := TFileStream.Create(Path, fmOpenRead or fmShareDenyWrite);
    try
      Failed := False;
      try Job.Save('errore sostituzione', 'modifiche locali'); except Failed := True; end;
      Check(Failed and (ReadUTF8(Path) = Before) and (Job.Description = ''), 'Sostituzione fallita non gestita');
    finally Lock.Free; end;
    Job.Save('Riprova riuscita', 'Modifiche conservate dal chiamante');
    Before := ReadUTF8(Path);
    Obj := TJSONObject(GetJSON(Before));
    try
      Obj.Add('future_field', 'da preservare');
      TJSONArray(Obj.Find('cards')).Add(TJSONObject.Create(['command', 'NON ESEGUIRE']));
      PutRaw(Path, Obj.FormatJSON + LineEnding);
    finally Obj.Free; end;
    Failed := False;
    try Job.Save('conflitto', ''); except Failed := True; end;
    Check(Failed, 'Modifiche esterne sovrascritte');
  finally Job.Free; end;
  Job := TJob.LoadJob(Path);
  try
    Job.Save('Test campi futuri', 'note');
    Content := ReadUTF8(Path);
    Check((Pos('future_field', Content) > 0) and (Pos('NON ESEGUIRE', Content) > 0), 'Campi non M02 persi');
    Before := Content;
    Obj := TJSONObject(GetJSON(Content));
    try Obj.Integers['schema'] := 99; PutRaw(Path, Obj.AsJSON); finally Obj.Free; end;
    RejectLoad(Path);
    PutRaw(Path, Before);
    PutRaw(JobPath('diverso'), Before); RejectLoad(JobPath('diverso'));
    PutRaw(Path, #255); RejectLoad(Path);
    PutRaw(Path, '{}'); RejectLoad(Path);
    PutRaw(Path, Before);
    RejectLoad(DistributionDirectory + 'fuori.json');
  finally Job.Free; end;
  Versions := TStringList.Create;
  try
    FillOSVersions('Windows', Versions); Check((Versions.Count = 7) and (Versions[6] = '11'), 'Elenco Windows errato');
    FillOSVersions('Mac', Versions); Check((Versions.Count = 19) and (Versions[17] = 'Tahoe 26'), 'Elenco Mac errato');
    FillOSVersions('Windows', Versions); Check(Versions.IndexOf('Tahoe 26') = -1, 'Cambio famiglia non resetta elenco');
  finally Versions.Free; end;
  Job := TJob.CreateJob('Mac-città-Ω', 'Fisso', 'Mac', 'Versione personalizzata Ω'); Job.Free;
  WriteLn('OK: creazione/caricamento, zeri iniziali, Unicode, schema, versioni, timestamp, campi futuri.');
  WriteLn('OK: identificativi, traversal, duplicati, corruzione, backup, recupero, temporanei, conflitti, I/O e riprova.');
end;

var J: TJob; Failed: Boolean;
begin
  try
    if ParamStr(1) = '--expect-write-denied' then begin
      Failed := False;
      try J := TJob.CreateJob('negata', 'Fisso', 'Windows', '11'); J.Free; except Failed := True; end;
      Check(Failed and not FileExistsUTF8(JobPath('negata')), 'Scrittura negata non gestita');
      WriteLn('OK: directory Lavorazioni non scrivibile, errore esplicito, nessun principale creato.');
    end else Run;
  except on E: Exception do begin WriteLn('ERRORE: ', E.Message); Halt(1); end; end;
end.
