unit fm_storage;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses Classes, SysUtils;

type
  TUTF8Validator = procedure(const Content: string);
  TCardState = record
    X, Y: Integer;
    Note: string;
  end;

const
  GridSize = 24;
  MaxCoordinate = 480;

function DistributionDirectory: string;
function SnapCoordinate(Value: Integer): Integer;
procedure WriteAtomicUTF8(const Path, Content: string);
procedure WriteValidatedUTF8(const Path, Content: string;
  Validator: TUTF8Validator; ReplaceExisting: Boolean = True);
function ReadUTF8(const Path: string; MaxBytes: Int64 = 1048576): string;
procedure SaveState(const Path: string; const State: TCardState);
function LoadState(const Path: string): TCardState;
procedure RecoverStateFromBackup(const Path: string);
function StateSummary(const State: TCardState): string;

implementation

uses fpjson, jsonparser, LazFileUtils, LazUTF8
  {$IFDEF MSWINDOWS}, Windows{$ELSE}, BaseUnix{$ENDIF};

function DistributionDirectory: string;
begin
  // macOS M00: distribuzione come eseguibile semplice, non bundle .app.
  Result := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStrUTF8(0)));
end;

function SnapCoordinate(Value: Integer): Integer;
begin
  if Value < 0 then Value := 0;
  if Value > MaxCoordinate then Value := MaxCoordinate;
  Result := ((Value + GridSize div 2) div GridSize) * GridSize;
end;

function ReadUTF8(const Path: string; MaxBytes: Int64): string;
var Stream: TFileStream;
begin
  Result := '';
  Stream := TFileStream.Create(Path, fmOpenRead or fmShareDenyWrite);
  try
    if Stream.Size > MaxBytes then
      raise Exception.Create('File troppo grande (massimo ' + IntToStr(MaxBytes) + ' byte): ' + Path);
    SetLength(Result, Stream.Size);
    if Length(Result) > 0 then Stream.ReadBuffer(Result[1], Length(Result));
  finally
    Stream.Free;
  end;
end;

function ParseState(const Content: string): TCardState; forward;

procedure WritePreparedUTF8(const Path, Content: string; ValidateJSON: Boolean;
  Validator: TUTF8Validator = nil; ReplaceExisting: Boolean = True);
var Temp: string; Stream: TFileStream;
  {$IFDEF MSWINDOWS}MoveFlags: DWORD;{$ENDIF}
begin
  Temp := Path + '.tmp';
  // Un solo processo scrittore; nessuna presunzione di atomicità su USB.
  if FileExistsUTF8(Temp) or DirectoryExistsUTF8(Temp) then
    raise Exception.Create('Temporaneo residuo da verificare manualmente: ' + Temp);
  Stream := TFileStream.Create(Temp, fmCreate);
  try
    try
      if Length(Content) > 0 then Stream.WriteBuffer(Content[1], Length(Content));
      if not FileFlush(Stream.Handle) then
        raise Exception.Create('Impossibile sincronizzare il file.');
    finally
      Stream.Free;
    end;
    // Rilettura di controllo: il temporaneo non puo' superare quanto appena scritto.
    if ValidateJSON then ParseState(ReadUTF8(Temp, Length(Content)));
    if Assigned(Validator) then Validator(ReadUTF8(Temp, Length(Content)));
    {$IFDEF MSWINDOWS}
    MoveFlags := $00000008; // MOVEFILE_WRITE_THROUGH, disponibile su XP.
    if ReplaceExisting then MoveFlags := MoveFlags or MOVEFILE_REPLACE_EXISTING;
    if not MoveFileExW(PWideChar(UTF8Decode(Temp)), PWideChar(UTF8Decode(Path)),
      MoveFlags) then
      raise Exception.Create('Sostituzione del file fallita: ' + SysErrorMessage(GetLastError));
    {$ELSE}
    // rename() POSIX sostituisce sempre: rispettare esplicitamente la pubblicazione esclusiva.
    if not ReplaceExisting and (FileExistsUTF8(Path) or DirectoryExistsUTF8(Path)) then
      raise Exception.Create('Sostituzione del file fallita: destinazione già presente.');
    if fpRename(PChar(Temp), PChar(Path)) <> 0 then
      raise Exception.Create('Sostituzione del file fallita: ' + SysErrorMessage(fpgeterrno));
    {$ENDIF}
  except
    DeleteFileUTF8(Temp);
    raise;
  end;
end;

