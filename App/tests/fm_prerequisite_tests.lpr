program fm_prerequisite_tests;
{$mode objfpc}{$H+}{$codepage utf8}
uses Classes, SysUtils, fpjson, LazFileUtils, fm_catalog, fm_execution,
  fm_board_data, fm_jobs, fm_storage, fm_platform;
procedure Check(Value: Boolean; const Msg: string);
begin if not Value then raise Exception.Create(Msg); end;
procedure Run;
var Catalog: TCatalog; Context: TExecutionContext; C,D: TJSONObject;
  Blocks,Confirmations: TStringList; A: TJSONArray; Model: TBoardModel; Job: TJob;
  Root,Path,Before,DocBefore,ID,NativeSystemDir: string; F: TFileStream;
  procedure Inspect;
  begin
    Before:=C.AsJSON; Blocks.Clear; Confirmations.Clear;
    CheckExecution(C,'Windows',Context.Version,Context,Blocks,Confirmations);
    Check(C.AsJSON=Before,'La verifica riscrive la card');
  end;
  procedure Prerequisite(const Value: string);
  begin A:=TJSONArray(C.Find('prerequisites')); A.Clear; A.Add('interpreter'); A.Add(Value); end;
begin
  Catalog:=TCatalog.Create; Context:=nil; C:=nil; Model:=nil; Job:=nil;
  Blocks:=TStringList.Create; Confirmations:=TStringList.Create;
  try
    Check(SizeOf(Pointer)=4,'Test richiesto i386');
    Catalog.Load(CatalogDirectory); Check(Catalog.Issues.Count=0,Catalog.Issues.Text);
    Context:=ReadExecutionContext; NativeSystemDir:=Context.Paths.Values['system_dir'];
    Check(NativeSystemDir=SystemDirectory,'Vista di sistema diversa dall’interprete i386');
    C:=Catalog.CardSnapshot(Catalog.FindCommand('win-whoami'));
    Check(TJSONArray(C.Find('parameters')).Count=0,'Fixture whoami non più esclusiva dei prerequisiti');
    AdaptDefinition(C,Context);
    Check(FileExistsUTF8(IncludeTrailingPathDelimiter(NativeSystemDir)+'whoami.exe'),'whoami assente nella vista Windows del test');
    Inspect; Check(Blocks.Count=0,'Regressione whoami nativo: '+Blocks.Text);

    // Vecchia card M05: già salvata, senza parameter_values né parametri nel comando.
    Check(not DirectoryExistsUTF8(WorkDirectory),'Usare cartella console nuova');
    Job:=TJob.CreateJob('000M05R2','Notebook','Windows',Context.Version); Path:=Job.Path;
    D:=Job.Document; try Model:=TBoardModel.Create(D); finally D.Free; end;
    A:=TJSONArray.Create; try A.Add(C.Clone); Model.ImportCards(A,False); finally A.Free; end;
    ID:=Model.Card(0).Get('instance_id',''); Model.SetNotes(ID,UTF8String('Nota città Ω'));
    Model.SetCompact(ID,True); Model.SetStatus(ID,'anomaly');
    D:=Model.Document; try Job.SaveDocument(D); Model.Saved; finally D.Free; end;
    FreeAndNil(Model); FreeAndNil(Job); C.Free; C:=nil;
    Job:=TJob.LoadJob(Path); D:=Job.Document;
    try Model:=TBoardModel.Create(D); finally D.Free; end;
    C:=TJSONObject(Model.FindCard(ID).Clone); DocBefore:=ReadUTF8(Path);
    Check(C.Find('parameter_values')=nil,'Fixture vecchia contiene valori risolti');
    Inspect; Check(Blocks.Count=0,'Regressione card salvata: '+Blocks.Text);
    Check((ReadUTF8(Path)=DocBefore) and not Model.Dirty,'Verifica riscrive JSON o storico');
    Check(IsCardCompact(C) and (C.Get('status','')='anomaly') and
      (C.Get('notes','')=UTF8String('Nota città Ω')),'Dati card alterati');

    // Directory di sistema simulata con spazi/Unicode: nessun percorso Windows fisso.
    Root:=DistributionDirectory+UTF8String('Sistema prova città Ω\Vista i386');
    Check(ForceDirectoriesUTF8(Root),'Creazione fixture Unicode');
    F:=TFileStream.Create(IncludeTrailingPathDelimiter(Root)+'whoami.exe',fmCreate);
    try F.WriteBuffer('fixture'[1],7); finally F.Free; end; // Solo file fittizio, mai eseguito.
    Context.Paths.Values['system_dir']:=Root; Context.Paths.Values['windows_dir']:=ExtractFileDir(Root);
    Inspect; Check(Blocks.Count=0,'Prerequisito con spazi/Unicode non risolto: '+Blocks.Text);
    Prerequisite('directory:{{windows_dir}}'); Inspect; Check(Blocks.Count=0,'Prerequisito directory non risolto');
    Prerequisite('Controllare {{system_dir}}'); Inspect;
    Check((Blocks.Count=0) and (Pos(Root,Confirmations.Text)>0),'Prerequisito testuale non risolto');
    Prerequisite('file:{{system_dir}}\whoami.exe'); Context.Paths.Values['system_dir']:=''; Inspect;
    Check(Blocks.Count>0,'Directory nativa assente sostituita con un percorso presunto');
    Context.Paths.Values['system_dir']:=Root;
    Prerequisite('file:{{system_dir}}\non-esiste.exe'); Inspect;
    Check(Blocks.Count>0,'Controllo del file effettivamente mancante aggirato');
    Prerequisite('file:{{system_dir}}\whoami.exe');
    C.Add('parameter_values',TJSONObject.Create(['system_dir',Root+'\non-esiste'])); Inspect;
    Check(Blocks.Count>0,'Valore esplicito sostituito silenziosamente dal contesto');
    C.Delete('parameter_values');
    Prerequisite('directory:{{manual_path}}'); Inspect; Check(Blocks.Count>0,'Parametro sconosciuto inventato');
    Prerequisite('directory:{{user_profile}}'); Inspect; Check(Blocks.Count>0,'Profilo cliente presunto');
    C.Add('parameter_values',TJSONObject.Create(['user_profile',Root])); Inspect;
    Check(Blocks.Count=0,'Valore esplicito del profilo non riutilizzato');
    WriteLn('OK: whoami nativo i386/WOW64 senza parametri nel comando, card nuova e salvata.');
    WriteLn('OK: resolver su file/directory, spazi/Unicode, nessun percorso fisso; JSON e dati invariati.');
    WriteLn('OK: file mancante/parametro ignoto bloccati, valori espliciti conservati, profilo non presunto.');
    WriteLn('Nessuna shell, GUI o esecuzione di whoami.');
  finally C.Free; Model.Free; Job.Free; Context.Free; Catalog.Free; Blocks.Free; Confirmations.Free; end;
end;
begin try Run; except on E: Exception do begin WriteLn('ERRORE: ',E.Message); Halt(1); end; end; end.
