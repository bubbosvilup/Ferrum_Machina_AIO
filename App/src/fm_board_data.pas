unit fm_board_data;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes, SysUtils, Types, fpjson;
const
  BoardGrid = 24;
  CardWidth = 360;
  CardHeight = 288;
  CompactCardHeight = 144;
  BoardLimit = 24000;
  DemoCount = 6;
  CategoryIDs: array[0..5] of string = ('diagnostic', 'repair', 'optimization', 'cleanup', 'configuration', 'critical');
  CategoryNames: array[0..5] of string = ('Diagnostica', 'Riparazione', 'Ottimizzazione', 'Pulizia e debloating', 'Configurazione', 'Operazioni critiche');
  // TColor RGB: byte basso rosso, poi verde e blu. Nessun colore di tema.
  CategoryColors: array[0..5] of LongInt = ($00E6D8AD, $00E6B8D5, $00B4D8B8, $0099E6FF, $00D8D8D8, $00303080);
  StatusIDs: array[0..3] of string = ('pending', 'ok', 'anomaly', 'skipped');
  StatusNames: array[0..3] of string = ('Da eseguire', 'Eseguito — OK', 'Eseguito — Anomalia', 'Saltato');

type
  TBoardModel = class
  private
    FData: TJSONObject;
    FPending: TStringList;
    FDirty: Boolean;
    function Cards: TJSONArray;
    function Checkpoint: TJSONObject;
    procedure Touch;
    procedure Pending(const Action, ID: string);
    procedure Event(const Action, ID: string; const Detail: string = '');
  public
    constructor Create(Document: TJSONObject);
    destructor Destroy; override;
    function Count: Integer;
    function Card(Index: Integer): TJSONObject;
    function FindCard(const ID: string): TJSONObject;
    function HasCommand(const CommandID: string): Boolean;
    function FreePosition(X, Y: Integer; const IgnoreID: string = ''; Height: Integer = CardHeight): Boolean;
    function CanPlaceCard(const ID: string; X,Y: Integer): Boolean;
    function SetCompact(const ID: string; Value: Boolean): Boolean;
    procedure FirstFree(out X, Y: Integer);
    procedure ImportDemo(const Indices: array of Integer; AllowDuplicates: Boolean; AsProcedure: Boolean = False);
    procedure ImportCards(Definitions: TJSONArray; AllowDuplicates: Boolean; ProcedureData: TJSONObject = nil);
    function MoveCard(const ID: string; X, Y: Integer): Boolean;
    procedure SetCommand(const ID, Value: string);
    procedure SetExecutionParameters(const ID, Command: string; Values: TJSONObject);
    procedure RecordExecution(const ID, AttemptID, Action, Command, Interpreter: string;
      Elevated: Boolean; const Detail: string);
    procedure SetNotes(const ID, Value: string);
    procedure SetStatus(const ID, Value: string);
    procedure SetJobText(const Field, Value: string);
    procedure RemoveCard(const ID: string);
    procedure UndoRemoval;
    function CanUndo: Boolean;
    procedure FlushHistory;
    function Document: TJSONObject;
    function ExportSnapshot: TJSONObject;
    procedure Saved;
    function HistoryText: string;
    property Dirty: Boolean read FDirty;
  end;

function DemoCard(Index: Integer): TJSONObject;
function CategoryIndex(const ID: string): Integer;
function StatusIndex(const ID: string): Integer;
function SnapBoard(Value: Integer): Integer;
function IsCardCompact(Card: TJSONObject): Boolean;
function EffectiveCardHeight(Card: TJSONObject): Integer;
function BoardPreviewRect(X,Y,Height,ScrollX,ScrollY: Integer): TRect;
procedure ValidateBoard(Document: TJSONObject);
procedure ValidateBoardJSON(const Content: string);

implementation
uses jsonparser;

function Stamp: string;
begin Result := FormatDateTime('yyyy-mm-dd"T"hh:nn:ss', Now); end;

procedure Put(Obj: TJSONObject; const Key: string; Value: TJSONData);
var I: Integer;
begin I := Obj.IndexOfName(Key); if I >= 0 then Obj.Delete(I); Obj.Add(Key, Value); end;

function CategoryIndex(const ID: string): Integer;
var I: Integer;
begin Result := -1; for I := 0 to 5 do if CategoryIDs[I] = ID then Exit(I); end;
function StatusIndex(const ID: string): Integer;
var I: Integer;
begin Result := -1; for I := 0 to 3 do if StatusIDs[I] = ID then Exit(I); end;

