unit fm_catalog_management;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes, SysUtils, fpjson;
type
  TCatalogStore = class
  private
    FDirectory: string;
    FData: TJSONObject;
    FSnapshot: array[0..2] of string;
    procedure RestoreImages(Images: TJSONObject);
  protected
    procedure Publish(const Path, Content: string); virtual;
  public
    constructor Create(const Directory: string);
    destructor Destroy; override;
    procedure Load;
    procedure Recover;
    procedure RestoreBackup;
    procedure Save(Candidate: TJSONObject);
    function CopyData: TJSONObject;
    function Dependents(const ID: string): string;
    procedure PutItem(Item: TJSONObject; IsProcedure: Boolean; AllowDuplicates: Boolean = False);
    procedure DeleteItem(const ID: string; IsProcedure: Boolean);
    function Preview(Package: TJSONObject): string;
    function Merge(Package: TJSONObject; const Policy: string; Choices: TStrings = nil): TJSONObject;
    function ExportPackage(CommandIDs, ProcedureIDs: TStrings; All: Boolean;
      const Name, Version: string): TJSONObject;
    property Data: TJSONObject read FData;
  end;
function NewCatalogID(const Prefix: string): string;
function ParsePackage(const Content: string): TJSONObject;
procedure ValidatePackage(Package: TJSONObject);
procedure ValidateCatalogSet(Data: TJSONObject);
function FindCatalogItem(Data: TJSONObject; const ID: string; IsProcedure: Boolean): TJSONObject;
function CatalogEquivalent(A,B: TJSONData): Boolean;
function ReadCatalogPackage(const Path: string): TJSONObject;
procedure WriteCatalogPackage(const Path: string; Package: TJSONObject);
implementation
uses jsonparser, jsonscanner, LazUTF8, LazFileUtils, fm_catalog, fm_storage
  {$IFDEF MSWINDOWS}, Windows{$ENDIF};
const Names: array[0..2] of string=('windows.json','macos.json','procedure.json');
  JournalName='.fm-catalog-transaction.json';
procedure RejectCatalogLink(const Path: string);
{$IFDEF MSWINDOWS}var Attr: DWORD;{$ENDIF}
begin
  {$IFDEF MSWINDOWS}
  Attr:=GetFileAttributesW(PWideChar(UTF8Decode(ExcludeTrailingPathDelimiter(Path))));
  if (Attr<>INVALID_FILE_ATTRIBUTES) and ((Attr and FILE_ATTRIBUTE_REPARSE_POINT)<>0) then raise Exception.Create('Collegamento non ammesso per il catalogo: '+Path);
  {$ENDIF}
end;
function Items(Data: TJSONObject; IsProcedure: Boolean): TJSONArray;
begin if IsProcedure then Result:=TJSONArray(Data.Find('procedures')) else Result:=TJSONArray(Data.Find('commands')); end;
function NewCatalogID(const Prefix: string): string;
var G: TGUID;
begin if CreateGUID(G)<>0 then raise Exception.Create('ID non disponibile'); Result:=Prefix+'-'+LowerCase(Copy(GUIDToString(G),2,36)); end;
function ParseObject(const Content: string): TJSONObject;
var P: TJSONParser; V: TJSONData; S: string;
begin
  S:=Content;
  if FindInvalidUTF8Codepoint(PChar(S),Length(S))<>-1 then raise Exception.Create('UTF-8 non valido');
  if Copy(S,1,3)=#$EF#$BB#$BF then Delete(S,1,3);
  P:=TJSONParser.Create(S,[joUTF8,joStrict]); try V:=P.Parse; finally P.Free; end;
  if (V=nil) or (V.JSONType<>jtObject) then begin V.Free; raise Exception.Create('Oggetto JSON richiesto'); end;
  Result:=TJSONObject(V);
end;
function ReadLimited(const Path: string; Limit: Integer): string;
var S: TFileStream;
begin
  S:=TFileStream.Create(Path,fmOpenRead or fmShareDenyWrite);
  try
    if S.Size>Limit then raise Exception.Create('File troppo grande');
    SetLength(Result,S.Size); if Length(Result)>0 then S.ReadBuffer(Result[1],Length(Result));
  finally S.Free; end;
end;
function FindCatalogItem(Data: TJSONObject; const ID: string; IsProcedure: Boolean): TJSONObject;
var A: TJSONArray; I: Integer;
begin
  Result:=nil; A:=Items(Data,IsProcedure);
  for I:=0 to A.Count-1 do if TJSONObject(A[I]).Get('id','')=ID then Exit(TJSONObject(A[I]));
