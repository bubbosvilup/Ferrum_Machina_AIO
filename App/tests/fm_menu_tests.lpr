program fm_menu_tests;
{$mode objfpc}{$H+}{$codepage utf8}
uses Interfaces, Forms, Controls, StdCtrls, SysUtils, Types, fm_menu;

procedure Check(Condition: Boolean; const Description: string);
begin
  if not Condition then raise Exception.Create(Description);
end;

procedure Run;
var Form: TMainMenuForm; NewButton, LoadButton, ExitButton: TButton;
  I, BaseWidth, BaseHeight: Integer;
  function Origin(Control: TControl): TPoint;
  begin
    Result := Form.ScreenToClient(Control.ClientToScreen(Point(0, 0)));
  end;
  procedure CheckLayout;
  var N, L, E, P: TPoint; C: TControl; J: Integer;
  begin
    Application.ProcessMessages;
    N := Origin(NewButton); L := Origin(LoadButton); E := Origin(ExitButton);
    Check((NewButton.Width = LoadButton.Width) and
      (NewButton.Height = LoadButton.Height), 'Dimensioni pulsanti diverse');
    Check(Abs(2 * N.X + NewButton.Width - Form.ClientWidth) <= 2,
      'NUOVA non centrata dopo resize');
    Check(N.X = L.X, 'CARICA non allineata');
    Check(N.Y + NewButton.Height < L.Y, 'Pulsanti sovrapposti');
    Check(L.Y + LoadButton.Height + 20 < E.Y, 'Spazio libero insufficiente');
    Check(Form.ClientWidth - E.X - ExitButton.Width = 16, 'EXIT non a destra');
    Check(Form.ClientHeight - E.Y - ExitButton.Height = 12, 'EXIT non in basso');
    for J := 0 to Form.ComponentCount - 1 do
      if Form.Components[J] is TControl then begin
        C := TControl(Form.Components[J]); P := Origin(C);
        Check((P.X >= 0) and (P.Y >= 0) and
          (P.X + C.Width <= Form.ClientWidth) and
          (P.Y + C.Height <= Form.ClientHeight), 'Controllo fuori finestra');
      end;
  end;
begin
  Application.CreateForm(TMainMenuForm, Form);
  try
    NewButton := nil; LoadButton := nil; ExitButton := nil;
    for I := 0 to Form.ComponentCount - 1 do
      if Form.Components[I] is TButton then
        case TButton(Form.Components[I]).Caption of
          'NUOVA': NewButton := TButton(Form.Components[I]);
          'CARICA': LoadButton := TButton(Form.Components[I]);
          'EXIT': ExitButton := TButton(Form.Components[I]);
        end;
    Check((NewButton <> nil) and (LoadButton <> nil) and (ExitButton <> nil),
      'Pulsanti mancanti');
    Check(Form.WindowState = wsNormal, 'Avvio massimizzato');
    Check(Form.ClientHeight > Form.ClientWidth, 'Avvio non verticale');
    Form.Show;
    BaseWidth := Form.Width; BaseHeight := Form.Height;
    CheckLayout;
    Form.SetBounds(Form.Left, Form.Top, 320, 360); CheckLayout;
    Form.SetBounds(Form.Left, Form.Top, 800, 600); CheckLayout;
    Form.WindowState := wsMaximized; CheckLayout;
    Form.WindowState := wsNormal;
    Form.SetBounds(Form.Left, Form.Top, BaseWidth, BaseHeight); CheckLayout;
    WriteLn('OK: avvio verticale normale, resize minimo 320x360, 800x600, massimizzata e ripristinata.');
    WriteLn('OK: centratura, dimensioni uguali, nessuna sovrapposizione/taglio, margini EXIT.');
  finally
    Form.Free;
  end;
end;

begin
  Application.MainFormOnTaskBar := True;
  Application.Initialize;
  try Run; except on E: Exception do begin WriteLn('ERRORE: ', E.Message); Halt(1); end; end;
end.