function SnapBoard(Value: Integer): Integer;
begin
  if Value < 0 then Value := 0;
  if Value > BoardLimit then Value := BoardLimit;
  Result := ((Value + BoardGrid div 2) div BoardGrid) * BoardGrid;
end;

function Required(Obj: TJSONObject; const Key: string; Kind: TJSONType): TJSONData;
begin
  Result := Obj.Find(Key);
  if (Result = nil) then raise Exception.Create('Banco: campo mancante ' + Key);
  if Result.JSONType <> Kind then raise Exception.Create('Banco: tipo non valido ' + Key);
end;

function Coord(Card: TJSONObject; const Key: string): Integer;
var V: TJSONData;
begin
  V := Required(TJSONObject(Required(Card, 'position', jtObject)), Key, jtNumber);
  if (V.AsFloat < 0) or (V.AsFloat > BoardLimit) or (Frac(V.AsFloat) <> 0) then
    raise Exception.Create('Coordinata non valida.');
  Result := V.AsInteger;
  if Result <> SnapBoard(Result) then raise Exception.Create('Coordinata fuori griglia.');
end;

function IsCardCompact(Card: TJSONObject): Boolean;
var V: TJSONData;
begin
  V:=Card.Find('compact');
  if V=nil then Exit(False);
  if V.JSONType<>jtBoolean then raise Exception.Create('Modalità compatta non valida.');
  Result:=V.AsBoolean;
end;
function EffectiveCardHeight(Card: TJSONObject): Integer;
begin if IsCardCompact(Card) then Result:=CompactCardHeight else Result:=CardHeight; end;
function BoardPreviewRect(X,Y,Height,ScrollX,ScrollY: Integer): TRect;
begin Result:=Rect(X-ScrollX,Y-ScrollY,X-ScrollX+CardWidth,Y-ScrollY+Height); end;

function Overlap(X, Y, Height, OtherX, OtherY, OtherHeight: Integer): Boolean;
begin
  Result := (X < OtherX + CardWidth) and (X + CardWidth > OtherX) and
    (Y < OtherY + OtherHeight) and (Y + Height > OtherY);
end;

procedure ValidateCard(C: TJSONObject);
const Fields: array[0..10] of string = ('instance_id', 'command_id', 'title', 'description',
  'category', 'original_command', 'current_command', 'terminal', 'status', 'notes', 'modified_at');
var I: Integer; S: string; T: TDateTime;
begin
  for I := 0 to High(Fields) do Required(C, Fields[I], jtString);
  if (C.Get('instance_id', '') = '') or (Length(C.Get('instance_id', '')) > 120) or
    (C.Get('command_id', '') = '') or (Trim(C.Get('title', '')) = '') then
    raise Exception.Create('Identificativo o titolo card non valido.');
  if (CategoryIndex(C.Get('category', '')) < 0) or (StatusIndex(C.Get('status', '')) < 0) then
    raise Exception.Create('Categoria o stato card non supportato.');
  Required(C, 'requires_admin', jtBoolean);
  IsCardCompact(C);
  Coord(C, 'x'); Coord(C, 'y');
  S := C.Get('modified_at', '');
  if (Length(S) <> 19) or (S[5] <> '-') or (S[8] <> '-') or
    (S[11] <> 'T') or (S[14] <> ':') or (S[17] <> ':') then raise Exception.Create('Timestamp card non valido.');
  // Le stesse componenti locali ISO usate da M02, senza interpretazione UTC.
  if not TryEncodeDate(StrToInt(Copy(S,1,4)), StrToInt(Copy(S,6,2)), StrToInt(Copy(S,9,2)), T) or
    not TryEncodeTime(StrToInt(Copy(S,12,2)), StrToInt(Copy(S,15,2)), StrToInt(Copy(S,18,2)),0,T) then
    raise Exception.Create('Data/ora card non valida.');
end;