end;
procedure Required(Data: TJSONObject; const Key: string; Kind: TJSONType);
begin if (Data.Find(Key)=nil) or (Data.Find(Key).JSONType<>Kind) then raise Exception.Create('Campo non valido: '+Key); end;
procedure ValidatePackage(Package: TJSONObject);
const CommandKeys='|id|title|description|category|command|terminal|os_family|os_versions|prerequisites|requires_admin|requires_internet|risk|keywords|symptoms|parameters|sources|';
  ProcedureKeys='|id|name|description|os_family|os_versions|command_ids|';
var A: TJSONArray; O: TJSONObject; IDs: TStringList; I,J,K: Integer; Keys: string;
begin
  Required(Package,'format',jtString); Required(Package,'schema',jtNumber);
  Required(Package,'name',jtString); Required(Package,'version',jtString);
  if (Package.Get('format','')<>'ferrum-machina-package') or (Package.Find('schema').AsFloat<>1) or
    (Trim(Package.Get('name',''))='') or (Trim(Package.Get('version',''))='') then raise Exception.Create('Formato/schema/nome/versione FMP non validi');
  Required(Package,'commands',jtArray); Required(Package,'procedures',jtArray);
  for I:=0 to Package.Count-1 do
    if Pos('|'+Package.Names[I]+'|','|format|schema|name|version|commands|procedures|')=0 then raise Exception.Create('Campo FMP sconosciuto: '+Package.Names[I]);
  IDs:=TStringList.Create;
  try
    for K:=0 to 1 do begin
      A:=Items(Package,K=1);
      for I:=0 to A.Count-1 do begin
        if A[I].JSONType<>jtObject then raise Exception.Create('Elemento FMP non valido'); O:=TJSONObject(A[I]);
        if K=0 then begin ValidateCommandDefinition(O); Keys:=CommandKeys; end
        else begin ValidateProcedureDefinition(O); Keys:=ProcedureKeys; end;
        if IDs.IndexOf(O.Get('id',''))>=0 then raise Exception.Create('ID duplicato: '+O.Get('id','')); IDs.Add(O.Get('id',''));
        for J:=0 to O.Count-1 do if Pos('|'+O.Names[J]+'|',Keys)=0 then raise Exception.Create('Campo non catalogo: '+O.Names[J]);
      end;
    end;
  finally IDs.Free; end;
end;
procedure ValidateCatalogSet(Data: TJSONObject);
var P,C: TJSONObject; A,V: TJSONArray; I,J,K: Integer; Compatible: Boolean; Reason: string;
begin
  ValidatePackage(Data); A:=Items(Data,True);
  for I:=0 to A.Count-1 do begin
    P:=TJSONObject(A[I]); V:=TJSONArray(P.Find('command_ids'));
    for J:=0 to V.Count-1 do begin
      C:=FindCatalogItem(Data,V[J].AsString,False);
      if C=nil then raise Exception.Create('Procedura '+P.Get('name','')+': riferimento mancante '+V[J].AsString);
      Compatible:=False;
      for K:=0 to TJSONArray(P.Find('os_versions')).Count-1 do
        if CatalogCompatible(C,P.Get('os_family',''),TJSONArray(P.Find('os_versions'))[K].AsString,Reason) then Compatible:=True;
      if not Compatible then raise Exception.Create('Procedura '+P.Get('name','')+': nessuna versione compatibile per '+C.Get('title',''));
    end;
  end;
end;
function Canonical(V: TJSONData): string;
var O: TJSONObject; A: TJSONArray; NamesList: TStringList; I: Integer; Key: TJSONString;
begin
  if V.JSONType=jtObject then begin
    O:=TJSONObject(V); NamesList:=TStringList.Create;
    try
      for I:=0 to O.Count-1 do NamesList.Add(O.Names[I]); NamesList.Sort; Result:='{';
      for I:=0 to NamesList.Count-1 do begin
        Key:=TJSONString.Create(NamesList[I]); try Result:=Result+Key.AsJSON+':'; finally Key.Free; end;
        if NamesList[I]='risk' then begin if CatalogRisk(O) then Result:=Result+'true' else Result:=Result+'false'; end
        else Result:=Result+Canonical(O.Find(NamesList[I])); Result:=Result+';';
      end; Result:=Result+'}';
    finally NamesList.Free; end;
  end else if V.JSONType=jtArray then begin
    A:=TJSONArray(V); Result:='['; for I:=0 to A.Count-1 do Result:=Result+Canonical(A[I])+';'; Result:=Result+']';
  end else Result:=V.AsJSON;
