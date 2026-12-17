unit fm_execution;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes, SysUtils, fpjson;
type
  TExecutionContext = class
  public
    Family, Version, Signature, CmdPath, PowerShellPath: string;
    Major, OEMCodePage: Integer;
    IsAdmin,PowerShellNative64: Boolean;
    Paths: TStringList;
    constructor Create;
    destructor Destroy; override;
  end;
  TLaunchRequest = record
    Command, Interpreter, Parameters, WorkingDirectory, Verb: string;
    ScriptRelative, Encoding: string;
    ScriptBytes: RawByteString;
    Elevated: Boolean;
  end;
  TLaunchResult = record
    Accepted: Boolean;
    Detail: string;
    ProcessHandle: PtrUInt;
  end;
  TLaunchFunction = function(const Request: TLaunchRequest; Owner: PtrUInt): TLaunchResult;
function ReadExecutionContext: TExecutionContext;
function ParameterValues(Card: TJSONObject): TJSONObject;
function ParameterNeedsInput(Definition, Values: TJSONObject): Boolean;
function ResolveText(const Value, Terminal: string; Values: TJSONObject; QuoteValues: Boolean = True): string;
procedure AdaptDefinition(Card: TJSONObject; Context: TExecutionContext);
procedure CheckExecution(Card: TJSONObject; const JobFamily, JobVersion: string;
  Context: TExecutionContext; Blocks, Confirmations: TStrings);
function PrepareLaunch(Card: TJSONObject; Context: TExecutionContext): TLaunchRequest;
procedure WriteLaunchScript(const Request: TLaunchRequest);
function DispatchLaunch(const Request: TLaunchRequest; Owner: PtrUInt;
  Launcher: TLaunchFunction = nil): TLaunchResult;
function LaunchPreparedCommand(const Request: TLaunchRequest; Owner: PtrUInt;
  Launcher: TLaunchFunction = nil): TLaunchResult;
implementation
uses LazUTF8, LazFileUtils, base64, fm_catalog, fm_platform, fm_storage, fm_parameters, fm_script_files
  {$IFDEF MSWINDOWS}, Windows, ShellApi{$ENDIF};

constructor TExecutionContext.Create;
begin inherited Create; Paths:=TStringList.Create; OEMCodePage:=437; end;
destructor TExecutionContext.Destroy;
begin Paths.Free; inherited Destroy; end;
procedure Put(O: TJSONObject; const Key: string; V: TJSONData);
begin if O.Find(Key)<>nil then O.Delete(Key); O.Add(Key,V); end;
function ParameterValues(Card: TJSONObject): TJSONObject;
var V: TJSONData;
begin
  V:=Card.Find('parameter_values');
  if V=nil then Exit(TJSONObject.Create);
  if V.JSONType<>jtObject then raise Exception.Create('Valori parametri non validi.');
  Result:=TJSONObject(V.Clone);
end;
function ReadExecutionContext: TExecutionContext;
{$IFDEF MSWINDOWS}
type
  TVersion = packed record
    Size, Major, Minor, Build, Platform: DWORD; CSD: array[0..127] of WideChar;
    SPMajor, SPMinor, Suite: Word; Product, Reserved: Byte;
  end;
  TGetVersion = function(var Info: TVersion): LongInt; stdcall;
  TIsAdmin = function: BOOL; stdcall;
var Info: TVersion; Proc: TGetVersion; AdminProc: TIsAdmin; Buffer: array[0..32767] of WideChar;
  Count: DWORD; S, Computer: string;
