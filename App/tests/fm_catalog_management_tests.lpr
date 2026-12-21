program fm_catalog_management_tests;
{$mode objfpc}{$H+}{$codepage utf8}
uses Classes, SysUtils, fpjson, LazFileUtils, fm_catalog_management, fm_catalog,
  fm_execution, fm_storage, fm_jobs, fm_board_data {$IFDEF MSWINDOWS}, Windows{$ENDIF};
type
  TFailStore = class(TCatalogStore)
  public FailOnce,FailRollback,Injected: Boolean;
  protected procedure Publish(const Path, Content: string); override;
  end;
procedure TFailStore.Publish(const Path, Content: string);
begin
  if FailOnce and not Injected and (ExtractFileName(Path)='macos.json') then begin Injected:=True; raise Exception.Create('Errore pubblicazione simulato'); end;
  if Injected and FailRollback and (ExtractFileName(Path)='windows.json') then raise Exception.Create('Rollback interrotto simulato');
  inherited Publish(Path,Content);
end;
procedure Check(Value: Boolean; const Msg: string);
begin if not Value then raise Exception.Create(Msg); end;
procedure PutRaw(const Path, Value: string);
var S: TFileStream;
begin S:=TFileStream.Create(Path,fmCreate); try if Value<>'' then S.WriteBuffer(Value[1],Length(Value)); finally S.Free; end; end;
procedure EmptyFiles(const Dir: string);
begin
  Check(ForceDirectoriesUTF8(Dir),'Cartella test'); PutRaw(Dir+'windows.json','{"schema":1,"commands":[]}');
  PutRaw(Dir+'macos.json','{"schema":1,"commands":[]}'); PutRaw(Dir+'procedure.json','{"schema":1,"procedures":[]}');
end;
function Count(D: TJSONObject; const Key: string): Integer;
begin Result:=TJSONArray(D.Find(Key)).Count; end;
procedure Run;
const Levels: array[0..3] of string=('low','medium','high','critical');
var Store,Other: TFailStore; Runtime: TCatalog; Pkg,Collection,Complete,C,P,D,Merged,Exported,Roundtrip: TJSONObject;
  Choices,CmdIDs,ProcIDs,Blocks,Confirm: TStringList; Context: TExecutionContext;
  Dir,OtherDir,Before,Backup,ID,NewID,OldCommand,JobJSON: string; Failed: Boolean; I: Integer;
  Job: TJob; Board: TBoardModel;
  {$IFDEF MSWINDOWS}W: UnicodeString; Attributes: DWORD;{$ENDIF}