end;
function CatalogEquivalent(A,B: TJSONData): Boolean;
begin Result:=Canonical(A)=Canonical(B); end;
function ParsePackage(const Content: string): TJSONObject;
begin Result:=ParseObject(Content); try ValidatePackage(Result); except Result.Free; raise; end; end;
function ReadCatalogPackage(const Path: string): TJSONObject;
begin
  if (LowerCase(ExtractFileExt(Path))<>'.fmp') and (LowerCase(ExtractFileExt(Path))<>'.json') then raise Exception.Create('Selezionare .fmp o .json');
  Result:=ParsePackage(ReadLimited(Path,4*1048576));
end;
procedure WriteCatalogPackage(const Path: string; Package: TJSONObject);
var Content: string;
begin
  ValidateCatalogSet(Package); Content:=Package.AsJSON+#10;
  if Length(Content)>4*1048576 then raise Exception.Create('Pacchetto oltre 4 MiB');
  if (LowerCase(ExtractFileExt(Path))<>'.fmp') and (LowerCase(ExtractFileExt(Path))<>'.json') then raise Exception.Create('Estensione richiesta .fmp o .json');
  WriteAtomicUTF8(Path,Content);
end;
function EmptyPackage: TJSONObject;
begin
  Result:=TJSONObject.Create(['format','ferrum-machina-package','schema',1,'name','Catalogo FM','version','1.0']);
  Result.Add('commands',TJSONArray.Create); Result.Add('procedures',TJSONArray.Create);
end;
procedure AppendCatalogFile(Data: TJSONObject; const Content: string; Index: Integer);
var O: TJSONObject; A,Dest: TJSONArray; J: Integer; Key,Family: string;
begin
  O:=ParseObject(Content);
  try
    Required(O,'schema',jtNumber); if O.Find('schema').AsFloat<>1 then raise Exception.Create('Schema catalogo non valido');
    if Index=2 then Key:='procedures' else Key:='commands'; Required(O,Key,jtArray);
    A:=TJSONArray(O.Find(Key)); Dest:=TJSONArray(Data.Find(Key));
    if Index=0 then Family:='Windows' else Family:='Mac';
    for J:=0 to A.Count-1 do begin
      if A[J].JSONType<>jtObject then raise Exception.Create('Elemento catalogo non valido');
      if (Index<>2) and (TJSONObject(A[J]).Get('os_family','')<>Family) then raise Exception.Create('Famiglia diversa dal file '+Names[Index]);
      Dest.Add(A[J].Clone);
    end;
  finally O.Free; end;
end;
function ReadSet(const Directory,Suffix: string; out Raw: array of string): TJSONObject;
var I: Integer;
begin
  Result:=EmptyPackage;
  try
    RejectCatalogLink(Directory);
    for I:=0 to 2 do begin
      RejectCatalogLink(IncludeTrailingPathDelimiter(Directory)+Names[I]+Suffix);
      Raw[I]:=ReadUTF8(IncludeTrailingPathDelimiter(Directory)+Names[I]+Suffix); AppendCatalogFile(Result,Raw[I],I);
    end;
    ValidateCatalogSet(Result);
  except Result.Free; raise; end;
end;
constructor TCatalogStore.Create(const Directory: string);
begin inherited Create; FDirectory:=IncludeTrailingPathDelimiter(Directory); end;
destructor TCatalogStore.Destroy;
begin FData.Free; inherited Destroy; end;
procedure TCatalogStore.Load;
var D: TJSONObject;
begin
  if FileExistsUTF8(FDirectory+JournalName) then raise Exception.Create('Transazione catalogo incompleta: recupero necessario');
  D:=ReadSet(FDirectory,'',FSnapshot); FData.Free; FData:=D;
end;
procedure TCatalogStore.Publish(const Path, Content: string);
begin
  RejectCatalogLink(FDirectory); RejectCatalogLink(Path);
  WriteAtomicUTF8(Path,Content);
end;
function ExistingEquals(const Path, Content: string): Boolean;
begin
  Result:=False; RejectCatalogLink(Path);
  try if FileExistsUTF8(Path) then Result:=ReadUTF8(Path)=Content; except Result:=False; end;