procedure WriteValidatedUTF8(const Path, Content: string;
  Validator: TUTF8Validator; ReplaceExisting: Boolean);
begin
  if not Assigned(Validator) then raise Exception.Create('Validatore mancante.');
  Validator(Content);
  WritePreparedUTF8(Path, Content, False, Validator, ReplaceExisting);
end;

procedure WriteAtomicUTF8(const Path, Content: string);
begin
  WritePreparedUTF8(Path, Content, False);
end;

procedure SaveState(const Path: string; const State: TCardState);
var Data: TJSONObject; Content, Previous: string;
begin
  if (State.X <> SnapCoordinate(State.X)) or
     (State.Y <> SnapCoordinate(State.Y)) then
    raise Exception.Create('Posizione fuori dalla griglia M00.');
  Data := TJSONObject.Create;
  try
    Data.Add('schema', 1);
    Data.Add('app', 'Ferrum Machina');
    Data.Add('x', State.X);
    Data.Add('y', State.Y);
    Data.Add('note', State.Note);
    Content := Data.AsJSON + LineEnding;
    ParseState(Content);
    // Prima di toccare il backup, validare il file principale realmente letto.
    if FileExistsUTF8(Path) then begin
      Previous := ReadUTF8(Path);
      ParseState(Previous);
      WritePreparedUTF8(Path + '.bak', Previous, True);
    end else begin
      if FileExistsUTF8(Path + '.bak') then
        raise Exception.Create('Principale assente: verificare e recuperare il backup prima di salvare.');
      // Al primo salvataggio il backup contiene lo stato iniziale valido.
      WritePreparedUTF8(Path + '.bak', Content, True);
    end;
    WritePreparedUTF8(Path, Content, True);
  finally
    Data.Free;
  end;
end;

function ParseState(const Content: string): TCardState;
var Data: TJSONData; Obj: TJSONObject;
  function Required(const Key: string; Kind: TJSONType): TJSONData;
  begin
    Result := Obj.Find(Key);
    if (Result = nil) then raise Exception.Create('Campo mancante: ' + Key);
    if Result.JSONType <> Kind then raise Exception.Create('Tipo non valido: ' + Key);
  end;
begin
  if FindInvalidUTF8Codepoint(PChar(Content), Length(Content)) <> -1 then
    raise Exception.Create('Codifica UTF-8 non valida.');
  Data := GetJSON(Content);
  try
    if Data.JSONType <> jtObject then raise Exception.Create('JSON M00 non valido.');
    Obj := TJSONObject(Data);
    if Required('schema', jtNumber).AsFloat <> 1 then
      raise Exception.Create('Versione schema non supportata.');
    if Required('app', jtString).AsString <> 'Ferrum Machina' then
      raise Exception.Create('Applicazione non riconosciuta.');
    if (Required('x', jtNumber).AsFloat < 0) or
       (Required('x', jtNumber).AsFloat > MaxCoordinate) or
       (Required('y', jtNumber).AsFloat < 0) or
       (Required('y', jtNumber).AsFloat > MaxCoordinate) then
      raise Exception.Create('Posizione fuori dai limiti M00.');
    Result.X := Obj.Find('x').AsInteger;
    Result.Y := Obj.Find('y').AsInteger;
    if (Obj.Find('x').AsFloat <> Result.X) or (Obj.Find('y').AsFloat <> Result.Y) or
       (Result.X <> SnapCoordinate(Result.X)) or (Result.Y <> SnapCoordinate(Result.Y)) then
      raise Exception.Create('Posizione non intera o fuori griglia.');
    Result.Note := Required('note', jtString).AsString;
  finally
    Data.Free;
  end;
end;

function LoadState(const Path: string): TCardState;
begin
  Result := ParseState(ReadUTF8(Path));
end;

procedure RecoverStateFromBackup(const Path: string);
var Content: string;
begin
  // Il chiamante GUI deve ottenere conferma esplicita prima di invocare.
  Content := ReadUTF8(Path + '.bak');
  ParseState(Content);
  WritePreparedUTF8(Path, Content, True);
end;

function StateSummary(const State: TCardState): string;
begin
  Result := UTF8String('Ferrum Machina — prototipo tecnico M00') + LineEnding +
    'Esportazione: ' + FormatDateTime('yyyy-mm-dd hh:nn:ss', Now) + LineEnding +
    'Card diagnostica: x=' + IntToStr(State.X) + ', y=' + IntToStr(State.Y) + LineEnding +
    State.Note + LineEnding;
end;

end.
