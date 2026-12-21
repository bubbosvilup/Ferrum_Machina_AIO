unit fm_script_files;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes, SysUtils {$IFDEF MSWINDOWS}, Windows{$ENDIF};
type
  TProtectedScript = class
  private
    FPath,FDirectory: string;
    FFile,FProcess: PtrUInt;
    FParents: array of PtrUInt;
    FCreated,FDirectoryCreated,FSafeToDelete: Boolean;
    {$IFDEF MSWINDOWS}FIdentity: BY_HANDLE_FILE_INFORMATION;{$ENDIF}
    procedure LockDirectory(const Path: string);
    function DeleteOwnedFile: Boolean;
  public
    constructor Create(const BaseDirectory, RelativePath: string; const Content: RawByteString);
    destructor Destroy; override;
    procedure Verify(const Content: RawByteString);
    procedure TrackProcess(ProcessHandle: PtrUInt);
    function DiscardUnused: Boolean;
    property Path: string read FPath;
  end;
function ProtectedScriptVolume(const FileSystem: string; Flags,DriveKind: Cardinal): Boolean;
function PollProtectedScripts: string;
function ProtectedScriptsActive: Boolean;
implementation
uses LazUTF8, LazFileUtils;
var Active: TList;
const OpenReparsePoint=$00200000; DeleteAccess=$00010000; ReadControlAccess=$00020000;
function ProtectedScriptVolume(const FileSystem: string; Flags,DriveKind: Cardinal): Boolean;
begin Result:=(CompareText(FileSystem,'NTFS')=0) and ((Flags and $8)<>0) and (DriveKind in [2,3]); end;
{$IFDEF MSWINDOWS}
procedure WinCheck(Value: Boolean; const What: string);
begin if not Value then raise Exception.Create(What+': '+SysErrorMessage(GetLastError)); end;
function PrivateDescriptor(ProtectWrite: Boolean=False): Pointer;
type
  TSidString = function(Sid: Pointer; out Text: PWideChar): BOOL; stdcall;
  TDescriptor = function(Text: PWideChar; Revision: DWORD; out SD: Pointer; Size: PDWORD): BOOL; stdcall;
var Token: THandle; Needed: DWORD; Buffer: Pointer; SidText: PWideChar;
  SidProc: TSidString; SDProc: TDescriptor; SDDL: UnicodeString;
begin
  Result:=nil; SidText:=nil; Buffer:=nil;
  SidProc:=TSidString(GetProcAddress(GetModuleHandle('advapi32.dll'),'ConvertSidToStringSidW'));
  SDProc:=TDescriptor(GetProcAddress(GetModuleHandle('advapi32.dll'),'ConvertStringSecurityDescriptorToSecurityDescriptorW'));
  if not Assigned(SidProc) or not Assigned(SDProc) then raise Exception.Create('ACL private non disponibili: script bloccato.');
  WinCheck(OpenProcessToken(GetCurrentProcess,TOKEN_QUERY,Token),'Token corrente non disponibile');
  try
    Needed:=0; GetTokenInformation(Token,TokenUser,nil,0,Needed); GetMem(Buffer,Needed);
    WinCheck(GetTokenInformation(Token,TokenUser,Buffer,Needed,Needed),'SID corrente non disponibile');
    WinCheck(SidProc(PSIDANDATTRIBUTES(Buffer)^.Sid,SidText),'Conversione SID');
    if ProtectWrite then SDDL:='D:P(D;;WDWO;;;OW)(D;;0x000d0156;;;'+UnicodeString(SidText)+')(A;;FRFX;;;'+UnicodeString(SidText)+')(A;;FA;;;SY)(A;;FA;;;BA)'
    else SDDL:='D:P(A;;FA;;;SY)(A;;FA;;;BA)(A;;FA;;;'+UnicodeString(SidText)+')';
    WinCheck(SDProc(PWideChar(SDDL),1,Result,nil),'ACL script non disponibile');
  finally if Buffer<>nil then FreeMem(Buffer); if SidText<>nil then LocalFree(HLOCAL(SidText)); CloseHandle(Token); end;
end;
{$ENDIF}
procedure TProtectedScript.LockDirectory(const Path: string);
{$IFDEF MSWINDOWS}
var H: THandle; Info: BY_HANDLE_FILE_INFORMATION; W: UnicodeString;
begin
  W:=UTF8Decode(Path);
  H:=CreateFileW(PWideChar(W),FILE_READ_ATTRIBUTES,FILE_SHARE_READ,nil,OPEN_EXISTING,
    FILE_FLAG_BACKUP_SEMANTICS or OpenReparsePoint,0);
  WinCheck(H<>INVALID_HANDLE_VALUE,'Directory non bloccabile: '+Path);
  try
    WinCheck(GetFileInformationByHandle(H,Info),'Identificazione directory');
    if ((Info.dwFileAttributes and FILE_ATTRIBUTE_REPARSE_POINT)<>0) or ((Info.dwFileAttributes and FILE_ATTRIBUTE_DIRECTORY)=0) then
      raise Exception.Create('Percorso reparse/non directory: script bloccato.');
    SetLength(FParents,Length(FParents)+1); FParents[High(FParents)]:=PtrUInt(H); H:=INVALID_HANDLE_VALUE;
  finally if H<>INVALID_HANDLE_VALUE then CloseHandle(H); end;
