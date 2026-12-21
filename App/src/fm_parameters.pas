unit fm_parameters;
{$mode objfpc}{$H+}
interface
uses Classes, SysUtils;
function FMPlaceholderAt(const Text: string; Index: Integer; out Name: string; out Count: Integer): Boolean;
function HasFMPlaceholder(const Text: string): Boolean;
procedure ValidateFMTemplate(const Text: string; Declared: TStrings);
implementation
function IdentifierChar(C: Char): Boolean;
begin Result:=C in ['a'..'z','0'..'9','-','_','.']; end;
function FMPlaceholderAt(const Text: string; Index: Integer; out Name: string; out Count: Integer): Boolean;
var J: Integer;
begin
  Name:=''; Count:=0; Result:=False;
  if Copy(Text,Index,2)<>'{{' then Exit;
  J:=Index+2; while (J<=Length(Text)) and IdentifierChar(Text[J]) do Inc(J);
  Name:=Copy(Text,Index+2,J-Index-2);
  if (Length(Name)=0) or (Length(Name)>120) or (Copy(Text,J,2)<>'}}') then Exit;
  Count:=J+2-Index; Result:=True;
end;
function HasFMPlaceholder(const Text: string): Boolean;
var I,N: Integer; Name: string;
begin
  Result:=False; for I:=1 to Length(Text)-3 do if FMPlaceholderAt(Text,I,Name,N) then Exit(True);
end;
procedure ValidateFMTemplate(const Text: string; Declared: TStrings);
var I,N,J: Integer; Name: string;
begin
  I:=1;
  while I<=Length(Text) do begin
    if FMPlaceholderAt(Text,I,Name,N) then begin
      if Declared.IndexOf(Name)<0 then raise Exception.Create('Parametro non dichiarato: '+Name);
      Inc(I,N); Continue;
    end;
    if Copy(Text,I,2)='{{' then begin
      J:=I+2; while (J<=Length(Text)) and IdentifierChar(Text[J]) do Inc(J);
      Name:=Copy(Text,I+2,J-I-2);
      if (Name<>'') and (Declared.IndexOf(Name)>=0) then raise Exception.Create('Segnaposto parametro non valido: '+Name);
    end;
    Inc(I);
  end;
end;
end.
