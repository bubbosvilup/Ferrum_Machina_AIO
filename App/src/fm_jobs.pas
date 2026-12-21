unit fm_jobs;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses Classes, SysUtils, fpjson;

type
  EJobExists = class(Exception);
  TJob = class
  private
    FData: TJSONObject;
    FPath, FSnapshot: string;
    function GetNumber: string;
    function GetDevice: string;
    function GetFamily: string;
    function GetVersion: string;
    function GetDescription: string;
    function GetNotes: string;
  public
    destructor Destroy; override;
    class function CreateJob(const Number, Device, Family, Version: string): TJob;
    class function LoadJob(const Path: string): TJob;
    procedure Save(const Description, Notes: string);
    function Document: TJSONObject;
    procedure SaveDocument(Data: TJSONObject);
    property Path: string read FPath;
    property Number: string read GetNumber;
    property Device: string read GetDevice;
    property Family: string read GetFamily;
    property Version: string read GetVersion;
    property Description: string read GetDescription;
    property Notes: string read GetNotes;
  end;

function WorkDirectory: string;
procedure EnsureWorkDirectory;
procedure ValidateJobNumber(const Value: string);
function JobPath(const Number: string): string;
procedure FillOSVersions(const Family: string; Items: TStrings);
function HasValidJobBackup(const Path: string): Boolean;
procedure RecoverJobBackup(const Path: string);

const
  OtherMacVersion = 'Altra versione';
  // Le card conservano il testo completo dei comandi (originale, corrente, risolto) e lo
  // storico quello di ogni esecuzione: con script PowerShell estesi 1 MiB non basta.
  MaxJobBytes = 8 * 1048576;

implementation

uses jsonparser, LazUTF8, LazFileUtils, fm_storage, fm_identity
  {$IFDEF MSWINDOWS}, Windows{$ENDIF};

procedure RejectLink(const Path: string);
{$IFDEF MSWINDOWS}
var Attributes: DWORD;
{$ENDIF}
begin
  {$IFDEF MSWINDOWS}
  Attributes := GetFileAttributesW(PWideChar(UTF8Decode(Path)));
  if (Attributes <> INVALID_FILE_ATTRIBUTES) and
    ((Attributes and FILE_ATTRIBUTE_REPARSE_POINT) <> 0) then
    raise Exception.Create('Collegamento non ammesso per i dati: ' + Path);
  {$ENDIF}
end;

function WorkDirectory: string;
begin
  Result := IncludeTrailingPathDelimiter(DistributionDirectory + 'Lavorazioni');
  RejectLink(ExcludeTrailingPathDelimiter(Result));
end;

procedure EnsureWorkDirectory;
begin
  if not ForceDirectoriesUTF8(WorkDirectory) then
    raise Exception.Create('Impossibile creare la cartella Lavorazioni.');
end;

