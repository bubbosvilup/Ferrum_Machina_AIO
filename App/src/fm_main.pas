unit fm_main;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses Classes, SysUtils, Forms, Controls, Graphics, StdCtrls, ExtCtrls,
  fm_storage;

type
  TPrototypeForm = class(TForm)
  private
    TopBar: TPanel;
    Card: TPanel;
    Surface: TScrollBox;
    Log: TMemo;
    State: TCardState;
    FDragging, CanSave: Boolean;
    OriginX, OriginY: Integer;
    function StatePath: string;
    procedure ReportError(E: Exception);
    procedure Persist;
    procedure DragStart(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure DragMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
    procedure DragEnd(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure SaveClick(Sender: TObject);
    procedure LoadClick(Sender: TObject);
    procedure ExportClick(Sender: TObject);
    procedure CopyClick(Sender: TObject);
    procedure TerminalClick(Sender: TObject);
    procedure Closing(Sender: TObject; var CanClose: Boolean);
    procedure AddButton(const ButtonText: string; X: Integer; Handler: TNotifyEvent);
  public
    constructor Create(AOwner: TComponent); override;
    procedure RestoreCheckpoint;
  end;

var PrototypeForm: TPrototypeForm;

implementation

uses Clipbrd, Dialogs, LazFileUtils, fm_platform;

function TPrototypeForm.StatePath: string;
begin
  Result := DistributionDirectory + 'fm-m00.json';
end;

procedure TPrototypeForm.AddButton(const ButtonText: string; X: Integer; Handler: TNotifyEvent);
var Button: TButton;
begin
  Button := TButton.Create(Self);
  Button.Parent := TopBar;
  Button.SetBounds(X, 42, 142, 32);
  Button.Caption := ButtonText;
  Button.OnClick := Handler;
end;

constructor TPrototypeForm.Create(AOwner: TComponent);
var Title: TLabel;
begin
  inherited CreateNew(AOwner, 1);
  Caption := 'Ferrum Machina (FM) — verifica tecnica M00a';
  SetBounds(100, 100, 820, 720);
  Constraints.MinWidth := 800;
  Constraints.MinHeight := 400;
  Position := poScreenCenter;
  TopBar := TPanel.Create(Self);
  TopBar.Parent := Self;
  TopBar.Align := alTop;
  TopBar.Height := 88;
  TopBar.BevelOuter := bvNone;
  Title := TLabel.Create(Self);
  Title.Parent := TopBar;
  Title.SetBounds(16, 14, 780, 22);
  Title.Caption := 'Prototipo tecnico M00a: trascinare la card; griglia 24 px. Non è la UI finale.';
  AddButton('Salva JSON', 16, @SaveClick);
  AddButton('Rileggi JSON', 166, @LoadClick);
  AddButton('Esporta TXT', 316, @ExportClick);
  AddButton('Copia comando', 466, @CopyClick);
  AddButton('Apri terminale', 616, @TerminalClick);
  Surface := TScrollBox.Create(Self);
  Surface.Name := 'WorkSurface';
  Surface.Parent := Self;
  Surface.Align := alClient;
  Surface.BorderSpacing.Left := 16;
  Surface.BorderSpacing.Right := 16;
  Surface.AutoScroll := True;
  Card := TPanel.Create(Self);
  Card.Name := 'CommandCard';
  Card.Parent := Surface;
  Card.Anchors := [akLeft, akTop];
  Card.SetBounds(24, 24, 264, 96);
  Card.ParentColor := False;
  Card.ParentBackground := False;
  Card.Color := RGBToColor(173, 216, 230);
  Card.Font.Color := RGBToColor(0, 0, 0);
  Card.Caption := UTF8String('Diagnostica M00 — ') + HarmlessCommand;
  Card.OnMouseDown := @DragStart;
  Card.OnMouseMove := @DragMove;
  Card.OnMouseUp := @DragEnd;
  Log := TMemo.Create(Self);
  Log.Name := 'TechnicalLog';
  Log.Parent := Self;
  Log.Align := alBottom;
  Log.Height := 132;
  Log.BorderSpacing.Around := 16;
  Log.ReadOnly := True;
  Log.Clear;
  Log.ScrollBars := ssAutoBoth;
  Log.Lines.Add('Distribuzione e dati: ' + DistributionDirectory);
  Log.Lines.Add('Un solo processo per cartella; nessuna elevazione richiesta.');
  try
    Log.Lines.Add('Sistema: ' + SystemDirectory);
    if PowerShellAvailable then
      Log.Lines.Add('Windows PowerShell rilevato (policy da verificare): ' + WindowsPowerShellPath)
    else Log.Lines.Add('Windows PowerShell assente: comandi che lo richiedono incompatibili.');
    Log.Lines.Add('Profilo corrente (non identifica il cliente): ' + CurrentUserDirectory);
  except on E: Exception do ReportError(E); end;
  State.X := 24;
  State.Y := 24;
  State.Note := 'Verifica UTF-8: perché, città, più; Ω; 日本語.';
  CanSave := True;
  OnCloseQuery := @Closing;
end;

procedure TPrototypeForm.RestoreCheckpoint;
begin
  if FileExistsUTF8(StatePath) or FileExistsUTF8(StatePath + '.bak') then LoadClick(nil);
end;

procedure TPrototypeForm.ReportError(E: Exception);
begin
  Log.Lines.Add('ERRORE: ' + E.Message);
  MessageDlg('Ferrum Machina M00a', E.Message, mtError, [mbOK], 0);
end;

procedure TPrototypeForm.Persist;
begin
  if not CanSave then
    raise Exception.Create('Salvataggio bloccato: correggere e rileggere il JSON esistente.');
  // TScrollBox LCL conserva Left/Top logici anche quando cambia il viewport.
  State.X := Card.Left;
  State.Y := Card.Top;
  SaveState(StatePath, State);
  Log.Lines.Add('JSON salvato: ' + StatePath);
end;

procedure TPrototypeForm.DragStart(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if Button <> mbLeft then Exit;
  FDragging := True;
  OriginX := X;
  OriginY := Y;
  SetCaptureControl(Card);
end;

procedure TPrototypeForm.DragMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
begin
  if not FDragging then Exit;
  Card.Left := SnapCoordinate(Card.Left + X - OriginX);
  Card.Top := SnapCoordinate(Card.Top + Y - OriginY);
end;

procedure TPrototypeForm.DragEnd(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if (Button <> mbLeft) or not FDragging then Exit;
  FDragging := False;
  SetCaptureControl(nil);
  SaveClick(nil);
end;

procedure TPrototypeForm.SaveClick(Sender: TObject);
begin
  try Persist; except on E: Exception do ReportError(E); end;
end;

procedure TPrototypeForm.LoadClick(Sender: TObject);
var LoadedState: TCardState;
begin
  CanSave := False;
  try
    try
      LoadedState := LoadState(StatePath);
    except
      on E: Exception do begin
        Log.Lines.Add('Principale non leggibile: ' + E.Message);
        // Validare il backup prima di proporre il recupero.
        LoadedState := LoadState(StatePath + '.bak');
        if QuestionDlg('Conferma recupero',
          'Recuperare il JSON dal backup valido? Il principale verrà sostituito.',
          mtConfirmation, [mrYes, 'Ripristina', mrNo, 'Annulla'], 0) <> mrYes then begin
          Log.Lines.Add('Recupero annullato; salvataggi bloccati.');
          Exit;
        end;
        RecoverStateFromBackup(StatePath);
        Log.Lines.Add('Backup recuperato dopo conferma esplicita.');
      end;
    end;
    State := LoadedState;
    Surface.HorzScrollBar.Position := 0;
    Surface.VertScrollBar.Position := 0;
    Card.Left := State.X;
    Card.Top := State.Y;
    CanSave := True;
    Log.Lines.Add('JSON riletto; posizione e nota ripristinate: ' + State.Note);
  except
    on E: Exception do begin CanSave := False; ReportError(E); end;
  end;
end;

procedure TPrototypeForm.ExportClick(Sender: TObject);
begin
  try
    Persist;
    WriteAtomicUTF8(DistributionDirectory + 'fm-m00_riepilogo.txt', StateSummary(State));
    Log.Lines.Add('TXT UTF-8 esportato nella distribuzione.');
  except on E: Exception do ReportError(E); end;
end;

procedure TPrototypeForm.CopyClick(Sender: TObject);
begin
  try
    Clipboard.AsText := HarmlessCommand;
    Log.Lines.Add('Comando copiato: ' + HarmlessCommand);
  except on E: Exception do ReportError(E); end;
end;

procedure TPrototypeForm.TerminalClick(Sender: TObject);
begin
  Log.Lines.Add('Richiesta di avvio terminale: ' + HarmlessCommand);
  try
    Log.Lines.Add('Avvio accettato: ' + OpenHarmlessTerminal(PtrUInt(Handle)));
    Log.Lines.Add('Avvio accettato non equivale a comando riuscito: verificare messaggio diagnostico, versione e prompt nel terminale.');
  except on E: Exception do begin
    Log.Lines.Add('Errore di avvio terminale: ' + E.Message);
    ReportError(E);
  end; end;
end;

procedure TPrototypeForm.Closing(Sender: TObject; var CanClose: Boolean);
begin
  // Un JSON corrotto non viene sovrascritto neppure alla chiusura.
  if not CanSave then Exit;
  try
    Persist;
  except on E: Exception do begin
    ReportError(E);
    CanClose := QuestionDlg('Conferma uscita', 'Uscire senza salvare?',
      mtConfirmation, [mrYes, 'Esci', mrNo, 'Annulla'], 0) = mrYes;
  end; end;
end;

end.