end;
{$ELSE}begin raise Exception.Create('Script protetti Windows non disponibili.'); end;{$ENDIF}
constructor TProtectedScript.Create(const BaseDirectory, RelativePath: string; const Content: RawByteString);
{$IFDEF MSWINDOWS}
var Base,Root,Current,Rest,RunName: string; I,At: Integer; W: UnicodeString;
  FS: array[0..63] of WideChar; MaxPart,Flags,Written: DWORD; SD,ReadSD: Pointer; SA: SECURITY_ATTRIBUTES;
  ControlHandle,DirectoryControl,ReadHandle: THandle; Version: OSVERSIONINFOW;
  FileRestored,DirectoryRestored: Boolean;
begin
  inherited Create; FFile:=PtrUInt(INVALID_HANDLE_VALUE); FSafeToDelete:=True;
  Base:=ExcludeTrailingPathDelimiter(BaseDirectory);
  if (Length(Base)<3) or (Base[2]<>':') or not (Base[3] in ['\','/']) or (Pos('"',Base)>0) then
    raise Exception.Create('Script PowerShell: serve una distribuzione locale con percorso assoluto.');
  if CompareText(Base,ExcludeTrailingPathDelimiter(ExpandFileNameUTF8(Base)))<>0 then raise Exception.Create('Percorso distribuzione non canonico.');
  FillChar(Version,SizeOf(Version),0); Version.dwOSVersionInfoSize:=SizeOf(Version);
  if not GetVersionExW(Version) or (Version.dwMajorVersion<6) then
    raise Exception.Create('Script PowerShell su file: protezione OWNER RIGHTS richiede Windows Vista o successivo. Su XP usare comandi brevi.');
  RunName:=ExtractFileName(ExtractFileDir(RelativePath));
  if (Length(RunName)<>39) or (Copy(RunName,1,3)<>'fm-') or
    (RelativePath<>'EsecuzioniPS\'+RunName+'\comando.ps1') then raise Exception.Create('Nome script temporaneo non valido.');
  for I:=4 to Length(RunName) do if not (RunName[I] in ['0'..'9','a'..'f','-']) then raise Exception.Create('ID script non valido.');
  Root:=Copy(Base,1,3); W:=UTF8Decode(Root); Flags:=0; MaxPart:=0;
  WinCheck(GetVolumeInformationW(PWideChar(W),nil,0,nil,@MaxPart,@Flags,@FS[0],Length(FS)),'Filesystem non rilevato');
  if not ProtectedScriptVolume(UTF8Encode(UnicodeString(PWideChar(@FS[0]))),Flags,GetDriveTypeW(PWideChar(W))) then
    raise Exception.Create('Script PowerShell su file: serve un volume locale NTFS con ACL. FAT32/exFAT e percorsi remoti non offrono la protezione richiesta. '+
      'Da chiavetta exFAT/FAT32 avviare FM con FM_Avvia.cmd: usa una copia di lavoro sul disco locale.');
  // Bloccare ogni componente impedisce sostituzioni del percorso tramite rename/junction.
  Current:=Root; LockDirectory(Current); Rest:=Copy(Base,4,Length(Base));
  while Rest<>'' do begin
    At:=Pos('\',Rest); if At=0 then At:=Length(Rest)+1;
    Current:=IncludeTrailingPathDelimiter(Current)+Copy(Rest,1,At-1); LockDirectory(Current); Delete(Rest,1,At);
  end;
  SD:=PrivateDescriptor;
  try
    FillChar(SA,SizeOf(SA),0); SA.nLength:=SizeOf(SA); SA.lpSecurityDescriptor:=SD;
    Current:=Base+'\EsecuzioniPS'; W:=UTF8Decode(Current);
    if not CreateDirectoryW(PWideChar(W),@SA) then WinCheck(GetLastError=ERROR_ALREADY_EXISTS,'Creazione directory script');
    LockDirectory(Current);
    FDirectory:=Current+'\'+RunName; W:=UTF8Decode(FDirectory);
    WinCheck(CreateDirectoryW(PWideChar(W),@SA),'Creazione directory univoca'); FDirectoryCreated:=True; LockDirectory(FDirectory);
    FPath:=FDirectory+'\comando.ps1'; W:=UTF8Decode(FPath);
    FFile:=PtrUInt(CreateFileW(PWideChar(W),GENERIC_READ or GENERIC_WRITE or ReadControlAccess or WRITE_DAC,FILE_SHARE_READ,@SA,CREATE_NEW,FILE_ATTRIBUTE_NORMAL,0));
    WinCheck(THandle(FFile)<>INVALID_HANDLE_VALUE,'Creazione file script'); FCreated:=True;
    WinCheck(GetFileInformationByHandle(THandle(FFile),FIdentity),'Identificazione script'); Written:=0;
    if Length(Content)=0 then raise Exception.Create('Script vuoto');
    WinCheck(WriteFile(THandle(FFile),Content[1],Length(Content),Written,nil) and (Written=DWORD(Length(Content))) and FlushFileBuffers(THandle(FFile)),'Scrittura script incompleta');
    // Passaggio a un handle di sola lettura compatibile anche con FileShare.Read.
    // Nel breve intervallo senza handle dati la DACL nega scrittura/delete/WRITE_DAC,
    // inclusi i diritti impliciti dell'owner. Gli antenati restano sempre bloccati.
    ControlHandle:=CreateFileW(PWideChar(W),ReadControlAccess or WRITE_DAC,FILE_SHARE_READ or FILE_SHARE_WRITE,nil,OPEN_EXISTING,0,0);
    WinCheck(ControlHandle<>INVALID_HANDLE_VALUE,'Controllo ACL script'); ReadSD:=nil; DirectoryControl:=INVALID_HANDLE_VALUE;
    try
      DirectoryControl:=CreateFileW(PWideChar(UTF8Decode(FDirectory)),ReadControlAccess or WRITE_DAC,FILE_SHARE_READ or FILE_SHARE_WRITE,nil,OPEN_EXISTING,FILE_FLAG_BACKUP_SEMANTICS,0);
      WinCheck(DirectoryControl<>INVALID_HANDLE_VALUE,'Controllo ACL directory script');
      ReadSD:=PrivateDescriptor(True);
      WinCheck(SetKernelObjectSecurity(DirectoryControl,DACL_SECURITY_INFORMATION or $80000000,ReadSD),'Protezione directory durante transizione');
      WinCheck(SetKernelObjectSecurity(ControlHandle,DACL_SECURITY_INFORMATION or $80000000,ReadSD),'Protezione transizione script');
      CloseHandle(THandle(FFile)); FFile:=PtrUInt(INVALID_HANDLE_VALUE);
      ReadHandle:=CreateFileW(PWideChar(W),GENERIC_READ,FILE_SHARE_READ,nil,OPEN_EXISTING,0,0);
      WinCheck(ReadHandle<>INVALID_HANDLE_VALUE,'Blocco lettura script'); FFile:=PtrUInt(ReadHandle);
    finally
      if ReadSD<>nil then begin
        FileRestored:=SetKernelObjectSecurity(ControlHandle,DACL_SECURITY_INFORMATION or $80000000,SD);
        DirectoryRestored:=SetKernelObjectSecurity(DirectoryControl,DACL_SECURITY_INFORMATION or $80000000,SD);
        if not FileRestored or not DirectoryRestored then begin
          CloseHandle(ControlHandle); if DirectoryControl<>INVALID_HANDLE_VALUE then CloseHandle(DirectoryControl);
          LocalFree(HLOCAL(ReadSD)); raise Exception.Create('Impossibile completare protezione ACL: script non avviato.');
        end;
        LocalFree(HLOCAL(ReadSD));
      end;
      if DirectoryControl<>INVALID_HANDLE_VALUE then CloseHandle(DirectoryControl);
      CloseHandle(ControlHandle);
    end;
    Verify(Content);
    // Riservare memoria prima dell'avvio: TrackProcess non deve allocare dopo ShellExecuteEx.
    if Active=nil then Active:=TList.Create;
    if Active.Capacity=Active.Count then Active.Capacity:=Active.Count+1;
  finally LocalFree(HLOCAL(SD)); end;
end;
{$ELSE}begin inherited Create; raise Exception.Create('Esecuzione macOS non approvata.'); end;{$ENDIF}
procedure TProtectedScript.Verify(const Content: RawByteString);
{$IFDEF MSWINDOWS}
var Bytes: RawByteString; ReadCount: DWORD;
begin
  WinCheck(GetFileSize(THandle(FFile),nil)=DWORD(Length(Content)),'Dimensione script non conforme');
  WinCheck(SetFilePointer(THandle(FFile),0,nil,FILE_BEGIN)<>INVALID_SET_FILE_POINTER,'Lettura script');
  SetLength(Bytes,Length(Content)); ReadCount:=0;
  WinCheck(ReadFile(THandle(FFile),Bytes[1],Length(Bytes),ReadCount,nil) and (ReadCount=DWORD(Length(Bytes))),'Verifica script');
  if Bytes<>Content then raise Exception.Create('Script diverso dal testo confermato: avvio bloccato.');
end;
{$ELSE}begin raise Exception.Create('Script Windows non supportato'); end;{$ENDIF}
function TProtectedScript.DeleteOwnedFile: Boolean;
{$IFDEF MSWINDOWS}
type
  TIOStatus = record Status,Information: PtrUInt; end;
  TSetInfo = function(H: THandle; var Status: TIOStatus; Info: Pointer; Size,Kind: ULONG): LongInt; stdcall;
var H: THandle; Info: BY_HANDLE_FILE_INFORMATION; Proc: TSetInfo; Status: TIOStatus; DeleteFlag: Byte; W: UnicodeString;
begin
  Result:=not FCreated; if not FCreated then Exit;
  if THandle(FFile)<>INVALID_HANDLE_VALUE then begin CloseHandle(THandle(FFile)); FFile:=PtrUInt(INVALID_HANDLE_VALUE); end;
  W:=UTF8Decode(FPath);
  H:=CreateFileW(PWideChar(W),DeleteAccess or FILE_READ_ATTRIBUTES,FILE_SHARE_READ or FILE_SHARE_WRITE,nil,OPEN_EXISTING,OpenReparsePoint,0);
  if H=INVALID_HANDLE_VALUE then Exit(False);
  try
    if not GetFileInformationByHandle(H,Info) or (Info.dwVolumeSerialNumber<>FIdentity.dwVolumeSerialNumber) or
      (Info.nFileIndexHigh<>FIdentity.nFileIndexHigh) or (Info.nFileIndexLow<>FIdentity.nFileIndexLow) or
      ((Info.dwFileAttributes and FILE_ATTRIBUTE_REPARSE_POINT)<>0) then Exit(False);
    Proc:=TSetInfo(GetProcAddress(GetModuleHandle('ntdll.dll'),'NtSetInformationFile'));
    if not Assigned(Proc) then Exit(False);
    FillChar(Status,SizeOf(Status),0); DeleteFlag:=1;
    Result:=Proc(H,Status,@DeleteFlag,SizeOf(DeleteFlag),13)=0; // FileDispositionInformation, NT/XP.
  finally CloseHandle(H); end;
end;
{$ELSE}begin Result:=False; end;{$ENDIF}
destructor TProtectedScript.Destroy;
var I: Integer;
begin
  {$IFDEF MSWINDOWS}
  if FSafeToDelete then DeleteOwnedFile;
  if THandle(FFile)<>INVALID_HANDLE_VALUE then CloseHandle(THandle(FFile));
  if FProcess<>0 then CloseHandle(THandle(FProcess));
  for I:=High(FParents) downto 0 do CloseHandle(THandle(FParents[I]));
  if FSafeToDelete and FDirectoryCreated then RemoveDirectoryW(PWideChar(UTF8Decode(FDirectory))); // Solo vuota, mai ricorsivo.
  {$ENDIF}
  inherited Destroy;
end;
procedure TProtectedScript.TrackProcess(ProcessHandle: PtrUInt);
begin
  FProcess:=ProcessHandle; FSafeToDelete:=False;
  if Active=nil then Active:=TList.Create; Active.Add(Self);
end;
function TProtectedScript.DiscardUnused: Boolean;
begin
  if not FSafeToDelete then raise Exception.Create('File ancora usato: eliminazione bloccata.');
  Result:=DeleteOwnedFile; if Result then FCreated:=False;
end;
function PollProtectedScripts: string;
var I: Integer; Script: TProtectedScript;
begin
  Result:=''; if Active=nil then Exit;
  {$IFDEF MSWINDOWS}
  for I:=Active.Count-1 downto 0 do begin
    Script:=TProtectedScript(Active[I]);
    if (Script.FProcess<>0) and (WaitForSingleObject(THandle(Script.FProcess),0)=WAIT_OBJECT_0) then begin
      Script.FSafeToDelete:=True;
      if not Script.DeleteOwnedFile then Result:='File residuo non eliminabile in sicurezza: '+Script.FPath;
      Script.FCreated:=False; Active.Delete(I); Script.Free;
    end;
  end;
  {$ENDIF}
end;
function ProtectedScriptsActive: Boolean;
begin PollProtectedScripts; Result:=(Active<>nil) and (Active.Count>0); end;
finalization
  // Uscita anomala/handle sconosciuto: nessuna eliminazione di file potenzialmente in uso.
  Active.Free;
end.
