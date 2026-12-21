program fm_powershell_scripts_tests;
{$mode objfpc}{$H+}{$codepage utf8}
uses Classes, SysUtils, fpjson, LazUTF8, LazFileUtils, Windows,
  fm_catalog, fm_catalog_management, fm_execution, fm_script_files,
  fm_parameters, fm_platform, fm_storage, fm_jobs, fm_board_data;
var Calls: Integer; RejectUAC: Boolean; FakeProcess: THandle; LastFile: string;
procedure Check(Value: Boolean; const Msg: string);
begin if not Value then raise Exception.Create(Msg); end;
function FakeLaunch(const Request: TLaunchRequest; Owner: PtrUInt): TLaunchResult;
var H: THandle; W,Target,Substitute: UnicodeString; Buffer: RawByteString; Size,Returned: DWORD; ReparseSet: Boolean;
  procedure WordAt(Index: Integer; Value: Word);
  begin Move(Value,Buffer[Index+1],2); end;
begin
  Inc(Calls); Result:=Default(TLaunchResult);
  LastFile:=IncludeTrailingPathDelimiter(Request.WorkingDirectory)+Request.ScriptRelative; W:=UTF8Decode(LastFile);
  Check(FileExistsUTF8(LastFile),'File non preparato dopo la conferma');
  Check(ReadUTF8(LastFile)=string(Request.ScriptBytes),'Byte o BOM errati');
  H:=CreateFileW(PWideChar(W),GENERIC_WRITE,FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE,nil,OPEN_EXISTING,0,0);
  if H<>INVALID_HANDLE_VALUE then begin CloseHandle(H); Check(False,'File modificabile durante avvio'); end;
  Check(not DeleteFileW(PWideChar(W)),'File cancellabile durante avvio');
  Check(not MoveFileW(PWideChar(W),PWideChar(W+'.sostituito')),'File sostituibile durante avvio');
  Check(not MoveFileW(PWideChar(UTF8Decode(Request.WorkingDirectory)),PWideChar(UTF8Decode(Request.WorkingDirectory+'.spostata'))),'Directory portable rinominabile durante avvio');
  Target:=UTF8Decode(DistributionDirectory+'junction-target'); Check(ForceDirectoriesUTF8(UTF8Encode(Target)),'Target reparse di prova');
  Substitute:='\??\'+Target; Size:=16+(Length(Substitute)+Length(Target)+2)*2; SetLength(Buffer,Size); FillChar(Buffer[1],Size,0);
  Returned:=$A0000003; Move(Returned,Buffer[1],4); WordAt(4,Size-8);
  WordAt(8,0); WordAt(10,Length(Substitute)*2); WordAt(12,(Length(Substitute)+1)*2); WordAt(14,Length(Target)*2);
  Move(Substitute[1],Buffer[17],Length(Substitute)*2); Move(Target[1],Buffer[17+(Length(Substitute)+1)*2],Length(Target)*2);
  H:=CreateFileW(PWideChar(UTF8Decode(Request.WorkingDirectory)),GENERIC_WRITE,FILE_SHARE_READ or FILE_SHARE_WRITE or FILE_SHARE_DELETE,nil,OPEN_EXISTING,FILE_FLAG_BACKUP_SEMANTICS or $00200000,0);
  ReparseSet:=False;
  if H<>INVALID_HANDLE_VALUE then try
    ReparseSet:=DeviceIoControl(H,$000900A4,@Buffer[1],Length(Buffer),nil,0,Returned,nil);
    if ReparseSet then begin
      WordAt(4,0); Check(DeviceIoControl(H,$000900AC,@Buffer[1],8,nil,0,Returned,nil),'Ripristino reparse fixture');
    end;
  finally CloseHandle(H); end;
  Check(not ReparseSet,'Percorso sostituibile tramite junction durante avvio');
  if RejectUAC then begin
    Check(Request.Elevated and (Request.Verb='runas'),'Rifiuto UAC non elevato'); Result.Detail:='UAC rifiutata, 1223 (simulato)'; Exit;
  end;
  FakeProcess:=CreateEventW(nil,True,False,nil); Check(FakeProcess<>0,'Evento processo fittizio');
  Result.Accepted:=True; Result.ProcessHandle:=PtrUInt(FakeProcess); Result.Detail:='Avvio accettato (fittizio), esito non verificato';
