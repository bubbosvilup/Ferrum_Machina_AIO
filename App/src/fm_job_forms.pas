unit fm_job_forms;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses Classes, SysUtils, Forms, Controls, StdCtrls, ExtCtrls, fm_jobs;

type
  TNewJobForm = class(TForm)
  private
    NumberEdit, OtherVersionEdit: TEdit;
    DeviceCombo, FamilyCombo, VersionCombo: TComboBox;
    OtherLabel: TLabel;
    FCreatedJob: TJob;
    procedure FamilyChanged(Sender: TObject);
    procedure VersionChanged(Sender: TObject);
    procedure CreateClick(Sender: TObject);
  public
    constructor Create(TheOwner: TComponent); override;
    destructor Destroy; override;
    function TakeJob: TJob;
  end;

  TOpenJobForm = class(TForm)
  private
    FJob: TJob;
    DescriptionEdit: TEdit;
    NotesMemo: TMemo;
    SaveStatus: TLabel;
    SaveTimer: TTimer;
    FDirty, FReturnToMenu, FDescriptionChanged, FNotesChanged: Boolean;
    procedure Edited(Sender: TObject);
    procedure Autosave(Sender: TObject);
    function SavePending: Boolean;
    procedure ReturnClick(Sender: TObject);
    procedure Closing(Sender: TObject; var CanClose: Boolean);
  public
    constructor CreateForJob(TheOwner: TComponent; Job: TJob);
    property ReturnToMenu: Boolean read FReturnToMenu;
  end;

function OpenJobWithRecovery(const Path: string): TJob;

implementation

uses Dialogs, Graphics, fm_identity, fm_board_data, fm_storage;

procedure SetupForm(Form: TForm; const Title: string; W, H: Integer);
begin
  Form.Caption := ApplicationName + UTF8String(' — ') + Title;
  Form.Position := poScreenCenter;
  Form.ShowInTaskBar := stAlways;
  Form.ClientWidth := W; Form.ClientHeight := H;
  Form.Font.Name := 'Tahoma'; Form.Font.Size := 10;
  Form.Color := clBtnFace;
end;

function AddLabel(Form: TForm; const Text: string; Top: Integer): TLabel;
begin
  Result := TLabel.Create(Form); Result.Parent := Form;
  Result.Caption := Text; Result.SetBounds(20, Top, Form.ClientWidth - 40, 20);
end;

function AddCombo(Form: TForm; const ComponentName: string; Top, Order: Integer): TComboBox;
begin
  Result := TComboBox.Create(Form); Result.Name := ComponentName; Result.Parent := Form;
  Result.Style := csDropDownList;
  Result.SetBounds(20, Top, Form.ClientWidth - 40, 28);
  Result.Anchors := [akLeft, akTop, akRight]; Result.TabOrder := Order;
end;