end;
procedure TCatalogStore.RestoreImages(Images: TJSONObject);
var Raw: array[0..2] of string; I: Integer; D: TJSONObject;
begin
  D:=EmptyPackage;
  try
    for I:=0 to 2 do begin
      Required(Images,Names[I],jtString); Raw[I]:=Images.Get(Names[I],''); AppendCatalogFile(D,Raw[I],I);
    end;
    ValidateCatalogSet(D);
    for I:=0 to 2 do
      if not ExistingEquals(FDirectory+Names[I],Raw[I]) then Publish(FDirectory+Names[I],Raw[I]);
  finally D.Free; end;
end;
procedure TCatalogStore.Recover;
var Journal: TJSONObject;
begin
  Journal:=ParseObject(ReadLimited(FDirectory+JournalName,8*1048576));
  try
    if Journal.Get('format','')<>'fm-catalog-transaction' then raise Exception.Create('Journal non valido');
    Required(Journal,'schema',jtNumber); if Journal.Find('schema').AsFloat<>1 then raise Exception.Create('Schema journal non valido');
    Required(Journal,'before',jtObject); RestoreImages(TJSONObject(Journal.Find('before')));
    if not DeleteFileUTF8(FDirectory+JournalName) then raise Exception.Create('Impossibile chiudere il recupero');
  finally Journal.Free; end;
  Load;
end;
procedure TCatalogStore.RestoreBackup;
var Raw: array[0..2] of string; D,Journal,Images: TJSONObject; I: Integer;
begin
  if FileExistsUTF8(FDirectory+JournalName) then raise Exception.Create('Recuperare prima la transazione incompleta');
  D:=ReadSet(FDirectory,'.bak',Raw); D.Free;
  Journal:=TJSONObject.Create(['format','fm-catalog-transaction','schema',1]); Images:=TJSONObject.Create;
  try
    for I:=0 to 2 do Images.Add(Names[I],Raw[I]); Journal.Add('before',Images);
    Publish(FDirectory+JournalName,Journal.AsJSON); RestoreImages(Images);
    if not DeleteFileUTF8(FDirectory+JournalName) then raise Exception.Create('Recupero da completare');
  finally Journal.Free; end;
  Load;
end;
function TCatalogStore.CopyData: TJSONObject;
begin if FData=nil then raise Exception.Create('Catalogo non caricato'); Result:=TJSONObject(FData.Clone); end;
procedure TCatalogStore.Save(Candidate: TJSONObject);
var Raw,NewRaw: array[0..2] of string; Current,Normalized,O,Journal,Images: TJSONObject;
  A,Target: TJSONArray; I,J: Integer; Key,Family: string;
  Changed: Boolean;
begin
  ValidateCatalogSet(Candidate);
  if FileExistsUTF8(FDirectory+JournalName) then raise Exception.Create('Transazione incompleta');
  Current:=ReadSet(FDirectory,'',Raw); Current.Free;
  for I:=0 to 2 do begin
    if Raw[I]<>FSnapshot[I] then raise Exception.Create('Catalogo modificato da un altro processo; riaprire CATALOGO');
    if FileExistsUTF8(FDirectory+Names[I]+'.tmp') or DirectoryExistsUTF8(FDirectory+Names[I]+'.tmp') or
      FileExistsUTF8(FDirectory+Names[I]+'.bak.tmp') or DirectoryExistsUTF8(FDirectory+Names[I]+'.bak.tmp') then raise Exception.Create('Temporaneo residuo nel catalogo');
  end;
  if Candidate.AsJSON=FData.AsJSON then Exit;
  Normalized:=TJSONObject(Candidate.Clone);
  Journal:=TJSONObject.Create(['format','fm-catalog-transaction','schema',1]); Images:=TJSONObject.Create; Journal.Add('before',Images);
  try
    Changed:=False;
    A:=Items(Normalized,False);
    for J:=0 to A.Count-1 do begin
      O:=TJSONObject(A[J]); if CatalogRisk(O) then Family:='true' else Family:='false';
      O.Delete('risk'); O.Add('risk',Family='true');
    end;
    for I:=0 to 2 do begin
      Images.Add(Names[I],Raw[I]); O:=TJSONObject.Create(['schema',1]); Target:=TJSONArray.Create;
      try
        if I=2 then Key:='procedures' else Key:='commands'; O.Add(Key,Target); A:=TJSONArray(Normalized.Find(Key));
        if I=0 then Family:='Windows' else Family:='Mac';
        for J:=0 to A.Count-1 do if (I=2) or (TJSONObject(A[J]).Get('os_family','')=Family) then Target.Add(A[J].Clone);
        NewRaw[I]:=O.AsJSON+#10;
        Changed:=Changed or (NewRaw[I]<>Raw[I]);
        if Length(NewRaw[I])>1048576 then raise Exception.Create('Catalogo oltre 1 MiB per file');
      finally O.Free; end;
    end;
    if not Changed then Exit;
    Publish(FDirectory+JournalName,Journal.AsJSON);
    try
      for I:=0 to 2 do Publish(FDirectory+Names[I]+'.bak',Raw[I]);
      Current:=ReadSet(FDirectory,'.bak',Raw); Current.Free;
      for I:=0 to 2 do if Raw[I]<>Images.Get(Names[I],'') then raise Exception.Create('Backup non fedele: '+Names[I]);
      for I:=0 to 2 do Publish(FDirectory+Names[I],NewRaw[I]);
      Current:=ReadSet(FDirectory,'',Raw); Current.Free;
      for I:=0 to 2 do if Raw[I]<>NewRaw[I] then raise Exception.Create('Pubblicazione non fedele: '+Names[I]);
      if not DeleteFileUTF8(FDirectory+JournalName) then raise Exception.Create('Journal da recuperare');
    except
      try RestoreImages(Images); DeleteFileUTF8(FDirectory+JournalName); except {Journal conservato: recupero esplicito} end;
      raise;
    end;
    FData.Free; FData:=Normalized; Normalized:=nil;
    for I:=0 to 2 do FSnapshot[I]:=NewRaw[I];
  finally Normalized.Free; Journal.Free; end;