procedure ValidateBoard(Document: TJSONObject);
var A: TJSONArray; C, Other, CP: TJSONObject; V: TJSONData; I, J: Integer;
begin
  A := TJSONArray(Required(Document, 'cards', jtArray));
  Required(Document, 'history', jtArray); Required(Document, 'procedures', jtArray);
  CP := TJSONObject(Required(Document, 'checkpoint', jtObject));
  for I := 0 to A.Count - 1 do begin
    if A[I].JSONType <> jtObject then raise Exception.Create('Card JSON non valida.');
    C := TJSONObject(A[I]); ValidateCard(C);
    for J := 0 to I - 1 do begin
      Other := TJSONObject(A[J]);
      if C.Get('instance_id', '') = Other.Get('instance_id', '') then
        raise Exception.Create('Identificativo istanza duplicato.');
      if Overlap(Coord(C,'x'), Coord(C,'y'), EffectiveCardHeight(C),
        Coord(Other,'x'), Coord(Other,'y'), EffectiveCardHeight(Other)) then
        raise Exception.Create('Card sovrapposte nel JSON: correggere o recuperare il backup.');
    end;
  end;
  V := CP.Find('last_removed');
  if V <> nil then begin
    if V.JSONType <> jtObject then raise Exception.Create('Checkpoint rimozione non valido.');
    ValidateCard(TJSONObject(V));
    for I := 0 to A.Count - 1 do
      if TJSONObject(A[I]).Get('instance_id','') = TJSONObject(V).Get('instance_id','') then
        raise Exception.Create('Card rimossa ancora presente.');
  end;
end;

procedure ValidateBoardJSON(const Content: string);
var D: TJSONData;
begin
  D := GetJSON(Content);
  try
    if D.JSONType <> jtObject then raise Exception.Create('Banco JSON non valido.');
    ValidateBoard(TJSONObject(D));
  finally D.Free; end;
end;

function DemoCard(Index: Integer): TJSONObject;
const Titles: array[0..5] of string = ('Versione Windows — DEMO', 'Riparazione — DEMO',
  'Ottimizzazione — DEMO', 'Pulizia — DEMO', 'Configurazione — DEMO', 'Operazione critica — DEMO');
var G: TGUID; Command: string;
begin
  if (Index < 0) or (Index >= DemoCount) then raise Exception.Create('Demo non riconosciuta.');
  if CreateGUID(G) <> 0 then raise Exception.Create('Impossibile creare un ID card.');
  if Index = 0 then Command := 'ver' else Command := 'echo FM DEMO ' + CategoryIDs[Index];
  Result := TJSONObject.Create;
  Result.Add('instance_id', 'card-' + GUIDToString(G));
  Result.Add('command_id', 'demo-' + CategoryIDs[Index]);
  Result.Add('title', Titles[Index]);
  Result.Add('description', 'Dato dimostrativo: prova di aspetto e interazione. Nessuna manutenzione reale; esecuzione non supportata in M03.');
  Result.Add('category', CategoryIDs[Index]);
  Result.Add('original_command', Command); Result.Add('current_command', Command);
  Result.Add('terminal', 'cmd'); Result.Add('requires_admin', False);
  Result.Add('status', 'pending'); Result.Add('notes', ''); Result.Add('modified_at', Stamp);
  Result.Add('position', TJSONObject.Create(['x', BoardGrid, 'y', BoardGrid]));
end;

constructor TBoardModel.Create(Document: TJSONObject);
begin
  inherited Create;
  ValidateBoard(Document);
  FData := TJSONObject(Document.Clone); FPending := TStringList.Create;
end;
destructor TBoardModel.Destroy;
begin FPending.Free; FData.Free; inherited Destroy; end;
function TBoardModel.Cards: TJSONArray; begin Result := TJSONArray(FData.Find('cards')); end;
function TBoardModel.Checkpoint: TJSONObject; begin Result := TJSONObject(FData.Find('checkpoint')); end;
function TBoardModel.Count: Integer; begin Result := Cards.Count; end;
function TBoardModel.Card(Index: Integer): TJSONObject; begin Result := TJSONObject(Cards[Index]); end;
function TBoardModel.FindCard(const ID: string): TJSONObject;
var I: Integer;
begin
  for I := 0 to Count - 1 do if Card(I).Get('instance_id','') = ID then Exit(Card(I));
  raise Exception.Create('Card non trovata: ' + ID);
end;
procedure TBoardModel.Touch;
begin FDirty := True; FData.Strings['modified_at'] := Stamp; end;
procedure TBoardModel.Event(const Action, ID: string; const Detail: string);
var E: TJSONObject; I: Integer;
begin
  E := TJSONObject.Create(['at', Stamp, 'action', Action, 'instance_id', ID, 'detail', Detail]);
  for I:=0 to Count-1 do if Card(I).Get('instance_id','')=ID then begin E.Add('title',Card(I).Get('title','')); Break; end;
  TJSONArray(FData.Find('history')).Add(E); Touch;