function OpenJobWithRecovery(const Path: string): TJob;
var OriginalError: string; BackupOK: Boolean;
begin
  Result := nil;
  try
    Result := TJob.LoadJob(Path);
    ValidateBoardJSON(ReadUTF8(Path, MaxJobBytes));
  except
    on E: Exception do begin
      OriginalError := E.Message;
      FreeAndNil(Result);
      BackupOK := HasValidJobBackup(Path);
      if BackupOK then
        try ValidateBoardJSON(ReadUTF8(Path + '.bak', MaxJobBytes)); except BackupOK := False; end;
      if BackupOK then begin
        if MessageDlg('Recupero lavorazione', OriginalError + LineEnding +
          UTF8String('È disponibile un backup valido. Ripristinarlo nel file principale?'),
          mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;
        try
          RecoverJobBackup(Path); Result := TJob.LoadJob(Path);
          ValidateBoardJSON(ReadUTF8(Path, MaxJobBytes));
        except on RecoveryError: Exception do
        begin
          FreeAndNil(Result);
          MessageDlg('Recupero non riuscito', RecoveryError.Message, mtError, [mbOK], 0);
        end;
        end;
      end else
        MessageDlg('Caricamento non riuscito', OriginalError + LineEnding +
          UTF8String('Nessun backup valido disponibile. Il file non è stato modificato.'),
          mtError, [mbOK], 0);
    end;
  end;
end;

constructor TNewJobForm.Create(TheOwner: TComponent);
var CancelButton, CreateButton: TButton;
begin
  inherited CreateNew(TheOwner);
  SetupForm(Self, 'Nuova lavorazione', 420, 426);
  Constraints.MinWidth := 420; Constraints.MinHeight := 458;
  AddLabel(Self, 'Numero lavorazione', 18);
  NumberEdit := TEdit.Create(Self); NumberEdit.Name := 'JobNumber'; NumberEdit.Parent := Self;
  NumberEdit.Clear;
  NumberEdit.SetBounds(20, 42, 380, 28); NumberEdit.Anchors := [akLeft, akTop, akRight];
  NumberEdit.TabOrder := 0;
  AddLabel(Self, 'Tipologia dispositivo', 82);
  DeviceCombo := AddCombo(Self, 'DeviceType', 106, 1);
  DeviceCombo.Items.Add('Fisso'); DeviceCombo.Items.Add('Notebook'); DeviceCombo.ItemIndex := -1;
  AddLabel(Self, 'Sistema operativo', 146);
  FamilyCombo := AddCombo(Self, 'OSFamily', 170, 2);
  FamilyCombo.Items.Add('Windows'); FamilyCombo.Items.Add('Mac'); FamilyCombo.ItemIndex := -1;
  FamilyCombo.OnChange := @FamilyChanged;
  AddLabel(Self, 'Versione del sistema operativo', 210);
  VersionCombo := AddCombo(Self, 'OSVersion', 234, 3);
  VersionCombo.OnChange := @VersionChanged;
  OtherLabel := AddLabel(Self, 'Specifica altra versione Mac', 274);
  OtherVersionEdit := TEdit.Create(Self); OtherVersionEdit.Name := 'OtherVersion';
  OtherVersionEdit.Parent := Self; OtherVersionEdit.SetBounds(20, 298, 380, 28);
  OtherVersionEdit.Clear;
  OtherVersionEdit.Anchors := [akLeft, akTop, akRight]; OtherVersionEdit.TabOrder := 4;
  OtherVersionEdit.MaxLength := 160;
  OtherLabel.Visible := False; OtherVersionEdit.Visible := False;

  CancelButton := TButton.Create(Self); CancelButton.Parent := Self;
  CancelButton.Caption := 'Annulla'; CancelButton.ModalResult := mrCancel;
  CancelButton.Cancel := True; CancelButton.SetBounds(20, 374, 100, 32);
  CancelButton.Anchors := [akLeft, akBottom]; CancelButton.TabOrder := 5;
  CreateButton := TButton.Create(Self); CreateButton.Parent := Self;
  CreateButton.Caption := 'Crea lavorazione'; CreateButton.SetBounds(240, 374, 160, 32);
  CreateButton.Anchors := [akRight, akBottom]; CreateButton.TabOrder := 6;
  CreateButton.OnClick := @CreateClick;
  ActiveControl := NumberEdit;
end;

procedure TNewJobForm.FamilyChanged(Sender: TObject);
begin
  FillOSVersions(FamilyCombo.Text, VersionCombo.Items);
  VersionCombo.ItemIndex := -1; OtherVersionEdit.Clear;
  VersionChanged(nil);
end;

procedure TNewJobForm.VersionChanged(Sender: TObject);
begin
  OtherLabel.Visible := (FamilyCombo.Text = 'Mac') and (VersionCombo.Text = OtherMacVersion);
  OtherVersionEdit.Visible := OtherLabel.Visible;
end;

procedure TNewJobForm.CreateClick(Sender: TObject);
var Version: string;
begin
  Version := VersionCombo.Text;
  if OtherVersionEdit.Visible then Version := Trim(OtherVersionEdit.Text);
  try
    FCreatedJob := TJob.CreateJob(NumberEdit.Text, DeviceCombo.Text, FamilyCombo.Text, Version);
  except
    on E: EJobExists do begin
      if MessageDlg('Numero già esistente', 'Caricare la lavorazione esistente?' +
        LineEnding + 'Scegli No per inserire un numero differente.',
        mtConfirmation, [mbYes, mbNo], 0) = mrYes then
        FCreatedJob := OpenJobWithRecovery(JobPath(NumberEdit.Text));
      if FCreatedJob = nil then begin NumberEdit.SetFocus; Exit; end;
    end;
    on E: Exception do begin
      MessageDlg('Creazione non riuscita', E.Message, mtError, [mbOK], 0); Exit;
    end;
  end;
  ModalResult := mrOK;
end;

function TNewJobForm.TakeJob: TJob;
begin Result := FCreatedJob; FCreatedJob := nil; end;

destructor TNewJobForm.Destroy;
begin FCreatedJob.Free; inherited Destroy; end;

constructor TOpenJobForm.CreateForJob(TheOwner: TComponent; Job: TJob);
var Metadata, DescriptionLabel, NotesLabel: TLabel; Header, Footer, NotesArea: TPanel;
  ReturnButton: TButton;
begin
  inherited CreateNew(TheOwner);
  FJob := Job;
  SetupForm(Self, 'Lavorazione ' + Job.Number, 540, 500);
  Constraints.MinWidth := 440; Constraints.MinHeight := 400;

  Header := TPanel.Create(Self); Header.Parent := Self;
  Header.BevelOuter := bvNone;
  Header.SetBounds(0, 0, ClientWidth, 188); Header.Align := alTop;
  Metadata := TLabel.Create(Self); Metadata.Parent := Header;
  Metadata.AutoSize := False; Metadata.SetBounds(20, 16, ClientWidth - 40, 80);
  Metadata.Anchors := [akLeft, akTop, akRight]; Metadata.WordWrap := True;
  Metadata.Caption := 'Lavorazione: ' + Job.Number + LineEnding +
    'Dispositivo: ' + Job.Device + LineEnding + 'Sistema: ' + Job.Family + ' ' + Job.Version;
  DescriptionLabel := TLabel.Create(Self); DescriptionLabel.Parent := Header;
  DescriptionLabel.Caption := 'Breve descrizione del problema'; DescriptionLabel.SetBounds(20, 114, 480, 20);
  DescriptionEdit := TEdit.Create(Self); DescriptionEdit.Parent := Header;
  DescriptionEdit.Name := 'JobDescription'; DescriptionEdit.SetBounds(20, 138, ClientWidth - 40, 28);
  DescriptionEdit.Anchors := [akLeft, akTop, akRight];
  DescriptionEdit.Text := Job.Description;

  Footer := TPanel.Create(Self); Footer.Parent := Self;
  Footer.BevelOuter := bvNone;
  Footer.SetBounds(0, ClientHeight - 96, ClientWidth, 96); Footer.Align := alBottom;
  SaveStatus := TLabel.Create(Self); SaveStatus.Parent := Footer;
  SaveStatus.Name := 'SaveStatus'; SaveStatus.AutoSize := False;
  SaveStatus.SetBounds(20, 8, ClientWidth - 40, 36); SaveStatus.WordWrap := True;
  SaveStatus.Anchors := [akLeft, akTop, akRight]; SaveStatus.Caption := 'Salvato';
  ReturnButton := TButton.Create(Self); ReturnButton.Parent := Footer;
  ReturnButton.Caption := 'Torna al menu'; ReturnButton.SetBounds(ClientWidth - 160, 52, 140, 32);
  ReturnButton.Anchors := [akRight, akBottom]; ReturnButton.OnClick := @ReturnClick;
  Header.TabOrder := 0; Footer.TabOrder := 2;

  NotesArea := TPanel.Create(Self); NotesArea.Parent := Self;
  NotesArea.BevelOuter := bvNone; NotesArea.Align := alClient;
  NotesArea.BorderSpacing.Left := 20; NotesArea.BorderSpacing.Right := 20;
  NotesArea.BorderSpacing.Bottom := 12; NotesArea.TabOrder := 1;
  NotesLabel := TLabel.Create(Self); NotesLabel.Parent := NotesArea;
  NotesLabel.Caption := 'Note generali'; NotesLabel.AutoSize := False;
  NotesLabel.Height := 24; NotesLabel.Align := alTop;
  NotesMemo := TMemo.Create(Self); NotesMemo.Parent := NotesArea; NotesMemo.Name := 'JobNotes';
  NotesMemo.Align := alClient;
  NotesMemo.ScrollBars := ssVertical; NotesMemo.Text := Job.Notes; NotesMemo.TabOrder := 0;
  SaveTimer := TTimer.Create(Self); SaveTimer.Enabled := False; SaveTimer.Interval := 800;
  SaveTimer.OnTimer := @Autosave;
  DescriptionEdit.OnChange := @Edited; NotesMemo.OnChange := @Edited;
  OnCloseQuery := @Closing; ActiveControl := DescriptionEdit;
end;

procedure TOpenJobForm.Edited(Sender: TObject);
begin
  if Sender = DescriptionEdit then FDescriptionChanged := True;
  if Sender = NotesMemo then FNotesChanged := True;
  FDirty := True; SaveStatus.Caption := 'Modifiche da salvare…';
  SaveTimer.Enabled := False; SaveTimer.Enabled := True;
end;

function TOpenJobForm.SavePending: Boolean;
var Description, Notes: string;
begin
  Result := True; SaveTimer.Enabled := False;
  if not FDirty then Exit;
  try
    Description := FJob.Description; Notes := FJob.Notes;
    if FDescriptionChanged then Description := DescriptionEdit.Text;
    if FNotesChanged then Notes := NotesMemo.Text;
    FJob.Save(Description, Notes);
    FDescriptionChanged := False; FNotesChanged := False;
    FDirty := False; SaveStatus.Caption := 'Salvato';
  except on E: Exception do begin
    Result := False; SaveStatus.Caption := 'Non salvato: modifiche conservate nella finestra.';
    MessageDlg('Salvataggio non riuscito', E.Message + LineEnding +
      'Le modifiche restano nella finestra. Correggere il problema e riprovare a chiudere o tornare al menu.',
      mtError, [mbOK], 0);
  end; end;
end;

procedure TOpenJobForm.Autosave(Sender: TObject);
begin SavePending; end;

procedure TOpenJobForm.ReturnClick(Sender: TObject);
begin
  FReturnToMenu := True;
  Close;
end;

procedure TOpenJobForm.Closing(Sender: TObject; var CanClose: Boolean);
begin
  CanClose := SavePending;
  if not CanClose then FReturnToMenu := False;
end;

end.