end;
function TCatalogStore.Dependents(const ID: string): string;
var A,V: TJSONArray; P: TJSONObject; I,J: Integer;
begin
  Result:=''; A:=Items(FData,True);
  for I:=0 to A.Count-1 do begin P:=TJSONObject(A[I]); V:=TJSONArray(P.Find('command_ids'));
    for J:=0 to V.Count-1 do if V[J].AsString=ID then begin Result:=Result+P.Get('name','')+' ('+P.Get('id','')+')'+LineEnding; Break; end;
  end;
end;
procedure ReplaceItem(Data: TJSONObject; Item: TJSONObject; IsProcedure: Boolean);
var A: TJSONArray; I: Integer;
begin
  A:=Items(Data,IsProcedure);
  for I:=0 to A.Count-1 do if TJSONObject(A[I]).Get('id','')=Item.Get('id','') then begin A.Delete(I); Break; end;
  A.Add(Item.Clone);
end;
procedure TCatalogStore.PutItem(Item: TJSONObject; IsProcedure: Boolean; AllowDuplicates: Boolean);
var D: TJSONObject; A: TJSONArray; I,J: Integer;
begin
  if IsProcedure and not AllowDuplicates then begin
    ValidateProcedureDefinition(Item); A:=TJSONArray(Item.Find('command_ids'));
    for I:=0 to A.Count-1 do for J:=0 to I-1 do if A[I].AsString=A[J].AsString then raise Exception.Create('Conferma richiesta per duplicati nella procedura');
  end;
  D:=CopyData; try ReplaceItem(D,Item,IsProcedure); Save(D); finally D.Free; end;
end;
procedure TCatalogStore.DeleteItem(const ID: string; IsProcedure: Boolean);
var D: TJSONObject; A: TJSONArray; I: Integer;
begin
  if not IsProcedure and (Dependents(ID)<>'') then raise Exception.Create('Comando referenziato da:'+LineEnding+Dependents(ID));
  D:=CopyData; try A:=Items(D,IsProcedure); for I:=0 to A.Count-1 do if TJSONObject(A[I]).Get('id','')=ID then begin A.Delete(I); Break; end; Save(D); finally D.Free; end;