begin
  Result:=TExecutionContext.Create;
  try
    Result.Family:='Windows';
    Proc:=TGetVersion(GetProcAddress(GetModuleHandle('ntdll.dll'),'RtlGetVersion'));
    FillChar(Info,SizeOf(Info),0); Info.Size:=SizeOf(Info);
    if Assigned(Proc) and (Proc(Info)=0) then begin
      Result.Major:=Info.Major;
      if Info.Product=1 then begin
        if (Info.Major=5) and (Info.Minor=1) then Result.Version:='XP'
        else if Info.Major=6 then case Info.Minor of 0:Result.Version:='Vista'; 1:Result.Version:='7'; 2:Result.Version:='8'; 3:Result.Version:='8.1'; end
        else if Info.Major=10 then begin if Info.Build>=22000 then Result.Version:='11' else Result.Version:='10'; end;
      end;
    end;
    Count:=GetWindowsDirectoryW(@Buffer[0],Length(Buffer));
    if (Count=0) or (Count>=Length(Buffer)) then raise Exception.Create('Directory Windows non rilevata.');
    S:=UTF8Encode(UnicodeString(PWideChar(@Buffer[0]))); Result.Paths.Values['windows_dir']:=S;
    Result.Paths.Values['system_drive']:=IncludeTrailingPathDelimiter(ExtractFileDrive(S));
    Result.Paths.Values['system_dir']:=SystemDirectory;
    Result.Paths.Values['user_profile']:=CurrentUserDirectory;
    Count:=GetTempPathW(Length(Buffer),@Buffer[0]);
    if (Count>0) and (Count<Length(Buffer)) then Result.Paths.Values['temp_dir']:=UTF8Encode(UnicodeString(PWideChar(@Buffer[0])));
    Result.Paths.Values['app_dir']:=ExcludeTrailingPathDelimiter(DistributionDirectory);
    Result.CmdPath:=IncludeTrailingPathDelimiter(SystemDirectory)+'cmd.exe';
    Result.PowerShellPath:=WindowsPowerShellPath;
    Result.PowerShellNative64:=(Result.PowerShellPath<>'') and IsWow64Host;
    Result.OEMCodePage:=GetOEMCP;
    // IsUserAnAdmin è disponibile su XP: nessuna presunzione di UAC su quel sistema.
    AdminProc:=TIsAdmin(GetProcAddress(GetModuleHandle('shell32.dll'),'IsUserAnAdmin'));
    Result.IsAdmin:=Assigned(AdminProc) and AdminProc();
    Count:=Length(Buffer); Computer:='';
    if GetComputerNameW(@Buffer[0],Count) then Computer:=UTF8Encode(UnicodeString(PWideChar(@Buffer[0])));
    Result.Signature:=Computer+'|'+Result.Family+'|'+Result.Version+'|'+
      Result.Paths.Values['windows_dir']+'|'+Result.Paths.Values['user_profile']+'|'+Result.Paths.Values['app_dir'];
  except Result.Free; raise; end;
end;
{$ELSE}
begin Result:=TExecutionContext.Create; Result.Family:='Mac'; Result.Paths.Values['app_dir']:=DistributionDirectory; end;
{$ENDIF}

function Literal(const Value, Terminal: string): string;
var I: Integer;
begin
  for I:=1 to Length(Value) do if Ord(Value[I])<32 then raise Exception.Create('Parametro con caratteri di controllo.');
  if Terminal='cmd' then begin
    if (Pos('"',Value)>0) or (Pos('%',Value)>0) then
      raise Exception.Create('Parametro CMD con virgolette o percentuale: usare PowerShell o modificare esplicitamente il comando.');
    Result:='"'+Value+'"';
  end else if Terminal='powershell' then Result:=''''+StringReplace(Value,'''','''''',[rfReplaceAll])+''''
  else raise Exception.Create('Interprete non supportato per la risoluzione.');
