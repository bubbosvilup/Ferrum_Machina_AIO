program fm_layout_tests;

{$mode objfpc}{$H+}{$codepage utf8}

uses Interfaces, Forms, Controls, StdCtrls, ExtCtrls, SysUtils, LazFileUtils,
  fm_main, fm_storage;

procedure Check(Condition: Boolean; const Description: string);
begin
  if not Condition then raise Exception.Create(Description);
end;

procedure Run;
var Form: TPrototypeForm; Surface: TScrollBox; Card: TPanel; Log: TMemo;
  Initial: TCardState; Saved: TCardState; SaveButton: TButton;
  I, BaseWidth, BaseHeight, BaseLogTop: Integer; Path: string;
  procedure SaveAndCheck;
  begin
    Check((Card.Left = 480) and (Card.Top = 480), 'Coordinate logiche alterate dal viewport');
    SaveButton.Click;
    Saved := LoadState(Path);
    Check((Saved.X = 480) and (Saved.Y = 480), 'Coordinate cambiate dopo scroll/resize');
    Check((Card.Left = 480) and (Card.Top = 480), 'Coordinate logiche non conservate');
  end;
begin
  Path := DistributionDirectory + 'fm-m00.json';
  Check(not FileExistsUTF8(Path) and not FileExistsUTF8(Path + '.bak'),
    'Usare una nuova cartella dedicata per il test layout');
  Initial.X := 480; Initial.Y := 480; Initial.Note := 'Prova regressione layout UTF-8 città';
  SaveState(Path, Initial);
  Application.CreateForm(TPrototypeForm, Form);
  try
    Form.Show;
    Application.ProcessMessages;
    Form.RestoreCheckpoint;
    Surface := TScrollBox(Form.FindComponent('WorkSurface'));
    Card := TPanel(Form.FindComponent('CommandCard'));
    Log := TMemo(Form.FindComponent('TechnicalLog'));
    Check((Surface <> nil) and (Card <> nil) and (Log <> nil), 'Controlli layout assenti');
    SaveButton := nil;
    for I := 0 to Form.ComponentCount - 1 do
      if (Form.Components[I] is TButton) and
        (TButton(Form.Components[I]).Caption = 'Salva JSON') then
        SaveButton := TButton(Form.Components[I]);
    Check(SaveButton <> nil, 'Pulsante salvataggio assente');
    Form.SetBounds(100, 100, 820, 520);
    Application.ProcessMessages;
    BaseWidth := Surface.Width; BaseHeight := Surface.Height; BaseLogTop := Log.Top;
    Surface.HorzScrollBar.Position := 12;
    Surface.VertScrollBar.Position := 180;
    Check(Surface.VertScrollBar.Position > 0, 'Scrollbar verticale non utilizzabile');
    SaveAndCheck;
    Form.SetBounds(100, 100, 1100, 780);
    Application.ProcessMessages;
    Check((Surface.Width > BaseWidth) and (Surface.Height > BaseHeight), 'Banco non cresce');
    Check(Log.Top > BaseLogTop, 'Log non ancorato in basso');
    SaveAndCheck;
    Form.WindowState := wsMaximized;
    Application.ProcessMessages;
    Check(Surface.AutoScroll, 'AutoScroll disabilitato');
    if Surface.ClientWidth > Card.Left + Card.Width then
      Check(not Surface.HorzScrollBar.IsScrollBarVisible, 'Scrollbar orizzontale superflua');
    if Surface.ClientHeight > Card.Top + Card.Height then
      Check(not Surface.VertScrollBar.IsScrollBarVisible, 'Scrollbar verticale superflua');
    SaveAndCheck;
    Form.WindowState := wsNormal;
    Application.ProcessMessages;
    SaveAndCheck;
    Check((Card.Width = 264) and (Card.Height = 96), 'Card ridimensionata dal layout');
    WriteLn('OK: normale, resize, massimizzata, ripristinata; area centrale e log adattivi.');
    WriteLn('OK: scrollbar, coordinate logiche 480,480, JSON e backup conservati.');
  finally Form.Free; end;
end;

begin
  Application.MainFormOnTaskBar := True;
  Application.Initialize;
  try Run;
  except on E: Exception do begin WriteLn(StdErr, 'ERRORE: ', E.Message); Halt(1); end; end;
end.
