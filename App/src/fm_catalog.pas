unit fm_catalog;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes, SysUtils, fpjson;
type
  TCatalog = class
  private
    FCommands, FProcedures: TJSONArray;
    FIssues: TStringList;
    procedure LoadFile(const Path, Family: string; IsProcedure: Boolean);
  public
    constructor Create;
    destructor Destroy; override;
    procedure Load(const Directory: string);
    function CommandCount: Integer;
    function ProcedureCount: Integer;
    function Command(Index: Integer): TJSONObject;
    function StandardProcedure(Index: Integer): TJSONObject;
    function FindCommand(const ID: string): TJSONObject;
    function Matches(C: TJSONObject; const Family, Query: string): Boolean;
    function CardSnapshot(C: TJSONObject): TJSONObject;
    function ProcedureCards(P: TJSONObject; const Family, Version: string; Skipped: TStrings): TJSONArray;
    property Issues: TStringList read FIssues;
  end;
function CatalogDirectory: string;
function CatalogCompatible(Item: TJSONObject; const Family, Version: string; out Reason: string): Boolean;
procedure ValidateCommandDefinition(Item: TJSONObject);
procedure ValidateProcedureDefinition(Item: TJSONObject);
function CatalogRisk(Item: TJSONObject): Boolean;
implementation
uses jsonparser, jsonscanner, LazUTF8, LazFileUtils, fm_storage, fm_board_data, fm_parameters;

function CatalogDirectory: string;
begin Result:=IncludeTrailingPathDelimiter(DistributionDirectory+'Catalogo'); end;
function Required(O: TJSONObject; const Key: string; Kind: TJSONType): TJSONData;
begin
  Result:=O.Find(Key);
  if Result=nil then raise Exception.Create('Campo mancante: '+Key);
  if Result.JSONType<>Kind then raise Exception.Create('Tipo non valido: '+Key);
end;
function Text(O: TJSONObject; const Key: string): string;
begin
  Result:=Required(O,Key,jtString).AsString;
  if Trim(Result)='' then raise Exception.Create('Campo vuoto: '+Key);
end;
procedure Identifier(const ID: string);
var I: Integer;
begin
  if (Length(ID)=0) or (Length(ID)>120) then raise Exception.Create('ID non valido: '+ID);
  for I:=1 to Length(ID) do if not (ID[I] in ['a'..'z','0'..'9','-','_','.']) then
    raise Exception.Create('ID non valido: '+ID);
end;
procedure StringArray(O: TJSONObject; const Key: string; NonEmpty: Boolean);
var A: TJSONArray; I: Integer;
begin
  A:=TJSONArray(Required(O,Key,jtArray));
  if NonEmpty and (A.Count=0) then raise Exception.Create('Elenco vuoto: '+Key);
  for I:=0 to A.Count-1 do
    if (A[I].JSONType<>jtString) or (Trim(A[I].AsString)='') then
      raise Exception.Create('Elemento non valido: '+Key);
end;
procedure ValidateItem(O: TJSONObject; const Family: string; IsProcedure: Boolean);
var A: TJSONArray; P: TJSONObject; Names: TStringList; S, Name: string; I: Integer;
begin
  Identifier(Text(O,'id')); Text(O,'description');
  S:=Text(O,'os_family');
  if (S<>'Windows') and (S<>'Mac') then raise Exception.Create('Famiglia OS non valida');
  if (Family<>'') and (S<>Family) then raise Exception.Create('Famiglia OS diversa dal file');
  StringArray(O,'os_versions',True);
  if IsProcedure then begin
    Text(O,'name'); StringArray(O,'command_ids',True);
    A:=TJSONArray(O.Find('command_ids'));
    for I:=0 to A.Count-1 do Identifier(A[I].AsString);
    Exit;
  end;
  Text(O,'title'); Text(O,'command');
  if CategoryIndex(Text(O,'category'))<0 then raise Exception.Create('Categoria non valida');
  S:=Text(O,'terminal');
  if ((Family='Windows') and (S<>'cmd') and (S<>'powershell')) or
    ((Family='Mac') and (S<>'terminal')) then raise Exception.Create('Terminale non valido per la famiglia OS');
  Required(O,'requires_admin',jtBoolean); Required(O,'requires_internet',jtBoolean);
  CatalogRisk(O);
  StringArray(O,'prerequisites',False); StringArray(O,'keywords',False); StringArray(O,'symptoms',False);
  if O.Find('sources')<>nil then StringArray(O,'sources',True);
  A:=TJSONArray(Required(O,'parameters',jtArray)); Names:=TStringList.Create;
  try
    for I:=0 to A.Count-1 do begin
      if A[I].JSONType<>jtObject then raise Exception.Create('Parametro non valido');
      P:=TJSONObject(A[I]); Name:=Text(P,'name'); Identifier(Name);
      if Names.IndexOf(Name)>=0 then raise Exception.Create('Parametro duplicato: '+Name);
      Names.Add(Name); Text(P,'description'); Required(P,'required',jtBoolean); Required(P,'default',jtString);
    end;
    ValidateFMTemplate(O.Get('command',''),Names);
  finally Names.Free; end;