end;
function ResolveText(const Value, Terminal: string; Values: TJSONObject; QuoteValues: Boolean): string;
var I,N: Integer; Name,S: string; V: TJSONData; Quote: Char;
begin
  Result:=''; I:=1; Quote:=#0;
  while I<=Length(Value) do begin
    if FMPlaceholderAt(Value,I,Name,N) then begin
      if QuoteValues and (Quote<>#0) then raise Exception.Create('Collocare i segnaposto fuori dalle virgolette: FM applica il quoting.');
      V:=Values.Find(Name);
      if V=nil then Result:=Result+Copy(Value,I,N)
      else begin
        if V.JSONType<>jtString then raise Exception.Create('Valore parametro non testuale: '+Name);
        S:=V.AsString; if QuoteValues then S:=Literal(S,Terminal); Result:=Result+S;
      end;
      Inc(I,N); Continue;
    end;
    if QuoteValues then begin
      if ((Terminal='cmd') and (Value[I]='^')) or ((Terminal='powershell') and (Value[I]='`') and (Quote<>'''')) then begin
        Result:=Result+Value[I]; Inc(I); if I<=Length(Value) then begin Result:=Result+Value[I]; Inc(I); end; Continue;
      end;
      if (Value[I]='"') or ((Terminal='powershell') and (Value[I]='''')) then begin
        if Quote=#0 then Quote:=Value[I] else if Quote=Value[I] then Quote:=#0;
      end;
    end;
    Result:=Result+Value[I]; Inc(I);
  end;
end;
procedure AdaptDefinition(Card: TJSONObject; Context: TExecutionContext);
var A: TJSONArray; P,Values: TJSONObject; I: Integer; Name,S,Terminal: string;
begin
  if (Card.Get('os_family','')<>Context.Family) or (Context.Family<>'Windows') then Exit;
  if Card.Find('parameters')=nil then Exit;
  A:=TJSONArray(Card.Find('parameters')); if A.Count=0 then Exit;
  Values:=TJSONObject.Create;
  try
    Terminal:=Card.Get('terminal','');
    for I:=0 to A.Count-1 do begin
      P:=TJSONObject(A[I]); Name:=P.Get('name',''); S:='';
      if Name='user_profile' then Continue;
      if Name<>'user_profile' then S:=Context.Paths.Values[Name];
      if (S='') and not P.Get('required',True) then S:=P.Get('default','');
      if (S<>'') or not P.Get('required',True) then begin
        try Literal(S,Terminal); except Continue; end;
        Values.Add(Name,S);
      end;
    end;
    Terminal:=Card.Get('terminal','');
    S:=ResolveText(Card.Get('current_command',''),Terminal,Values);
    Card.Strings['current_command']:=S;
    Put(Card,'parameter_values',Values.Clone); Put(Card,'resolved_command',TJSONString.Create(S));
    Put(Card,'adaptation_context',TJSONString.Create(Context.Signature));
  finally Values.Free; end;
end;
function IsPathParameter(const Name: string): Boolean;
begin Result:=(Name='system_drive') or (Name='windows_dir') or (Name='system_dir') or
  (Name='user_profile') or (Name='temp_dir') or (Name='app_dir'); end;
function ParameterNeedsInput(Definition, Values: TJSONObject): Boolean;
var V: TJSONData; Name: string;
begin
  Name:=Definition.Get('name',''); V:=Values.Find(Name);
  if (V=nil) or (V.JSONType<>jtString) then Exit(True);
  if Trim(V.AsString)='' then Exit(Definition.Get('required',True));
  Result:=IsPathParameter(Name) and ((Copy(V.AsString,1,2)='\\') or not DirectoryExistsUTF8(V.AsString));
end;
function ProbePath(const Path,Terminal: string; Context: TExecutionContext): string;
var Prefix: string;
begin
  Result:=Path;
  if (Terminal<>'powershell') or not Context.PowerShellNative64 then Exit;
  Prefix:=IncludeTrailingPathDelimiter(Context.Paths.Values['windows_dir'])+'System32';
  if CompareText(Path,Prefix)=0 then Result:=IncludeTrailingPathDelimiter(Context.Paths.Values['windows_dir'])+'Sysnative'
  else if CompareText(Copy(Path,1,Length(Prefix)+1),Prefix+'\')=0 then
    Result:=IncludeTrailingPathDelimiter(Context.Paths.Values['windows_dir'])+'Sysnative\'+Copy(Path,Length(Prefix)+2,Length(Path));
end;
procedure CheckExecution(Card: TJSONObject; const JobFamily, JobVersion: string;
  Context: TExecutionContext; Blocks, Confirmations: TStrings);
const NativePrerequisiteParameters: array[0..4] of string =
  ('system_drive','windows_dir','system_dir','temp_dir','app_dir');
var Reason,Terminal,Command,Name,S,Kind: string; A: TJSONArray; Values,P: TJSONObject;
  V: TJSONData; I,Sep: Integer; Declared: TStringList;
begin
  if Context.Family<>'Windows' then begin Blocks.Add('Esecuzione macOS non approvata: M00b non implementata.'); Exit; end;
  if (Card.Find('os_versions')=nil) or (Card.Find('risk')=nil) or (Card.Find('parameters')=nil) or
    (Card.Find('prerequisites')=nil) or (Card.Get('os_family','')<>'Windows') then begin
    Blocks.Add('Card Mac/DEMO o priva dei metadati di esecuzione. Importare una voce Windows valida.'); Exit;
  end;
  try ValidateCommandDefinition(Card);
  except on E: Exception do begin Blocks.Add('Metadati non validi: '+E.Message); Exit; end; end;
  if not CatalogCompatible(Card,JobFamily,JobVersion,Reason) then Blocks.Add('Lavorazione: '+Reason);
  if (Context.Version='') or not CatalogCompatible(Card,Context.Family,Context.Version,Reason) then
    Blocks.Add('Sistema effettivo non compatibile o non rilevato: '+Context.Version+' '+Reason);
  Terminal:=Card.Get('terminal',''); S:='';
  if Terminal='cmd' then S:=Context.CmdPath else if Terminal='powershell' then S:=Context.PowerShellPath
  else Blocks.Add('Interprete non supportato su Windows.');
  if (S='') or not FileExistsUTF8(S) then Blocks.Add('Interprete non disponibile: '+Terminal);
  Command:=Card.Get('current_command','');
  if Trim(Command)='' then Blocks.Add('Comando vuoto.');
  if (Pos(#0,Command)>0) or ((Terminal='cmd') and (Length(Command)>65536)) or
    (Length(Command)>1048576) then Blocks.Add('Comando non valido o oltre i limiti di persistenza (CMD 64 KiB, PowerShell 1 MiB).');
  Declared:=TStringList.Create;
  try
    A:=TJSONArray(Card.Find('parameters')); for I:=0 to A.Count-1 do Declared.Add(TJSONObject(A[I]).Get('name',''));
    try ValidateFMTemplate(Command,Declared); except on E: Exception do Blocks.Add(E.Message); end;
    if HasFMPlaceholder(Command) then Blocks.Add('Parametri non risolti nel comando.');
  finally Declared.Free; end;
  Values:=ParameterValues(Card);
  try
    A:=TJSONArray(Card.Find('parameters'));
    for I:=0 to A.Count-1 do begin
      P:=TJSONObject(A[I]); Name:=P.Get('name',''); V:=Values.Find(Name);
      if (V=nil) or (V.JSONType<>jtString) or ((Trim(V.AsString)='') and P.Get('required',True)) then begin
        if P.Get('required',True) then Blocks.Add('Parametro obbligatorio da inserire/verificare: '+Name); Continue;
      end;
      S:=V.AsString;
      if (S='') and not P.Get('required',True) then Continue;
      try Literal(S,Terminal);
      except on E: Exception do Blocks.Add('Parametro non valido '+Name+': '+E.Message); end;
      if IsPathParameter(Name) then begin
        if Copy(S,1,2)='\\' then Blocks.Add(UTF8String('Parametro UNC non verificato in modalità offline: ')+Name)
        else if not DirectoryExistsUTF8(ProbePath(S,Terminal,Context)) then Blocks.Add('Directory parametro non disponibile: '+Name+' = '+S);
      end;
    end;
    // Copia transitoria: i prerequisiti possono usare parametri assenti dal comando
    // e da parameters[], anche nelle card M05 già salvate. Non riscrivere la card
    // né sostituire valori espliciti; user_profile resta una scelta del tecnico.
    for I:=0 to High(NativePrerequisiteParameters) do begin
      Name:=NativePrerequisiteParameters[I]; S:=Context.Paths.Values[Name];
      if (Values.Find(Name)=nil) and (S<>'') then Values.Add(Name,S);
    end;
    A:=TJSONArray(Card.Find('prerequisites'));
    for I:=0 to A.Count-1 do begin
      S:=ResolveText(A[I].AsString,Terminal,Values,False);
      if S='interpreter' then Continue; // Verificato sopra, non presunto.
      if HasFMPlaceholder(S) then begin
        Blocks.Add('Parametro non risolto nel prerequisito: '+S); Continue;
      end;
      Sep:=Pos(':',S); Kind:=Copy(S,1,Sep-1);
      if (Kind='file') or (Kind='directory') then begin
        S:=Copy(S,Sep+1,Length(S));
        if (Copy(S,1,2)='\\') or ((Kind='file') and not FileExistsUTF8(ProbePath(S,Terminal,Context))) or
          ((Kind='directory') and not DirectoryExistsUTF8(ProbePath(S,Terminal,Context))) then Blocks.Add('Prerequisito non soddisfatto: '+Kind+':'+S);
      end else Confirmations.Add('Prerequisito NON verificato automaticamente: '+S);
    end;
  finally Values.Free; end;
  if Card.Get('requires_admin',False) and (Context.Major<6) and not Context.IsAdmin then
    Blocks.Add('Su XP serve un account amministrativo già autorizzato; UAC non disponibile. FM non raccoglie credenziali.');
  if CatalogRisk(Card) then Confirmations.Add('Operazione a rischio: confermare il comando effettivo.');
  if Command<>Card.Get('resolved_command',Card.Get('original_command','')) then
    Confirmations.Add('Testo modificato dal tecnico: il rischio del catalogo non è più sufficiente. Confermare il testo.');
  if Card.Get('requires_internet',False) then Confirmations.Add('Richiede Internet: connettività NON verificata da FM.');
  if (Card.Get('adaptation_context','')<>'') and (Card.Get('adaptation_context','')<>Context.Signature) then
    Confirmations.Add('Contesto macchina/profilo/percorso cambiato. I percorsi salvati NON sono aggiornati: verificarli nel comando effettivo.');
  if JobVersion<>Context.Version then Confirmations.Add(UTF8String('OS lavorazione ')+JobVersion+', sistema corrente '+Context.Version+UTF8String(': il comando agirà sulla macchina corrente.'));
  if (Terminal='cmd') and ((Pos(#10,Command)>0) or (Pos(#13,Command)>0)) then
    Confirmations.Add('Multilinea CMD: sintassi batch (variabili FOR con %%); codifica della sola nuova console impostata esplicitamente.');
end;
function CRLF(const S: string): string;
begin Result:=StringReplace(StringReplace(StringReplace(S,#13#10,#10,[rfReplaceAll]),#13,#10,[rfReplaceAll]),#10,#13#10,[rfReplaceAll]); end;
function UTF16Bytes(const S: string): RawByteString;
var W: UnicodeString;
begin W:=UTF8Decode(S); SetLength(Result,Length(W)*2); if Length(Result)>0 then Move(W[1],Result[1],Length(Result)); end;
function OEMBytes(const S: string; CodePage: Integer): RawByteString;
{$IFDEF MSWINDOWS}
var W: UnicodeString; Count: Integer; UsedDefault: BOOL;
begin
  W:=UTF8Decode(S); UsedDefault:=False;
  Count:=WideCharToMultiByte(CodePage,WC_NO_BEST_FIT_CHARS,PWideChar(W),Length(W),nil,0,nil,@UsedDefault);
  if Count=0 then raise Exception.Create('Conversione OEM fallita.');
  SetLength(Result,Count); UsedDefault:=False;
  if WideCharToMultiByte(CodePage,WC_NO_BEST_FIT_CHARS,PWideChar(W),Length(W),PChar(Result),Count,nil,@UsedDefault)=0 then
    raise Exception.Create('Conversione OEM fallita.');
  if UsedDefault then raise Exception.Create('Multilinea CMD legacy: caratteri non rappresentabili nella codepage OEM. Usare PowerShell disponibile o un comando singolo Unicode.');
end;
{$ELSE}
begin raise Exception.Create('Batch Windows non supportato su questa piattaforma.'); end;
{$ENDIF}
function PrepareLaunch(Card: TJSONObject; Context: TExecutionContext): TLaunchRequest;
var G: TGUID; Body: string;
begin
  Result:=Default(TLaunchRequest); Result.Command:=Card.Get('current_command','');
  Result.WorkingDirectory:=Context.Paths.Values['app_dir'];
  if not DirectoryExistsUTF8(Result.WorkingDirectory) then raise Exception.Create('Directory distribuzione non disponibile.');
  Result.Elevated:=Card.Get('requires_admin',False) and (Context.Major>=6);
  if Result.Elevated then Result.Verb:='runas' else Result.Verb:='open';
  if Card.Get('terminal','')='cmd' then begin
    if Copy(Result.WorkingDirectory,1,2)='\\' then raise Exception.Create('CMD: directory UNC non supportata; usare una distribuzione locale.');
    Result.Interpreter:=Context.CmdPath;
    if (Pos(#10,Result.Command)>0) or (Pos(#13,Result.Command)>0) then begin
      if CreateGUID(G)<>0 then raise Exception.Create('ID script non disponibile.');
      Result.ScriptRelative:='Esecuzioni\fm-'+Copy(GUIDToString(G),2,36)+'.cmd';
      if Context.Major>=10 then begin
        Result.Encoding:='UTF-8, console locale 65001';
        Result.ScriptBytes:=UTF8String('@echo off'+#13#10+'@chcp 65001 >nul'+#13#10+
          '@if errorlevel 1 (echo Ferrum Machina: codepage non disponibile & exit /b 1)'+#13#10+CRLF(Result.Command)+#13#10);
      end else begin
        Result.Encoding:='OEM '+IntToStr(Context.OEMCodePage);
        Body:='@echo off'+#13#10+'@chcp '+IntToStr(Context.OEMCodePage)+' >nul'+#13#10+
          '@if errorlevel 1 (echo Ferrum Machina: codepage non disponibile & exit /b 1)'+#13#10+CRLF(Result.Command)+#13#10;
        Result.ScriptBytes:=OEMBytes(Body,Context.OEMCodePage);
      end;
      if Pos('%',Result.WorkingDirectory)>0 then raise Exception.Create('CMD batch: percentuale nel percorso di distribuzione non supportata.');
      Result.Parameters:='/D /V:OFF /S /K ""'+IncludeTrailingPathDelimiter(Result.WorkingDirectory)+Result.ScriptRelative+'""';
    end else begin
      Result.Encoding:='UTF-16 command line';
      Result.Parameters:='/D /V:OFF /S /K "'+Result.Command+'"';
      if Length(UTF8Decode(Result.Parameters))>8000 then raise Exception.Create('Comando singolo CMD troppo lungo.');
    end;
  end else if Card.Get('terminal','')='powershell' then begin
    Result.Interpreter:=Context.PowerShellPath; Result.Encoding:='UTF-16LE Base64';
    Result.Parameters:='-NoLogo -NoProfile -NoExit -EncodedCommand '+EncodeStringBase64(UTF16Bytes(Result.Command));
    if Length(Result.Parameters)>30000 then begin
      if CreateGUID(G)<>0 then raise Exception.Create('ID script non disponibile.');
      Result.ScriptRelative:='EsecuzioniPS\fm-'+LowerCase(Copy(GUIDToString(G),2,36))+'\comando.ps1';
      Result.Encoding:='UTF-8 BOM, file protetto'; Result.ScriptBytes:=#$EF#$BB#$BF+UTF8String(Result.Command);
      Result.Parameters:='-NoLogo -NoProfile -NoExit -File "'+IncludeTrailingPathDelimiter(Result.WorkingDirectory)+Result.ScriptRelative+'"';
    end;
  end else raise Exception.Create('Interprete non supportato.');
end;
procedure WriteLaunchScript(const Request: TLaunchRequest);
{$IFDEF MSWINDOWS}
var Dir,Path: string; W: UnicodeString; H: THandle; Written,Attr: DWORD;
begin
  if Request.ScriptRelative='' then Exit;
  if LowerCase(ExtractFileExt(Request.ScriptRelative))='.ps1' then raise Exception.Create('Script PowerShell: usare l’avvio protetto con gestione della durata.');
  Dir:=IncludeTrailingPathDelimiter(Request.WorkingDirectory)+'Esecuzioni';
  W:=UTF8Decode(Dir); Attr:=GetFileAttributesW(PWideChar(W));
  if (Attr<>INVALID_FILE_ATTRIBUTES) and ((Attr and FILE_ATTRIBUTE_REPARSE_POINT)<>0) then
    raise Exception.Create('Directory Esecuzioni collegata altrove: avvio bloccato.');
  if not ForceDirectoriesUTF8(Dir) then raise Exception.Create('Impossibile creare Esecuzioni nella distribuzione.');
  Path:=IncludeTrailingPathDelimiter(Request.WorkingDirectory)+Request.ScriptRelative; W:=UTF8Decode(Path);
  H:=CreateFileW(PWideChar(W),GENERIC_WRITE,0,nil,CREATE_NEW,FILE_ATTRIBUTE_NORMAL,0);
  if H=INVALID_HANDLE_VALUE then raise Exception.Create('Creazione script fallita: '+SysErrorMessage(GetLastError));
  try
    if not WriteFile(H,Request.ScriptBytes[1],Length(Request.ScriptBytes),Written,nil) or
      (Written<>DWORD(Length(Request.ScriptBytes))) or not FlushFileBuffers(H) then
      raise Exception.Create('Scrittura script incompleta: '+Path);
  finally CloseHandle(H); end;
end;
{$ELSE}
begin raise Exception.Create('Esecuzione macOS non implementata.'); end;
{$ENDIF}
{$IFDEF MSWINDOWS}
// Sysnative esiste solo nella vista del file system di un processo a 32 bit. Con runas la richiesta
// passa al servizio AppInfo (64 bit), che non la risolve: ShellExecuteExW fallisce con errore 3.
// Per l'avvio elevato si passa System32: AppInfo crea il processo nella vista a 64 bit, quindi
// avvia l'interprete nativo; il reindirizzamento WOW64 non viene toccato.
function ElevatedNativePath(const Exe: UnicodeString): UnicodeString;
var P: Integer;
begin
  Result:=Exe; P:=Pos('\SYSNATIVE\',UpperCase(Exe));
  if P>0 then Result:=Copy(Exe,1,P)+'System32\'+Copy(Exe,P+11,Length(Exe));
end;
{$ENDIF}
function NativeLaunch(const Request: TLaunchRequest; Owner: PtrUInt): TLaunchResult;
{$IFDEF MSWINDOWS}
var Exe,Params,Dir,Verb: UnicodeString; Code: PtrInt; Err: DWORD; Info: SHELLEXECUTEINFOW;
begin
  Result:=Default(TLaunchResult); Exe:=UTF8Decode(Request.Interpreter); Params:=UTF8Decode(Request.Parameters);
  Dir:=UTF8Decode(Request.WorkingDirectory); Verb:=UTF8Decode(Request.Verb);
  Result.Detail:='Richiesta accettata dalla shell; completamento e risultato del comando NON verificati.';
  if Request.Elevated or (LowerCase(ExtractFileExt(Request.ScriptRelative))='.ps1') then begin
    FillChar(Info,SizeOf(Info),0); Info.cbSize:=SizeOf(Info); Info.Wnd:=HWND(Owner);
    Info.fMask:=SEE_MASK_FLAG_NO_UI;
    if LowerCase(ExtractFileExt(Request.ScriptRelative))='.ps1' then Info.fMask:=Info.fMask or SEE_MASK_NOCLOSEPROCESS or $00000100; // SEE_MASK_NOASYNC (XP+).
    Info.lpVerb:=PWideChar(Verb); Info.lpFile:=PWideChar(Exe);
    Info.lpParameters:=PWideChar(Params); Info.lpDirectory:=PWideChar(Dir); Info.nShow:=SW_SHOWNORMAL;
    if Request.Elevated then begin Exe:=ElevatedNativePath(Exe); Info.lpFile:=PWideChar(Exe); end;
    // ExW solo per runas: GetLastError distingue ERROR_CANCELLED dal rifiuto generico.
    if not ShellExecuteExW(@Info) then begin
      Err:=GetLastError;
      if Err=ERROR_CANCELLED then Result.Detail:='Elevazione rifiutata dal tecnico (1223).'
      else Result.Detail:='Avvio ShellExecuteExW fallito: '+IntToStr(Err)+' '+SysErrorMessage(Err);
      Exit;
    end;
    Result.ProcessHandle:=PtrUInt(Info.hProcess);
  end else begin
    Code:=PtrInt(ShellExecuteW(HWND(Owner),PWideChar(Verb),PWideChar(Exe),PWideChar(Params),PWideChar(Dir),SW_SHOWNORMAL));
    if Code<=32 then begin Result.Detail:='ShellExecuteW/open: errore shell '+IntToStr(Code); Exit; end;
  end;
  Result.Accepted:=True;
end;
{$ELSE}
begin Result.Accepted:=False; Result.Detail:='Esecuzione macOS non approvata.'; end;
{$ENDIF}
function DispatchLaunch(const Request: TLaunchRequest; Owner: PtrUInt; Launcher: TLaunchFunction): TLaunchResult;
begin if Assigned(Launcher) then Result:=Launcher(Request,Owner) else Result:=NativeLaunch(Request,Owner); end;
function LaunchPreparedCommand(const Request: TLaunchRequest; Owner: PtrUInt; Launcher: TLaunchFunction): TLaunchResult;
var Script: TProtectedScript;
begin
  if LowerCase(ExtractFileExt(Request.ScriptRelative))<>'.ps1' then begin
    WriteLaunchScript(Request); Exit(DispatchLaunch(Request,Owner,Launcher));
  end;
  Script:=TProtectedScript.Create(Request.WorkingDirectory,Request.ScriptRelative,Request.ScriptBytes);
  try
    Script.Verify(Request.ScriptBytes); Result:=DispatchLaunch(Request,Owner,Launcher);
    if Result.Accepted then begin
      Script.TrackProcess(Result.ProcessHandle); Script:=nil;
      if Result.ProcessHandle=0 then Result.Detail:=Result.Detail+' Handle interprete mancante: file trattenuto, chiusura FM bloccata per sicurezza.';
    end else if not Script.DiscardUnused then Result.Detail:=Result.Detail+' File temporaneo residuo da verificare: '+Script.Path;
  finally Script.Free; end;
end;
end.