end;
function TCatalogStore.Preview(Package: TJSONObject): string;
var K,I,J,L,NewCount,SameCount,ConflictCount: Integer; A,V: TJSONArray; Incoming,Existing: TJSONObject; Detail,Kind: string;
begin
  ValidatePackage(Package); NewCount:=0; SameCount:=0; ConflictCount:=0; Detail:='';
  for K:=0 to 1 do begin
    A:=Items(Package,K=1); if K=0 then Kind:='Comando' else Kind:='Procedura';
    for I:=0 to A.Count-1 do begin
      Incoming:=TJSONObject(A[I]); Existing:=FindCatalogItem(FData,Incoming.Get('id',''),K=1);
      if FindCatalogItem(FData,Incoming.Get('id',''),K=0)<>nil then begin Inc(ConflictCount); Detail:=Detail+'CONFLITTO DI TIPO '; end
      else if Existing=nil then begin Inc(NewCount); Detail:=Detail+'NUOVO '; end
      else if CatalogEquivalent(Existing,Incoming) then begin Inc(SameCount); Detail:=Detail+'IDENTICO '; end
      else begin Inc(ConflictCount); Detail:=Detail+'CONFLITTO '; end;
      Detail:=Detail+Kind+' '+Incoming.Get('id','')+LineEnding;
      if K=1 then begin
        V:=TJSONArray(Incoming.Find('command_ids'));
        for J:=0 to V.Count-1 do for L:=0 to J-1 do if V[J].AsString=V[L].AsString then begin
          Detail:=Detail+'RIFERIMENTO RIPETUTO NELLA PLAYLIST '+Incoming.Get('id','')+': '+V[J].AsString+LineEnding; Break;
        end;
      end;
    end;
  end;
  Result:=Package.Get('name','')+' v'+Package.Get('version','')+LineEnding+
    'Comandi: '+IntToStr(Items(Package,False).Count)+'; procedure: '+IntToStr(Items(Package,True).Count)+LineEnding+
    'Nuovi: '+IntToStr(NewCount)+'; identici: '+IntToStr(SameCount)+'; conflitti: '+IntToStr(ConflictCount)+LineEnding+Detail;
end;
function TCatalogStore.Merge(Package: TJSONObject; const Policy: string; Choices: TStrings): TJSONObject;
var K,I: Integer; A: TJSONArray; Incoming,Existing: TJSONObject; Decision,ID: string;
begin
  if (Policy<>'keep') and (Policy<>'update') and (Policy<>'review') then raise Exception.Create('Politica conflitti non valida');
  ValidatePackage(Package); Result:=CopyData;
  try
    for K:=0 to 1 do begin A:=Items(Package,K=1);
      for I:=0 to A.Count-1 do begin
        Incoming:=TJSONObject(A[I]); ID:=Incoming.Get('id',''); Existing:=FindCatalogItem(Result,ID,K=1);
        if FindCatalogItem(Result,ID,K=0)<>nil then raise Exception.Create('ID usato da un tipo diverso: '+ID);
        Decision:=Policy;
        if (Existing<>nil) and not CatalogEquivalent(Existing,Incoming) then begin
          if Policy='review' then begin
            Decision:=''; if Choices<>nil then Decision:=Choices.Values[ID];
            if (Decision<>'keep') and (Decision<>'update') then raise Exception.Create('Conflitto da esaminare: '+ID);
          end;
        end;
        if (Existing=nil) or ((Decision='update') and not CatalogEquivalent(Existing,Incoming)) then ReplaceItem(Result,Incoming,K=1);
      end;
    end;
    ValidateCatalogSet(Result);
  except Result.Free; raise; end;
end;
function TCatalogStore.ExportPackage(CommandIDs, ProcedureIDs: TStrings; All: Boolean;
  const Name, Version: string): TJSONObject;
var Selected: TStringList; A,V: TJSONArray; O,C: TJSONObject; I,J: Integer;
begin
  Result:=EmptyPackage; Result.Strings['name']:=Name; Result.Strings['version']:=Version; Selected:=TStringList.Create;
  try
    try
      A:=Items(FData,True);
      for I:=0 to A.Count-1 do begin O:=TJSONObject(A[I]);
        if All or ((ProcedureIDs<>nil) and (ProcedureIDs.IndexOf(O.Get('id',''))>=0)) then begin
          Items(Result,True).Add(O.Clone); V:=TJSONArray(O.Find('command_ids'));
          for J:=0 to V.Count-1 do if Selected.IndexOf(V[J].AsString)<0 then Selected.Add(V[J].AsString);
        end;
      end;
      A:=Items(FData,False);
      for I:=0 to A.Count-1 do begin O:=TJSONObject(A[I]);
        if All or (Selected.IndexOf(O.Get('id',''))>=0) or ((CommandIDs<>nil) and (CommandIDs.IndexOf(O.Get('id',''))>=0)) then begin
          C:=TJSONObject(O.Clone); C.Delete('risk'); C.Add('risk',CatalogRisk(O)); Items(Result,False).Add(C);
        end;
      end;
      ValidateCatalogSet(Result);
    except Result.Free; raise; end;
  finally Selected.Free; end;
end;
end.