begin
  Store:=nil; Other:=nil; C:=nil; P:=nil; D:=nil; Merged:=nil; Exported:=nil; Roundtrip:=nil; Job:=nil; Board:=nil;
  Choices:=TStringList.Create; CmdIDs:=TStringList.Create; ProcIDs:=TStringList.Create; Blocks:=TStringList.Create; Confirm:=TStringList.Create;
  Context:=TExecutionContext.Create; Runtime:=TCatalog.Create;
  Pkg:=ReadCatalogPackage(DistributionDirectory+'M07_comando.fmp');
  Collection:=ReadCatalogPackage(DistributionDirectory+'M07_raccolta.fmp'); Complete:=ReadCatalogPackage(DistributionDirectory+'M07_procedura_completa.fmp');
  try
    Dir:=IncludeTrailingPathDelimiter(DistributionDirectory+UTF8String('Catalogo prova città Ω')); EmptyFiles(Dir);
    OtherDir:=IncludeTrailingPathDelimiter(DistributionDirectory+'catalogo-pulito'); EmptyFiles(OtherDir);
    Store:=TFailStore.Create(Dir); Store.Load; Other:=TFailStore.Create(OtherDir); Other.Load;
    Check(Pos('Nuovi: 1',Store.Preview(Pkg))>0,'Anteprima comando singolo');
    D:=Store.Merge(Pkg,'keep'); Store.Save(D); FreeAndNil(D); Check(Count(Store.Data,'commands')=1,'Importazione singola');
    Check(Pos('identici: 1',Store.Preview(Pkg))>0,'Identico confuso con conflitto');
    D:=Store.Merge(Collection,'keep'); Store.Save(D); FreeAndNil(D); Check(Count(Store.Data,'commands')=2,'Importazione raccolta');
    D:=Store.Merge(Complete,'keep'); Store.Save(D); FreeAndNil(D); Check(Count(Store.Data,'procedures')=1,'Procedura completa');
    C:=TJSONObject(FindCatalogItem(Store.Data,'win-ver',False).Clone); ID:=C.Get('id','');
    C.Strings['title']:='Titolo modificato'; C.Strings['command']:=UTF8String('echo città Ω')+#10+'ver';
    Store.PutItem(C,False); Check(FindCatalogItem(Store.Data,ID,False).Get('id','')=ID,'ID modifica cambiato');
    NewID:=NewCatalogID('cmd'); C.Strings['id']:=NewID; Store.PutItem(C,False); Check(Count(Store.Data,'commands')=3,'Duplicazione');
    Check(FindCatalogItem(Store.Data,NewID,False).Get('command','')=C.Get('command',''),'Multilinea Unicode perso');
    Store.DeleteItem(NewID,False); Check(Count(Store.Data,'commands')=2,'Eliminazione');
    Failed:=False; try Store.DeleteItem('win-ver',False); except Failed:=True; end;
    Check(Failed and (Pos('Verifica informativa',Store.Dependents('win-ver'))>0),'Eliminazione genera riferimento invalido');
    C.Strings['id']:=ID; C.Strings['title']:=''; Failed:=False;
    try Store.PutItem(C,False); except Failed:=True; end; Check(Failed,'Titolo vuoto accettato'); C.Free; C:=nil;

    P:=TJSONObject(FindCatalogItem(Store.Data,'std-win-info',True).Clone);
    TJSONArray(P.Find('command_ids')).Exchange(0,1); Store.PutItem(P,True);
    Check(TJSONArray(FindCatalogItem(Store.Data,'std-win-info',True).Find('command_ids'))[0].AsString='win-whoami','Ordine playlist perso');
    TJSONArray(P.Find('command_ids')).Add('win-ver'); Failed:=False;
    try Store.PutItem(P,True); except Failed:=True; end; Check(Failed,'Duplicati playlist senza conferma'); Store.PutItem(P,True,True);
    P.Strings['id']:=NewCatalogID('proc'); Store.PutItem(P,True,True); Store.DeleteItem(P.Get('id',''),True);
    TJSONArray(P.Find('command_ids')).Add('missing'); Failed:=False; try Store.PutItem(P,True,True); except Failed:=True; end; Check(Failed,'Riferimento mancante accettato');
    TJSONArray(P.Find('command_ids')).Delete(TJSONArray(P.Find('command_ids')).Count-1);
    P.Strings['os_family']:='Mac'; Failed:=False; try Store.PutItem(P,True,True); except Failed:=True; end; Check(Failed,'Playlist di famiglia incompatibile accettata');
    P.Free; P:=nil;
    Check(Pos('CONFLITTO',Store.Preview(Complete))>0,'Conflitti comando/procedura non rilevati');
    D:=Store.Merge(Complete,'keep'); Check(FindCatalogItem(D,'win-ver',False).Get('title','')='Titolo modificato','Mantieni sovrascrive'); D.Free; D:=nil;
    D:=Store.Merge(Complete,'update'); Check(FindCatalogItem(D,'win-ver',False).Get('title','')='Versione Windows','Aggiorna non applicato'); D.Free; D:=nil;
    Failed:=False; try D:=Store.Merge(Complete,'review'); except Failed:=True; end; Check(Failed,'Esame singolo senza scelte');
    Choices.Values['win-ver']:='keep'; Choices.Values['std-win-info']:='update'; D:=Store.Merge(Complete,'review',Choices);
    Check(FindCatalogItem(D,'win-ver',False).Get('title','')='Titolo modificato','Scelta comando persa'); Store.Save(D); FreeAndNil(D);
    D:=TJSONObject(Complete.Clone); TJSONObject(TJSONArray(D.Find('commands'))[0]).Strings['id']:='../bad';
    Failed:=False; try ValidatePackage(D); except Failed:=True; end; Check(Failed,'ID invalido'); FreeAndNil(D);
    Failed:=False; try D:=ParsePackage('{corrotto'); except Failed:=True; end; Check(Failed,'Pacchetto corrotto');
    D:=TJSONObject(Complete.Clone); TJSONArray(D.Find('commands')).Add(TJSONArray(D.Find('commands'))[0].Clone);
    Failed:=False; try ValidatePackage(D); except Failed:=True; end; Check(Failed,'Duplicati nel pacchetto'); FreeAndNil(D);
    D:=TJSONObject(Complete.Clone); TJSONObject(TJSONArray(D.Find('commands'))[0]).Add('instance_id','dato-lavorazione');
    Failed:=False; try ValidatePackage(D); except Failed:=True; end; Check(Failed,'Dati lavorazione nel pacchetto'); FreeAndNil(D);
    D:=TJSONObject(Complete.Clone); TJSONArray(D.Find('commands')).Clear;
    Merged:=Store.Merge(D,'keep'); Check(Count(Merged,'procedures')>0,'Riferimenti al catalogo esistente non risolti'); FreeAndNil(Merged);
    Failed:=False; try Merged:=Other.Merge(D,'keep'); except Failed:=True; end; Check(Failed,'Procedura orfana importata in pulito'); FreeAndNil(D);
    ProcIDs.Add('std-win-info'); Exported:=Store.ExportPackage(CmdIDs,ProcIDs,False,'Procedura completa','1.0');
    Check(Count(Exported,'commands')=2,'Dipendenze esportate duplicate o mancanti');
    WriteCatalogPackage(DistributionDirectory+'roundtrip.fmp',Exported); Roundtrip:=ReadCatalogPackage(DistributionDirectory+'roundtrip.fmp');
    Check(CatalogEquivalent(Exported,Roundtrip),'Roundtrip FMP perde dati'); D:=Other.Merge(Roundtrip,'keep'); Other.Save(D); FreeAndNil(D);
    Check(Count(Other.Data,'commands')=2,'Reimportazione autosufficiente');
    CmdIDs.Add('win-ver'); CmdIDs.Add('win-whoami'); D:=Store.ExportPackage(CmdIDs,nil,False,'Comandi','1.0');
    Check((Count(D,'commands')=2) and (Count(D,'procedures')=0),'Esportazione selezione multipla comandi'); FreeAndNil(D);
    P:=TJSONObject(FindCatalogItem(Store.Data,'std-win-info',True).Clone); P.Strings['id']:=NewCatalogID('proc'); Store.PutItem(P,True);
    ProcIDs.Add(P.Get('id','')); D:=Store.ExportPackage(nil,ProcIDs,False,'Procedure','1.0');
    Check((Count(D,'commands')=2) and (Count(D,'procedures')=2),'Procedure multiple o dipendenze duplicate'); FreeAndNil(D);
    Store.DeleteItem(P.Get('id',''),True); FreeAndNil(P);

    // Errori in mezzo alla pubblicazione: rollback completo o journal recuperabile.
    Before:=Store.Data.AsJSON; D:=Store.CopyData; TJSONObject(TJSONArray(D.Find('commands'))[0]).Strings['title']:='Modifica non pubblicabile';
    Store.FailOnce:=True; Store.Injected:=False; Failed:=False; try Store.Save(D); except Failed:=True; end;
    Check(Failed and (Store.Data.AsJSON=Before),'Errore pubblica parzialmente la memoria');
    Store.FailOnce:=False; Store.Load; Check(Store.Data.AsJSON=Before,'Rollback file incompleto');
    Store.FailOnce:=True; Store.FailRollback:=True; Store.Injected:=False; Failed:=False;
    try Store.Save(D); except Failed:=True; end; Check(Failed and FileExistsUTF8(Dir+'.fm-catalog-transaction.json'),'Journal non conservato');
    Runtime.Load(Dir); Check((Runtime.CommandCount=0) and (Runtime.Issues.Count>0),'Lettore espone transazione parziale');
    Store.FailOnce:=False; Store.FailRollback:=False; Store.Recover; Check(Store.Data.AsJSON=Before,'Recupero transazione non fedele'); FreeAndNil(D);
    Backup:=ReadUTF8(Dir+'windows.json.bak'); PutRaw(Dir+'windows.json','{corrotto'); D:=Store.CopyData;
    Failed:=False; try Store.Save(D); except Failed:=True; end; Check(Failed and (ReadUTF8(Dir+'windows.json.bak')=Backup),'Backup valido sovrascritto da corrotto'); FreeAndNil(D);
    Store.RestoreBackup; ValidateCatalogSet(Store.Data);
    Backup:=ReadUTF8(Dir+'windows.json.bak'); D:=Store.CopyData;
    PutRaw(Dir+'windows.json',ReadUTF8(Dir+'windows.json')+#10);
    Failed:=False; try Store.Save(D); except Failed:=True; end;
    Check(Failed and (ReadUTF8(Dir+'windows.json.bak')=Backup),'Modifica esterna sovrascritta o backup alterato'); FreeAndNil(D); Store.Load;
    Backup:=ReadUTF8(Dir+'windows.json.bak'); D:=Store.CopyData; Store.Save(D); FreeAndNil(D);
    Check(ReadUTF8(Dir+'windows.json.bak')=Backup,'Salvataggio identico sostituisce backup precedente');
    {$IFDEF MSWINDOWS}
    W:=UTF8Decode(Dir+'windows.json.bak'); Attributes:=GetFileAttributesW(PWideChar(W)); Backup:=ReadUTF8(Dir+'windows.json.bak');
    Check(SetFileAttributesW(PWideChar(W),Attributes or FILE_ATTRIBUTE_READONLY),'Attributi backup test');
    try
      D:=Store.CopyData; TJSONObject(TJSONArray(D.Find('commands'))[0]).Strings['title']:='Errore backup'; Failed:=False; try Store.Save(D); except Failed:=True; end;
      Check(Failed and (ReadUTF8(Dir+'windows.json.bak')=Backup) and not FileExistsUTF8(Dir+'.fm-catalog-transaction.json'),'Errore reale backup altera dati'); FreeAndNil(D);
    finally Check(SetFileAttributesW(PWideChar(W),Attributes),'Ripristino attributi backup'); end;
    {$ENDIF}
    PutRaw(Dir+'windows.json.tmp','residuo'); D:=Store.CopyData; Failed:=False;
    try Store.Save(D); except Failed:=True; end; Check(Failed and (ReadUTF8(Dir+'windows.json.tmp')='residuo'),'Residuo ignorato'); FreeAndNil(D); DeleteFileUTF8(Dir+'windows.json.tmp');
    // Rischio bool e conversione prudente dei quattro valori delle lavorazioni legacy.
    Context.Family:='Windows'; Context.Version:='11'; Context.Major:=10; Context.CmdPath:=ParamStr(0); Context.PowerShellPath:=ParamStr(0);
    C:=TJSONObject(TJSONArray(Pkg.Find('commands'))[0].Clone); C.Add('original_command','ver'); C.Add('current_command','ver');
    for I:=0 to 3 do begin C.Delete('risk'); C.Add('risk',Levels[I]); Blocks.Clear; Confirm.Clear;
      Check(CatalogRisk(C)=(I>0),'Conversione rischio legacy'); CheckExecution(C,'Windows','11',Context,Blocks,Confirm);
      Check((Blocks.Count=0) and ((Confirm.Count>0)=(I>0)),'Conferma preventiva legacy errata');
    end;
    C.Delete('risk'); C.Add('risk',False); C.Strings['current_command']:='echo modificato'; Blocks.Clear; Confirm.Clear;
    CheckExecution(C,'Windows','11',Context,Blocks,Confirm); Check(Confirm.Count>0,'Modifica manuale senza conferma con risk=false');
    C.Strings['current_command']:='ver'; C.Delete('risk'); C.Add('risk',True); Confirm.Clear; Blocks.Clear;
    CheckExecution(C,'Windows','11',Context,Blocks,Confirm); Check((Blocks.Count=0) and (Confirm.Count>0),'risk=true senza conferma');
    C.Free; C:=nil;
    // Una lavorazione conserva il proprio snapshot anche dopo modifica/eliminazione catalogo.
    Runtime.Load(OtherDir); Job:=TJob.CreateJob('000M07','Notebook','Windows','11'); D:=Job.Document;
    try Board:=TBoardModel.Create(D); finally FreeAndNil(D); end;
    C:=Runtime.CardSnapshot(Runtime.FindCommand('win-ver')); P:=TJSONObject.Create;
    TJSONArray(Pkg.Find('commands')).Clear; TJSONArray(Pkg.Find('commands')).Add(C.Clone);
    Board.ImportCards(TJSONArray(Pkg.Find('commands')),False); ID:=Board.Card(0).Get('instance_id',''); OldCommand:=Board.Card(0).Get('current_command','');
    D:=Board.Document; try Job.SaveDocument(D); finally FreeAndNil(D); end; JobJSON:=ReadUTF8(Job.Path);
    C.Strings['title']:='Catalogo cambiato'; C.Delete('command_id'); C.Delete('original_command'); C.Delete('current_command'); Other.PutItem(C,False);
    Check((ReadUTF8(Job.Path)=JobJSON) and (Board.FindCard(ID).Get('current_command','')=OldCommand),'Catalogo modifica lavorazione');
    P.Free; P:=nil;
    WriteLn('OK: CRUD/ID, campi, playlist/riferimenti/ordine/duplicati, rischio bool e quattro legacy, conferme M05.');
    WriteLn('OK: FMP singolo/raccolta/procedura, identici/conflitti/scelte, invalidi, export/reimport e Unicode multilinea.');
    WriteLn('OK: backup, rollback e recupero interrotto, corrotto/residui, lettori protetti e lavorazioni indipendenti.');
    WriteLn('Nessuna GUI, shell o comando del catalogo eseguito.');
  finally Board.Free; Job.Free; C.Free; P.Free; D.Free; Merged.Free; Exported.Free; Roundtrip.Free; Store.Free; Other.Free;
    Pkg.Free; Collection.Free; Complete.Free; Choices.Free; CmdIDs.Free; ProcIDs.Free; Blocks.Free; Confirm.Free; Context.Free; Runtime.Free; end;
end;
begin try Run; except on E: Exception do begin WriteLn('ERRORE: ',E.Message); Halt(1); end; end; end.