end;
procedure TBoardModel.Pending(const Action, ID: string);
var Key: string;
begin
  Key := Action + '|' + ID;
  if FPending.IndexOf(Key) < 0 then FPending.Add(Key);
  Touch;
end;
procedure TBoardModel.FlushHistory;
var I, P: Integer; S: string;
begin
  for I := 0 to FPending.Count - 1 do begin
    S := FPending[I]; P := Pos('|', S);
    Event(Copy(S,1,P-1), Copy(S,P+1,Length(S)));
  end;
  FPending.Clear;
end;
function TBoardModel.HasCommand(const CommandID: string): Boolean;
var I: Integer;
begin Result := False; for I := 0 to Count - 1 do if Card(I).Get('command_id','') = CommandID then Exit(True); end;
function TBoardModel.FreePosition(X, Y: Integer; const IgnoreID: string; Height: Integer): Boolean;
var I: Integer;
begin
  Result := False;
  if (X < 0) or (Y < 0) or (X > BoardLimit) or (Y > BoardLimit) then Exit;
  for I := 0 to Count - 1 do
    if (Card(I).Get('instance_id','') <> IgnoreID) and
      Overlap(X,Y,Height,Coord(Card(I),'x'),Coord(Card(I),'y'),EffectiveCardHeight(Card(I))) then Exit;
  Result := True;
end;
function TBoardModel.CanPlaceCard(const ID: string; X,Y: Integer): Boolean;
begin
  Result:=(X=SnapBoard(X)) and (Y=SnapBoard(Y)) and
    FreePosition(X,Y,ID,EffectiveCardHeight(FindCard(ID)));
end;
function TBoardModel.SetCompact(const ID: string; Value: Boolean): Boolean;
var C: TJSONObject; Height: Integer;
begin
  C:=FindCard(ID);
  if IsCardCompact(C)=Value then Exit(True);
  if Value then Height:=CompactCardHeight else Height:=CardHeight;
  Result:=FreePosition(Coord(C,'x'),Coord(C,'y'),ID,Height);
  if not Result then Exit;
  FlushHistory;
  Put(C,'compact',TJSONBoolean.Create(Value)); C.Strings['modified_at']:=Stamp;
  if Value then Event('card_compacted',ID) else Event('card_expanded',ID);
end;
procedure TBoardModel.FirstFree(out X, Y: Integer);
var Row, Col: Integer;
begin
  for Row := 0 to BoardLimit div (CardHeight + BoardGrid) do
    for Col := 0 to 2 do begin
      X := BoardGrid + Col * (CardWidth + BoardGrid);
      Y := BoardGrid + Row * (CardHeight + BoardGrid);
      if FreePosition(X,Y) then Exit;
    end;
  raise Exception.Create('Spazio disponibile nel banco esaurito.');
end;
procedure TBoardModel.ImportDemo(const Indices: array of Integer; AllowDuplicates: Boolean; AsProcedure: Boolean);
var I: Integer; Definitions: TJSONArray; P: TJSONObject;
begin
  Definitions:=TJSONArray.Create; P:=nil;
  try
    for I:=0 to High(Indices) do Definitions.Add(DemoCard(Indices[I]));
    if AsProcedure then P:=TJSONObject.Create(['id','demo-six-categories','title','Procedura DEMO — sei categorie']);
    ImportCards(Definitions,AllowDuplicates,P);
  finally Definitions.Free; P.Free; end;
end;
procedure TBoardModel.ImportCards(Definitions: TJSONArray; AllowDuplicates: Boolean; ProcedureData: TJSONObject);
var I,J,X,Y: Integer; C,Backup,P: TJSONObject; IDs,Prepared: TJSONArray;
  G: TGUID; ID: string; WasDirty: Boolean;