procedure ValidateJobNumber(const Value: string);
var I, Dot: Integer; Stem: string;
begin
  if (Value = '') or (Trim(Value) <> Value) or
    (FindInvalidUTF8Codepoint(PChar(Value), Length(Value)) <> -1) then
    raise Exception.Create('Numero lavorazione obbligatorio, senza spazi iniziali o finali.');
  if (UTF8Length(Value) > 80) or (Value[Length(Value)] = '.') then
    raise Exception.Create('Numero troppo lungo o terminante con un punto.');
  for I := 1 to Length(Value) do
    if (Ord(Value[I]) < 32) or (Value[I] in ['<', '>', ':', '"', '/', '\', '|', '?', '*']) then
      raise Exception.Create('Numero non valido per un nome file Windows/macOS.');
  if (Value = '.') or (Value = '..') then
    raise Exception.Create('Percorsi relativi non ammessi.');
  Dot := Pos('.', Value);
  if Dot = 0 then Dot := Length(Value) + 1;
  Stem := UTF8UpperCase(Trim(Copy(Value, 1, Dot - 1)));
  if (Stem = 'CON') or (Stem = 'PRN') or (Stem = 'AUX') or (Stem = 'NUL') or
    (Stem = 'CLOCK$') or (Stem = 'CONIN$') or (Stem = 'CONOUT$') or
    ((Length(Stem) = 4) and ((Copy(Stem, 1, 3) = 'COM') or (Copy(Stem, 1, 3) = 'LPT'))
      and (Stem[4] in ['1'..'9'])) or
    (Stem = UTF8String('COM¹')) or (Stem = UTF8String('COM²')) or (Stem = UTF8String('COM³')) or
    (Stem = UTF8String('LPT¹')) or (Stem = UTF8String('LPT²')) or (Stem = UTF8String('LPT³')) then
    raise Exception.Create('Nome riservato Windows: scegliere un altro numero.');
end;

function JobPath(const Number: string): string;
begin
  ValidateJobNumber(Number);
  Result := WorkDirectory + Number + '.json';
  if Length(UTF8Decode(Result)) > 240 then
    raise Exception.Create('Percorso troppo lungo per il target Windows legacy.');
end;

procedure CheckPath(const Path: string);
var Full: string;
begin
  Full := ExpandFileNameUTF8(Path);
  if CompareText(ExtractFilePath(Full), WorkDirectory) <> 0 then
    raise Exception.Create('Selezionare un JSON nella cartella Lavorazioni della distribuzione.');
  if CompareText(ExtractFileExt(Full), '.json') <> 0 then
    raise Exception.Create('Selezionare un file JSON.');
  ValidateJobNumber(ChangeFileExt(ExtractFileName(Full), ''));
  RejectLink(Full); RejectLink(Full + '.bak'); RejectLink(Full + '.tmp');
  RejectLink(Full + '.bak.tmp');
end;

procedure FillOSVersions(const Family: string; Items: TStrings);
begin
  Items.Clear;
  if Family = 'Windows' then
    Items.Text := 'XP'#10'Vista'#10'7'#10'8'#10'8.1'#10'10'#10'11'
  else if Family = 'Mac' then
    Items.Text := 'Tiger 10.4'#10'Leopard 10.5'#10'Snow Leopard 10.6'#10'Lion 10.7'#10+
      'Mountain Lion 10.8'#10'Mavericks 10.9'#10'Yosemite 10.10'#10'El Capitan 10.11'#10+
      'Sierra 10.12'#10'High Sierra 10.13'#10'Mojave 10.14'#10'Catalina 10.15'#10+
      'Big Sur 11'#10'Monterey 12'#10'Ventura 13'#10'Sonoma 14'#10'Sequoia 15'#10+
      'Tahoe 26'#10 + OtherMacVersion;
end;

procedure ValidateIdentity(const Number, Device, Family, Version: string);
var Versions: TStringList;
begin
  ValidateJobNumber(Number);
  if (Device <> 'Fisso') and (Device <> 'Notebook') then
    raise Exception.Create('Selezionare Fisso o Notebook.');
  if (Family <> 'Windows') and (Family <> 'Mac') then
    raise Exception.Create('Selezionare Windows o Mac.');
  if (Trim(Version) = '') or (Length(Version) > 160) then
    raise Exception.Create('Versione del sistema operativo obbligatoria (massimo 160 byte).');
  Versions := TStringList.Create;
  try
    FillOSVersions(Family, Versions);
    if (Family = 'Windows') and (Versions.IndexOf(Version) < 0) then
      raise Exception.Create('Versione Windows non prevista.');
    if (Family = 'Mac') and (Version = OtherMacVersion) then
      raise Exception.Create('Specificare manualmente la versione Mac.');
  finally Versions.Free; end;
end;

function ParseJob(const Content: string): TJSONObject;
var Data: TJSONData; Obj: TJSONObject; I: Integer;
  function Required(const Key: string; Kind: TJSONType): TJSONData;
  begin
    Result := Obj.Find(Key);
    if (Result = nil) then raise Exception.Create('Campo mancante: ' + Key);
    if Result.JSONType <> Kind then raise Exception.Create('Tipo non valido: ' + Key);
  end;
  procedure CheckTime(const Key: string);
  var Value: string; Y, M, D, H, N, S: Word; Stamp: TDateTime;
  begin
    Value := Required(Key, jtString).AsString;
    if (Length(Value) <> 19) or (Value[5] <> '-') or (Value[8] <> '-') or
      (Value[11] <> 'T') or (Value[14] <> ':') or (Value[17] <> ':') then
      raise Exception.Create('Data/ora non valida: ' + Key);
    Y := StrToInt(Copy(Value, 1, 4)); M := StrToInt(Copy(Value, 6, 2));
    D := StrToInt(Copy(Value, 9, 2)); H := StrToInt(Copy(Value, 12, 2));
    N := StrToInt(Copy(Value, 15, 2)); S := StrToInt(Copy(Value, 18, 2));
    if not TryEncodeDate(Y, M, D, Stamp) or not TryEncodeTime(H, N, S, 0, Stamp) then
      raise Exception.Create('Data/ora fuori intervallo: ' + Key);
  end;
begin
  if (Length(Content) > MaxJobBytes) or
    (FindInvalidUTF8Codepoint(PChar(Content), Length(Content)) <> -1) then
    raise Exception.Create('JSON troppo grande o codifica UTF-8 non valida.');
  Data := GetJSON(Content);
  try
    if Data.JSONType <> jtObject then raise Exception.Create('JSON lavorazione non valido.');
    Obj := TJSONObject(Data);
    for I := 0 to Obj.Count - 1 do
      if Obj.IndexOfName(Obj.Names[I]) <> I then
        raise Exception.Create('Campo JSON duplicato: ' + Obj.Names[I]);
    if Required('schema', jtNumber).AsFloat <> 1 then
      raise Exception.Create('Versione schema lavorazione non supportata.');
    if (Required('app', jtString).AsString <> ApplicationName) or
      (Required('document_type', jtString).AsString <> 'work_order') then
      raise Exception.Create('Il JSON non è una lavorazione Ferrum Machina.');
    ValidateIdentity(Required('number', jtString).AsString,
      Required('device', jtString).AsString, Required('os_family', jtString).AsString,
      Required('os_version', jtString).AsString);
    CheckTime('created_at'); CheckTime('modified_at');
    Required('description', jtString); Required('notes', jtString);
    Required('history', jtArray); Required('procedures', jtArray);
    Required('cards', jtArray); Required('checkpoint', jtObject);
    Result := Obj;
  except Data.Free; raise; end;
end;

procedure ValidateContent(const Content: string);
var Data: TJSONObject;
begin
  Data := ParseJob(Content); Data.Free;
end;

procedure CheckNumberPath(const Path: string; Data: TJSONObject);
begin
  if CompareText(ExpandFileNameUTF8(Path), JobPath(Data.Get('number', ''))) <> 0 then
    raise Exception.Create('Il numero nel JSON non coincide con il nome del file.');
end;

class function TJob.CreateJob(const Number, Device, Family, Version: string): TJob;
var Data: TJSONObject; Content, Stamp, Target: string;
begin
  ValidateIdentity(Number, Device, Family, Version);
  Target := JobPath(Number); EnsureWorkDirectory; CheckPath(Target);
  if FileExistsUTF8(Target) then raise EJobExists.Create('Lavorazione già esistente.');
  if FileExistsUTF8(Target + '.bak') or FileExistsUTF8(Target + '.tmp') or
    FileExistsUTF8(Target + '.bak.tmp') then
    raise Exception.Create('Backup o temporaneo già presente: verificare e recuperare prima di creare.');
  Data := TJSONObject.Create;
  try
    Stamp := FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', Now);
    Data.Add('schema', 1); Data.Add('app', ApplicationName);
    Data.Add('document_type', 'work_order'); Data.Add('number', Number);
    Data.Add('device', Device); Data.Add('os_family', Family); Data.Add('os_version', Version);
    Data.Add('created_at', Stamp); Data.Add('modified_at', Stamp);
    Data.Add('description', ''); Data.Add('notes', '');
    Data.Add('history', TJSONArray.Create); Data.Add('procedures', TJSONArray.Create);
    Data.Add('cards', TJSONArray.Create); Data.Add('checkpoint', TJSONObject.Create);
    Content := Data.FormatJSON + LineEnding;
    WriteValidatedUTF8(Target + '.bak', Content, @ValidateContent, False);
    WriteValidatedUTF8(Target, Content, @ValidateContent, False);
  finally Data.Free; end;
  Result := LoadJob(Target);
end;

class function TJob.LoadJob(const Path: string): TJob;
var Content: string; Data: TJSONObject;
begin
  CheckPath(Path);
  Content := ReadUTF8(Path, MaxJobBytes); Data := ParseJob(Content);
  try CheckNumberPath(Path, Data); except Data.Free; raise; end;
  Result := TJob.Create;
  Result.FData := Data; Result.FPath := ExpandFileNameUTF8(Path);
  Result.FSnapshot := Content;
end;

procedure TJob.Save(const Description, Notes: string);
var Candidate: TJSONObject;
begin
  if (Description = Self.Description) and (Notes = Self.Notes) then Exit;
  Candidate := TJSONObject(FData.Clone);
  try
    Candidate.Strings['description'] := Description;
    Candidate.Strings['notes'] := Notes;
    Candidate.Strings['modified_at'] := FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', Now);
    SaveDocument(Candidate);
  finally Candidate.Free; end;
end;

function TJob.Document: TJSONObject;
begin Result := TJSONObject(FData.Clone); end;

procedure TJob.SaveDocument(Data: TJSONObject);
const Identity: array[0..7] of string = ('schema','app','document_type','number','device','os_family','os_version','created_at');
var Candidate: TJSONObject; Previous, Content: string; I: Integer;
begin
  Content := Data.FormatJSON + LineEnding;
  ValidateContent(Content);
  for I := 0 to High(Identity) do
    if Data.Find(Identity[I]).AsJSON <> FData.Find(Identity[I]).AsJSON then
      raise Exception.Create('Identità della lavorazione non modificabile.');
  if Data.AsJSON = FData.AsJSON then Exit;
  CheckPath(FPath);
  Previous := ReadUTF8(FPath, MaxJobBytes); ValidateContent(Previous);
  if Previous <> FSnapshot then
    raise Exception.Create('File modificato da un altro processo. Modifiche locali conservate: non sovrascritto.');
  Candidate := TJSONObject(Data.Clone);
  try
    // Verificare entrambi i temporanei prima di aggiornare il backup.
    if FileExistsUTF8(FPath + '.tmp') or DirectoryExistsUTF8(FPath + '.tmp') or
      FileExistsUTF8(FPath + '.bak.tmp') or DirectoryExistsUTF8(FPath + '.bak.tmp') then
      raise Exception.Create('Temporaneo residuo: verificare manualmente prima di salvare.');
    WriteValidatedUTF8(FPath + '.bak', Previous, @ValidateContent);
    WriteValidatedUTF8(FPath, Content, @ValidateContent);
    FData.Free; FData := Candidate; Candidate := nil; FSnapshot := Content;
  finally Candidate.Free; end;
end;

function HasValidJobBackup(const Path: string): Boolean;
var Data: TJSONObject;
begin
  Result := False;
  try
    CheckPath(Path); Data := ParseJob(ReadUTF8(Path + '.bak', MaxJobBytes));
    try CheckNumberPath(Path, Data); Result := True; finally Data.Free; end;
  except Result := False; end;
end;

procedure RecoverJobBackup(const Path: string);
var Content: string; Data: TJSONObject;
begin
  CheckPath(Path); Content := ReadUTF8(Path + '.bak', MaxJobBytes); Data := ParseJob(Content);
  try CheckNumberPath(Path, Data); finally Data.Free; end;
  WriteValidatedUTF8(Path, Content, @ValidateContent);
end;

destructor TJob.Destroy;
begin FData.Free; inherited Destroy; end;
function TJob.GetNumber: string; begin Result := FData.Get('number', ''); end;
function TJob.GetDevice: string; begin Result := FData.Get('device', ''); end;
function TJob.GetFamily: string; begin Result := FData.Get('os_family', ''); end;
function TJob.GetVersion: string; begin Result := FData.Get('os_version', ''); end;
function TJob.GetDescription: string; begin Result := FData.Get('description', ''); end;
function TJob.GetNotes: string; begin Result := FData.Get('notes', ''); end;

end.