end;
procedure Run;
var Catalog: TCatalog; Context,Native: TExecutionContext; C,Values,Package,D: TJSONObject;
  Blocks,Confirm: TStringList; Request,Other: TLaunchRequest; Response: TLaunchResult;
  Script: TProtectedScript; Root,Text,Template,ID,Path,Before: string; I,OldCalls: Integer;
  Failed: Boolean; Stream: TFileStream; Offset: LongWord; Machine: Word;
  Job: TJob; Model: TBoardModel;
  Definitions: TJSONArray;
  procedure Inspect;
  begin Blocks.Clear; Confirm.Clear; CheckExecution(C,'Windows','11',Context,Blocks,Confirm); end;
begin
  Catalog:=TCatalog.Create; Context:=TExecutionContext.Create; Native:=nil; C:=nil; Values:=nil; Package:=nil; D:=nil; Script:=nil; Job:=nil; Model:=nil;
  Blocks:=TStringList.Create; Confirm:=TStringList.Create; Definitions:=nil;
  try
    Catalog.Load(CatalogDirectory); Check(Catalog.Issues.Count=0,Catalog.Issues.Text);
    C:=Catalog.CardSnapshot(Catalog.FindCommand('win-ps-info')); Values:=TJSONObject.Create;
    Root:=DistributionDirectory+UTF8String('Portable prova città Ω'); Check(ForceDirectoriesUTF8(Root),'Directory Unicode');
    Context.Family:='Windows'; Context.Version:='11'; Context.Major:=10; Context.PowerShellPath:=ParamStrUTF8(0);
    Context.CmdPath:=ParamStrUTF8(0); Context.Paths.Values['app_dir']:=Root; Context.Signature:='test';
    C.Strings['command']:='Write-Output {{app_dir}}'; C.Strings['original_command']:=C.Get('command',''); C.Strings['current_command']:=C.Get('command','');
    Values.Add('app_dir',Root); AdaptDefinition(C,Context);
    Request:=PrepareLaunch(C,Context); Check((Request.ScriptRelative='') and (Pos('-EncodedCommand',Request.Parameters)>0),'Comando breve non preservato');
    Text:='if ($true) { foreach ($x in 1..2) { Write-Output $x }}'+#10+'Write-Output {{app_dir}}';
    C.Strings['command']:=Text; C.Strings['current_command']:=Text; ValidateCommandDefinition(C);
    Text:=ResolveText(Text,'powershell',Values); Check(Pos('}}',Text)>0,'Blocchi annidati alterati');
    Check(not HasFMPlaceholder(Text),'Parentesi PowerShell scambiate per parametro');
    Failed:=False; C.Strings['command']:='Write-Output {{unknown}}';
    try ValidateCommandDefinition(C); except Failed:=True; end; Check(Failed,'Parametro non dichiarato accettato');
    Failed:=False; C.Strings['command']:='Write-Output {{app_dir }';
    try ValidateCommandDefinition(C); except Failed:=True; end; Check(Failed,'Parametro dichiarato malformato accettato');
    C.Strings['command']:='& { & { Write-Output ''normale'' }}'; ValidateCommandDefinition(C);
    Check(ResolveText(C.Get('command',''),'powershell',Values)=C.Get('command',''),'Graffe consecutive modificate');

    Template:='Write-Output {{app_dir}}'+#10;
    while Length(Template)<40000 do Template:=Template+'if ($true) { & { Write-Output ''città Ω 日本語'' }}'+#10;
    C.Strings['command']:=Template; C.Strings['original_command']:=Template; C.Strings['current_command']:=ResolveText(Template,'powershell',Values);
    if C.Find('parameter_values')<>nil then C.Delete('parameter_values'); C.Add('parameter_values',Values.Clone);
    Inspect; Check(Blocks.Count=0,Blocks.Text); Request:=PrepareLaunch(C,Context);
    Check((ExtractFileExt(Request.ScriptRelative)='.ps1') and (Pos('-NoProfile -NoExit -File "',Request.Parameters)>0),'Script >32 KiB non usa -File');
    Check(Copy(Request.ScriptBytes,1,3)=#$EF#$BB#$BF,'BOM UTF-8 assente');
    Check(Copy(Request.ScriptBytes,4,Length(Request.ScriptBytes))=UTF8String(C.Get('current_command','')),'Testo effettivo alterato');
    Check(not FileExistsUTF8(IncludeTrailingPathDelimiter(Root)+Request.ScriptRelative),'File creato prima delle conferme');
    Other:=PrepareLaunch(C,Context); Check(Other.ScriptRelative<>Request.ScriptRelative,'Nomi temporanei non univoci');
    while Length(Template)<120000 do Template:=Template+'if ($true) { & { Write-Output ''città Ω 日本語'' }}'+#10;
    C.Strings['command']:=Template; C.Strings['original_command']:=Template; C.Strings['current_command']:=ResolveText(Template,'powershell',Values);
    ValidateCommandDefinition(C); Inspect; Check(Blocks.Count=0,'Limite 64 KiB ancora applicato a PowerShell: '+Blocks.Text);
    Request:=PrepareLaunch(C,Context); Check(Length(Request.ScriptBytes)>100*1024,'Fixture >100 KiB');
    Check(Pos('ExecutionPolicy',Request.Parameters)=0,'Policy modificata');
    // Schema FMP invariato, stesso script incorporato e senza file esterni.
    Package:=TJSONObject.Create(['format','ferrum-machina-package','schema',1,'name','Script esteso','version','1.0']);
    Package.Add('commands',TJSONArray.Create); Package.Add('procedures',TJSONArray.Create);
    D:=TJSONObject(Catalog.FindCommand('win-ps-info').Clone); D.Strings['command']:=Template; TJSONArray(Package.Find('commands')).Add(D); D:=nil;
    ValidatePackage(Package);
    Response:=LaunchPreparedCommand(Request,0,@FakeLaunch); Check(Response.Accepted and ProtectedScriptsActive,'Durata file non tracciata');
    PollProtectedScripts; Check(FileExistsUTF8(LastFile),'Script cancellato prima della fine');
    Check(SetEvent(FakeProcess),'Fine processo fittizio'); FakeProcess:=0;
    Text:=PollProtectedScripts; Check((Text='') and not ProtectedScriptsActive and not FileExistsUTF8(LastFile),'Pulizia dopo chiusura non riuscita: '+Text);
    C.Booleans['requires_admin']:=True; Inspect; Check(Confirm.Count>0,'Conferma elevazione mancante');
    Request:=PrepareLaunch(C,Context); RejectUAC:=True;
    Response:=LaunchPreparedCommand(Request,0,@FakeLaunch);
    Check(not Response.Accepted and not FileExistsUTF8(LastFile) and not ProtectedScriptsActive,'Rifiuto UAC non pulisce il file inutilizzato'); RejectUAC:=False;
    Check(ProtectedScriptVolume('NTFS',$8,3) and not ProtectedScriptVolume('FAT32',0,2) and
      not ProtectedScriptVolume('exFAT',0,2) and not ProtectedScriptVolume('NTFS',$8,4),'Filesystem non sicuro consentito');
    Failed:=False; try Script:=TProtectedScript.Create('\\server\share',Request.ScriptRelative,Request.ScriptBytes); except Failed:=True; end;
    Check(Failed and (Script=nil),'UNC non bloccato prima dell’accesso');
    // Errore reale di preparazione: il percorso della directory è occupato da un file.
    Other:=Request; Other.WorkingDirectory:=DistributionDirectory+'bloccata'; Check(ForceDirectoriesUTF8(Other.WorkingDirectory),'Directory bloccata test');
    Stream:=TFileStream.Create(Other.WorkingDirectory+'\EsecuzioniPS',fmCreate); Stream.Free; OldCalls:=Calls; Failed:=False;
    try LaunchPreparedCommand(Other,0,@FakeLaunch); except Failed:=True; end;
    Check(Failed and (Calls=OldCalls),'Avviatore chiamato dopo errore scrittura/preparazione');
    Native:=ReadExecutionContext;
    if IsWow64Host and (Native.PowerShellPath<>'') then begin
      Check(Pos('\Sysnative\',Native.PowerShellPath)>0,'Interprete rediretto a x86');
      Stream:=TFileStream.Create(Native.PowerShellPath,fmOpenRead or fmShareDenyNone);
      try Stream.Position:=$3C; Stream.ReadBuffer(Offset,4); Stream.Position:=Offset+4; Stream.ReadBuffer(Machine,2);
        Check(Machine=$8664,'PowerShell nativo non AMD64 sul sistema x64 di collaudo');
      finally Stream.Free; end;
    end;
    Check(not DirectoryExistsUTF8(WorkDirectory),'Usare cartella console nuova');
    Job:=TJob.CreateJob('000PSR2','Notebook','Windows','11'); Path:=Job.Path; D:=Job.Document;
    try Model:=TBoardModel.Create(D); finally FreeAndNil(D); end;
    Definitions:=TJSONArray.Create; Definitions.Add(Catalog.CardSnapshot(TJSONObject(TJSONArray(Package.Find('commands'))[0])));
    Model.ImportCards(Definitions,False); ID:=Model.Card(0).Get('instance_id','');
    Model.SetCommand(ID,C.Get('current_command',''));
    Model.RecordExecution(ID,'simulato','execution_requested',Request.Command,Request.Interpreter,True,Request.Parameters);
    Model.RecordExecution(ID,'simulato','execution_failed',Request.Command,Request.Interpreter,True,Response.Detail);
    D:=Model.Document; try Job.SaveDocument(D); finally FreeAndNil(D); end;
    Before:=Request.Command; FreeAndNil(Job); Job:=TJob.LoadJob(Path); D:=Job.Document;
    Check(TJSONObject(TJSONArray(D.Find('history'))[TJSONArray(D.Find('history')).Count-1]).Get('command','')=Before,'Storico perde testo effettivo >100 KiB');
    Check(Model.FindCard(ID).Get('status','')='pending','Esito manuale modificato');
    WriteLn('OK: breve EncodedCommand, >32 KiB/>100 KiB -File UTF-8 BOM, Unicode/percorsi/parametri, FMP invariato.');
    WriteLn('OK: graffe PowerShell, parametri sconosciuti/malformati bloccati, PE PowerShell AMD64 verificato.');
    WriteLn('OK: file/percorso non sostituibili, lifetime simulato, UAC fittizia/rifiuto, errori I/O, pulizia e storico completo.');
    WriteLn('Nessuna GUI, PowerShell o comando del catalogo avviati.');
  finally if FakeProcess<>0 then begin SetEvent(FakeProcess); PollProtectedScripts; end;
    Definitions.Free; Script.Free; D.Free; Model.Free; Job.Free; Package.Free; Values.Free; C.Free; Native.Free; Context.Free; Catalog.Free; Blocks.Free; Confirm.Free; end;
end;
begin try Run; except on E: Exception do begin WriteLn('ERRORE: ',E.Message); Halt(1); end; end; end.