begin
  if Definitions.Count=0 then Exit;
  Prepared:=TJSONArray.Create;
  try
    for I:=0 to Definitions.Count-1 do begin
      if Definitions[I].JSONType<>jtObject then raise Exception.Create('Definizione card non valida.');
      C:=TJSONObject(Definitions[I].Clone); Prepared.Add(C);
      ID:=Required(C,'command_id',jtString).AsString;
      if not AllowDuplicates then begin
        if HasCommand(ID) then raise Exception.Create('Conferma richiesta per il duplicato.');
        for J:=0 to I-1 do if TJSONObject(Prepared[J]).Get('command_id','')=ID then
          raise Exception.Create('Conferma richiesta per il duplicato nel gruppo.');
      end;
      if CreateGUID(G)<>0 then raise Exception.Create('Impossibile creare un ID card.');
      Put(C,'instance_id',TJSONString.Create('card-'+GUIDToString(G)));
      Put(C,'status',TJSONString.Create('pending')); Put(C,'notes',TJSONString.Create(''));
      // Nuove istanze espanse; il campo resta assente finché il tecnico cambia modalità.
      if C.Find('compact')<>nil then C.Delete('compact');
      Put(C,'modified_at',TJSONString.Create(Stamp));
      Put(C,'position',TJSONObject.Create(['x',BoardGrid,'y',BoardGrid]));
      ValidateCard(C);
    end;
    FlushHistory; Backup:=TJSONObject(FData.Clone); WasDirty:=FDirty;
    IDs:=TJSONArray.Create;
    try
      try
        for I:=0 to Prepared.Count-1 do begin
          FirstFree(X,Y); C:=TJSONObject(Prepared[I].Clone);
          TJSONObject(C.Find('position')).Integers['x']:=X;
          TJSONObject(C.Find('position')).Integers['y']:=Y;
          Cards.Add(C); IDs.Add(C.Get('instance_id',''));
          Event('card_imported',C.Get('instance_id',''),C.Get('command_id',''));
        end;
        if ProcedureData<>nil then begin
          P:=TJSONObject(ProcedureData.Clone);
          Put(P,'imported_at',TJSONString.Create(Stamp)); Put(P,'instance_ids',IDs.Clone);
          TJSONArray(FData.Find('procedures')).Add(P);
        end;
      except FData.Free; FData:=Backup; Backup:=nil; FDirty:=WasDirty; raise; end;
    finally IDs.Free; Backup.Free; end;
  finally Prepared.Free; end;
end;
function TBoardModel.MoveCard(const ID: string; X, Y: Integer): Boolean;
var C, P: TJSONObject;
begin
  C := FindCard(ID); X := SnapBoard(X); Y := SnapBoard(Y);
  Result := CanPlaceCard(ID,X,Y);
  if not Result then Exit;
  P := TJSONObject(C.Find('position'));
  if (P.Get('x',0) = X) and (P.Get('y',0) = Y) then Exit;
  FlushHistory; P.Integers['x'] := X; P.Integers['y'] := Y;
  C.Strings['modified_at'] := Stamp; Event('card_moved',ID,IntToStr(X)+','+IntToStr(Y));
end;
procedure TBoardModel.SetCommand(const ID, Value: string);
var C: TJSONObject;
begin C := FindCard(ID); if C.Get('current_command','') = Value then Exit;
  C.Strings['current_command'] := Value; C.Strings['modified_at'] := Stamp; Pending('command_changed',ID); end;
procedure TBoardModel.SetExecutionParameters(const ID, Command: string; Values: TJSONObject);
var C: TJSONObject;
begin
  SetCommand(ID,Command); C:=FindCard(ID);
  Put(C,'parameter_values',Values.Clone); C.Strings['modified_at']:=Stamp;
  Pending('parameters_resolved',ID);
end;
procedure TBoardModel.RecordExecution(const ID, AttemptID, Action, Command, Interpreter: string;
  Elevated: Boolean; const Detail: string);
var C,E: TJSONObject;
begin
  C:=FindCard(ID); FlushHistory;
  E:=TJSONObject.Create(['at',Stamp,'action',Action,'instance_id',ID,'request_id',AttemptID,
    'title',C.Get('title',''),'command',Command,'interpreter',Interpreter,
    'elevation_requested',Elevated,'detail',Detail]);
  TJSONArray(FData.Find('history')).Add(E); Touch;
end;
procedure TBoardModel.SetNotes(const ID, Value: string);
var C: TJSONObject;
begin C := FindCard(ID); if C.Get('notes','') = Value then Exit;
  C.Strings['notes'] := Value; C.Strings['modified_at'] := Stamp; Pending('card_notes_changed',ID); end;