end;

procedure ValidateCommandDefinition(Item: TJSONObject);
begin ValidateItem(Item,Item.Get('os_family',''),False); end;
procedure ValidateProcedureDefinition(Item: TJSONObject);
begin ValidateItem(Item,'',True); end;
function CatalogRisk(Item: TJSONObject): Boolean;
var V: TJSONData; S: string;
begin
  V:=Item.Find('risk');
  if V=nil then raise Exception.Create('Rischio mancante');
  if V.JSONType=jtBoolean then Exit(V.AsBoolean);
  if V.JSONType=jtString then begin
    S:=V.AsString;
    if S='low' then Exit(False);
    if (S='medium') or (S='high') or (S='critical') then Exit(True);
  end;
  raise Exception.Create('Rischio non valido');
end;
function CatalogCompatible(Item: TJSONObject; const Family, Version: string; out Reason: string): Boolean;
var A: TJSONArray; I: Integer;
begin
  Result:=False;
  if Item.Get('os_family','')<>Family then begin Reason:='Famiglia OS diversa: '+Item.Get('os_family',''); Exit; end;
  A:=TJSONArray(Item.Find('os_versions'));
  for I:=0 to A.Count-1 do
    if UTF8LowerCase(Trim(A[I].AsString))=UTF8LowerCase(Trim(Version)) then begin Reason:=''; Exit(True); end;
  Reason:=UTF8String('Compatibilità non documentata per ')+Family+' '+Version+'. Versioni ammesse: ';
  for I:=0 to A.Count-1 do begin if I>0 then Reason:=Reason+', '; Reason:=Reason+A[I].AsString; end;
end;
constructor TCatalog.Create;
begin inherited Create; FCommands:=TJSONArray.Create; FProcedures:=TJSONArray.Create; FIssues:=TStringList.Create; end;
destructor TCatalog.Destroy;
begin FCommands.Free; FProcedures.Free; FIssues.Free; inherited Destroy; end;
function TCatalog.CommandCount: Integer; begin Result:=FCommands.Count; end;
function TCatalog.ProcedureCount: Integer; begin Result:=FProcedures.Count; end;
function TCatalog.Command(Index: Integer): TJSONObject; begin Result:=TJSONObject(FCommands[Index]); end;
function TCatalog.StandardProcedure(Index: Integer): TJSONObject; begin Result:=TJSONObject(FProcedures[Index]); end;
function TCatalog.FindCommand(const ID: string): TJSONObject;
var I: Integer;
begin Result:=nil; for I:=0 to CommandCount-1 do if Command(I).Get('id','')=ID then Exit(Command(I)); end;
procedure TCatalog.LoadFile(const Path, Family: string; IsProcedure: Boolean);
var Data: TJSONData; Root, Item: TJSONObject; A, Target: TJSONArray; IDs: TStringList;
  Content, Key, ID: string; I: Integer; Parser: TJSONParser;
begin
  Data:=nil; IDs:=TStringList.Create;
  try
    try
      if not FileExistsUTF8(Path) then raise Exception.Create('File mancante');
      Content:=ReadUTF8(Path);
      if FindInvalidUTF8Codepoint(PChar(Content),Length(Content))>=0 then raise Exception.Create('UTF-8 non valido');
      if Copy(Content,1,3)=#$EF#$BB#$BF then Delete(Content,1,3);
      Parser:=TJSONParser.Create(Content,[joUTF8,joStrict]);
      try Data:=Parser.Parse; finally Parser.Free; end;
      if Data.JSONType<>jtObject then raise Exception.Create('Radice JSON non valida');
      Root:=TJSONObject(Data);
      if Required(Root,'schema',jtNumber).AsFloat<>1 then raise Exception.Create('Schema catalogo non supportato');
      if IsProcedure then begin Key:='procedures'; Target:=FProcedures; end
      else begin Key:='commands'; Target:=FCommands; end;
      A:=TJSONArray(Required(Root,Key,jtArray));
      for I:=0 to CommandCount-1 do IDs.Add(Command(I).Get('id',''));
      for I:=0 to ProcedureCount-1 do IDs.Add(StandardProcedure(I).Get('id',''));
      // Validare tutto il file prima di renderne disponibili gli elementi.
      for I:=0 to A.Count-1 do begin
        if A[I].JSONType<>jtObject then raise Exception.Create('Elemento catalogo non valido');
        Item:=TJSONObject(A[I]); ValidateItem(Item,Family,IsProcedure); ID:=Item.Get('id','');
        if IDs.IndexOf(ID)>=0 then raise Exception.Create('Identificativo duplicato: '+ID);
        IDs.Add(ID);
      end;
      for I:=0 to A.Count-1 do Target.Add(A[I].Clone);
    except on E: Exception do FIssues.Add(ExtractFileName(Path)+': '+E.Message); end;
  finally Data.Free; IDs.Free; end;
