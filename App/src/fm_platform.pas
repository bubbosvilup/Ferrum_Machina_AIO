unit fm_platform;

{$mode objfpc}{$H+}{$codepage utf8}

interface

function SystemDirectory: string;
function CurrentUserDirectory: string;
function HarmlessCommand: string;
function WindowsPowerShellPath: string;
function IsWow64Host: Boolean;
function PowerShellAvailable: Boolean;
function OpenHarmlessTerminal(OwnerWindow: PtrUInt = 0): string;

implementation

uses SysUtils, LazUTF8, LazFileUtils, fm_storage
  {$IFDEF MSWINDOWS}, Windows, ShlObj, ShellApi{$ELSE}, Process{$ENDIF};

function SystemDirectory: string;
{$IFDEF MSWINDOWS}
var Buffer: array[0..32767] of WideChar; Count: UINT;
begin
  Count := GetSystemDirectoryW(@Buffer[0], Length(Buffer));
  if (Count = 0) or (Count >= Length(Buffer)) then
    raise Exception.Create('Directory di sistema non rilevata.');
  Result := UTF8Encode(UnicodeString(PWideChar(@Buffer[0])));
end;
{$ELSE}
begin
  Result := '/System'; // Directory di sistema macOS; nessuna selezione di volumi.
end;
{$ENDIF}

function CurrentUserDirectory: string;
{$IFDEF MSWINDOWS}
var Buffer: array[0..MAX_PATH] of WideChar;
begin
  if SHGetFolderPathW(0, CSIDL_PROFILE, 0, 0, @Buffer[0]) <> 0 then
    raise Exception.Create('Directory del profilo corrente non rilevata.');
  Result := UTF8Encode(UnicodeString(PWideChar(@Buffer[0])));
end;
{$ELSE}
begin
  Result := SysToUTF8(GetUserDir);
end;
{$ENDIF}

function HarmlessCommand: string;
begin
  {$IFDEF MSWINDOWS}Result := 'ver';{$ELSE}Result := 'sw_vers';{$ENDIF}
end;

function IsWow64Host: Boolean;
{$IFDEF MSWINDOWS}
type TQuery = function(Process: THandle; var Wow64: BOOL): BOOL; stdcall;
var Query: TQuery; Value: BOOL;
begin
  Result:=False; Query:=TQuery(GetProcAddress(GetModuleHandle('kernel32.dll'),'IsWow64Process'));
  Value:=False; if Assigned(Query) and Query(GetCurrentProcess,Value) then Result:=Value;
end;
{$ELSE}begin Result:=False; end;{$ENDIF}
function WindowsPowerShellPath: string;
{$IFDEF MSWINDOWS}var Buffer: array[0..32767] of WideChar; Count: UINT;{$ENDIF}
begin
  Result := '';
  {$IFDEF MSWINDOWS}
  if IsWow64Host then begin
    Count:=GetWindowsDirectoryW(@Buffer[0],Length(Buffer));
    if (Count=0) or (Count>=Length(Buffer)) then Exit;
    Result:=IncludeTrailingPathDelimiter(UTF8Encode(UnicodeString(PWideChar(@Buffer[0]))))+'Sysnative\WindowsPowerShell\v1.0\powershell.exe';
  end else Result := IncludeTrailingPathDelimiter(SystemDirectory) + 'WindowsPowerShell\v1.0\powershell.exe';
  if not FileExistsUTF8(Result) then Result := '';
  {$ENDIF}
end;

function PowerShellAvailable: Boolean;
begin
  // Prerequisito minimo: interprete presente. Le policy possono ancora impedirne l'avvio.
  Result := WindowsPowerShellPath <> '';
end;

function OpenHarmlessTerminal(OwnerWindow: PtrUInt): string;
{$IFDEF MSWINDOWS}
var Interpreter, Parameters, WorkingDir: UnicodeString;
  ShellCode: PtrInt;
begin
  Interpreter := UTF8Decode(IncludeTrailingPathDelimiter(SystemDirectory) + 'cmd.exe');
  if not FileExistsUTF8(UTF8Encode(Interpreter)) then
    raise Exception.Create('Interprete CMD non trovato: ' + UTF8Encode(Interpreter));
  Parameters := '/D /K "echo FERRUM MACHINA TEST OK & ver"';
  WorkingDir := UTF8Decode(DistributionDirectory);
  if not DirectoryExistsUTF8(UTF8Encode(WorkingDir)) then
    raise Exception.Create('Directory di lavoro inesistente: ' + UTF8Encode(WorkingDir));
  // Verbo open: nessuna elevazione; FM non configura handle/pipe o cattura output.
  ShellCode := PtrInt(ShellExecuteW(HWND(OwnerWindow), 'open', PWideChar(Interpreter),
    PWideChar(Parameters), PWideChar(WorkingDir), SW_SHOWNORMAL));
  if ShellCode <= 32 then
    raise Exception.Create('ShellExecuteW(open) fallita, codice shell=' +
      IntToStr(ShellCode) + '; interprete=' + UTF8Encode(Interpreter) +
      '; parametri=' + UTF8Encode(Parameters) + '; directory=' + UTF8Encode(WorkingDir));
  // Il valore restituito non è un handle di processo: non va chiuso.
  Result := 'ShellExecuteW(open), codice shell=' + IntToStr(ShellCode) +
    '; interprete=' + UTF8Encode(Interpreter) + '; parametri=' +
    UTF8Encode(Parameters) + '; directory=' + UTF8Encode(WorkingDir);
end;
{$ELSE}
var Launch: TProcess; ScriptPath: string;
begin
  // Contenuto fisso: nessun comando o percorso fornito dall’utente interpolato.
  ScriptPath := DistributionDirectory + 'fm-m00.command';
  WriteAtomicUTF8(ScriptPath, '#!/bin/sh' + #10 + '/usr/bin/sw_vers' + #10 +
    'printf "\nPremere Invio per chiudere..."' + #10 + 'read risposta' + #10);
  Launch := TProcess.Create(nil);
  try
    Launch.Executable := '/bin/chmod';
    Launch.Parameters.Add('u+x');
    Launch.Parameters.Add(ScriptPath);
    Launch.Options := [poWaitOnExit];
    Launch.Execute;
    if Launch.ExitStatus <> 0 then raise Exception.Create('Preparazione script fallita.');
    Launch.Parameters.Clear;
    Launch.Options := [];
    Launch.Executable := '/usr/bin/open';
    Launch.Parameters.Add('-a');
    Launch.Parameters.Add('Terminal');
    Launch.Parameters.Add(ScriptPath);
    Launch.Execute;
    Result := 'Richiesta di apertura Terminal inoltrata; esito del comando non acquisito.';
  finally
    Launch.Free;
  end;
end;
{$ENDIF}

end.