procedure TBoardModel.SetStatus(const ID, Value: string);
var C: TJSONObject;
begin
  if StatusIndex(Value) < 0 then raise Exception.Create('Stato non valido.');
  C := FindCard(ID); if C.Get('status','') = Value then Exit;
  FlushHistory; C.Strings['status'] := Value; C.Strings['modified_at'] := Stamp; Event('status_changed',ID,Value);
end;
procedure TBoardModel.SetJobText(const Field, Value: string);
begin
  if (Field <> 'description') and (Field <> 'notes') then raise Exception.Create('Campo non modificabile.');
  if FData.Get(Field,'') = Value then Exit;
  FData.Strings[Field] := Value; Pending(Field + '_changed','');
end;
procedure TBoardModel.RemoveCard(const ID: string);
var I: Integer; C: TJSONObject;
begin
  C := FindCard(ID); FlushHistory;
  Put(Checkpoint,'last_removed',C.Clone);
  Event('card_removed', ID, C.Get('title',''));
  for I := 0 to Count - 1 do if Card(I) = C then begin Cards.Delete(I); Break; end;
end;
function TBoardModel.CanUndo: Boolean; begin Result := Checkpoint.Find('last_removed') <> nil; end;
procedure TBoardModel.UndoRemoval;
var C: TJSONObject;
begin
  if not CanUndo then Exit;
  C := TJSONObject(Checkpoint.Find('last_removed'));
  if not FreePosition(Coord(C,'x'),Coord(C,'y'),'',EffectiveCardHeight(C)) then
    raise Exception.Create('Posizione originale occupata. Spostare la card che la occupa e riprovare: annullamento conservato.');
  FlushHistory; C := TJSONObject(C.Clone); C.Strings['modified_at'] := Stamp;
  Cards.Add(C); Checkpoint.Delete(Checkpoint.IndexOfName('last_removed'));
  Event('card_restored',C.Get('instance_id',''),C.Get('title',''));
end;
function TBoardModel.Document: TJSONObject;
begin FlushHistory; ValidateBoard(FData); Result := TJSONObject(FData.Clone); end;
function TBoardModel.ExportSnapshot: TJSONObject;
var A: TJSONArray; I,P: Integer; S: string;
begin
  ValidateBoard(FData); Result:=TJSONObject(FData.Clone);
  try
    A:=TJSONArray.Create; Put(Result,'export_pending_changes',A);
    for I:=0 to FPending.Count-1 do begin
      S:=FPending[I]; P:=Pos('|',S);
      A.Add(TJSONObject.Create(['action',Copy(S,1,P-1),'instance_id',Copy(S,P+1,Length(S))]));
    end;
  except Result.Free; raise; end;
end;
procedure TBoardModel.Saved; begin FDirty := False; end;
function TBoardModel.HistoryText: string;
var A: TJSONArray; I: Integer; E: TJSONObject; Action, Text: string;
begin
  Result := ''; A := TJSONArray(FData.Find('history'));
  for I := 0 to A.Count - 1 do begin
    if A[I].JSONType = jtObject then begin
      E := TJSONObject(A[I]); Action:=E.Get('action',''); Text:=Action;
      case Action of
        'card_imported': Text:='Card importata'; 'card_removed': Text:='Card rimossa';
        'card_restored': Text:='Card ripristinata'; 'card_moved': Text:='Card spostata';
        'status_changed': Text:='Esito modificato'; 'command_changed': Text:='Comando modificato';
        'card_notes_changed': Text:='Note card modificate'; 'notes_changed': Text:='Note generali modificate';
        'description_changed': Text:='Descrizione modificata';
        'card_compacted': Text:='Card compattata'; 'card_expanded': Text:='Card espansa';
        'parameters_resolved': Text:='Parametri inseriti';
        'execution_requested': Text:='Richiesta avvio';
        'execution_started': Text:='Avvio accettato (esito non verificato)';
        'execution_failed': Text:='Errore avvio';
        'execution_blocked': Text:='Avvio bloccato dai controlli';
      end;
      Result := Result + E.Get('at','') + '  ' + Text + '  ' + E.Get('title','') + LineEnding;
      if Pos('execution_',Action)=1 then Result:=Result+E.Get('command','')+LineEnding+E.Get('detail','')+LineEnding;
    end else Result := Result + A[I].AsJSON + LineEnding;
  end;
end;
end.