end;
procedure TCatalog.Load(const Directory: string);
var I,J: Integer; P,C: TJSONObject; A: TJSONArray;
begin
  FCommands.Clear; FProcedures.Clear; FIssues.Clear;
  if FileExistsUTF8(IncludeTrailingPathDelimiter(Directory)+'.fm-catalog-transaction.json') then begin
    FIssues.Add('Catalogo: transazione incompleta. Aprire CATALOGO per il recupero prima di importare comandi.'); Exit;
  end;
  LoadFile(IncludeTrailingPathDelimiter(Directory)+'windows.json','Windows',False);
  LoadFile(IncludeTrailingPathDelimiter(Directory)+'macos.json','Mac',False);
  LoadFile(IncludeTrailingPathDelimiter(Directory)+'procedure.json','',True);
  if FileExistsUTF8(IncludeTrailingPathDelimiter(Directory)+'.fm-catalog-transaction.json') then begin
    FCommands.Clear; FProcedures.Clear; FIssues.Clear;
    FIssues.Add('Catalogo: transazione in corso o incompleta. Riaprire dopo il recupero.'); Exit;
  end;
  for I:=0 to ProcedureCount-1 do begin
    P:=StandardProcedure(I); A:=TJSONArray(P.Find('command_ids'));
    for J:=0 to A.Count-1 do begin
      C:=FindCommand(A[J].AsString);
      if C=nil then FIssues.Add('Procedura '+P.Get('id','')+': comando mancante '+A[J].AsString)
      else if C.Get('os_family','')<>P.Get('os_family','') then
        FIssues.Add('Procedura '+P.Get('id','')+': famiglia incompatibile per '+A[J].AsString);
    end;
  end;
end;
function TCatalog.Matches(C: TJSONObject; const Family, Query: string): Boolean;
var S: string; A: TJSONArray; I,J: Integer;
begin
  if C.Get('os_family','')<>Family then Exit(False);
  if Trim(Query)='' then Exit(True);
  S:=C.Get('title','')+' '+C.Get('command','')+' '+C.Get('description','');
  for J:=0 to 1 do begin
    if J=0 then A:=TJSONArray(C.Find('keywords')) else A:=TJSONArray(C.Find('symptoms'));
    for I:=0 to A.Count-1 do S:=S+' '+A[I].AsString;
  end;
  Result:=Pos(UTF8LowerCase(Trim(Query)),UTF8LowerCase(S))>0;
end;
function TCatalog.CardSnapshot(C: TJSONObject): TJSONObject;
const Keys: array[0..2] of string=('command_id','original_command','current_command');
var I: Integer;
begin
  Result:=TJSONObject(C.Clone);
  for I:=0 to High(Keys) do if Result.IndexOfName(Keys[I])>=0 then Result.Delete(Keys[I]);
  Result.Add('command_id',C.Get('id',''));
  Result.Add('original_command',C.Get('command',''));
  Result.Add('current_command',C.Get('command',''));
end;
function TCatalog.ProcedureCards(P: TJSONObject; const Family, Version: string; Skipped: TStrings): TJSONArray;
var A: TJSONArray; C: TJSONObject; I: Integer; Reason, ID: string;
begin
  Result:=TJSONArray.Create;
  try
    if not CatalogCompatible(P,Family,Version,Reason) then begin Skipped.Add(P.Get('name','')+': '+Reason); Exit; end;
    A:=TJSONArray(P.Find('command_ids'));
    for I:=0 to A.Count-1 do begin
      ID:=A[I].AsString; C:=FindCommand(ID);
      if C=nil then Skipped.Add(ID+': comando mancante')
      else if not CatalogCompatible(C,Family,Version,Reason) then Skipped.Add(C.Get('title','')+': '+Reason)
      else Result.Add(CardSnapshot(C));
    end;
  except Result.Free; raise; end;
end;
end.
