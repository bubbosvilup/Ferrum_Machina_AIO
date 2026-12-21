unit fm_menu;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses Classes, Forms, Controls, StdCtrls, ExtCtrls;

type
  TMainMenuForm = class(TForm)
  private
    procedure NewClick(Sender: TObject);
    procedure LoadClick(Sender: TObject);
    procedure ExitClick(Sender: TObject);
    procedure CatalogClick(Sender: TObject);
  public
    constructor Create(TheOwner: TComponent); override;
  end;

var
  MainMenuForm: TMainMenuForm;

implementation

uses LazUTF8, Graphics, Dialogs, SysUtils, fm_identity, fm_jobs, fm_job_forms, fm_workspace, fm_catalog_forms;

procedure ShowJob(Menu: TMainMenuForm; Job: TJob);
var Form: TWorkspaceForm; GoBack: Boolean;
begin
  try
    Form := TWorkspaceForm.CreateForJob(Menu, Job);
    try
      Menu.Hide;
      Form.ShowModal;
      GoBack := Form.ReturnToMenu;
    finally Form.Free; Menu.Show; end;
    if not GoBack then Menu.Close;
  finally Job.Free; end;
end;

constructor TMainMenuForm.Create(TheOwner: TComponent);
var
  TitleLabel, IdentityLabel: TLabel;
  Actions, Footer: TPanel;
  NewButton, LoadButton, ExitButton, CatalogButton: TButton;
begin
  inherited CreateNew(TheOwner);
  Caption := ApplicationName;
  Position := poScreenCenter;
  WindowState := wsNormal;
  ClientWidth := 400;
  ClientHeight := 520;
  Constraints.MinWidth := 320;
  Constraints.MinHeight := 400;
  Font.Name := 'Tahoma';
  Font.Size := 10;
  Color := clBtnFace;

  TitleLabel := TLabel.Create(Self);
  TitleLabel.Parent := Self;
  TitleLabel.AutoSize := False;
  TitleLabel.Align := alTop;
  TitleLabel.Height := 88;
  TitleLabel.Alignment := taCenter;
  TitleLabel.Layout := tlCenter;
  TitleLabel.Caption := UTF8UpperCase(ApplicationName);
  TitleLabel.Font.Size := 18;
  TitleLabel.Font.Style := [fsBold];

  Actions := TPanel.Create(Self);
  Actions.Parent := Self;
  Actions.BevelOuter := bvNone;
  Actions.SetBounds(0, TitleLabel.Height, ClientWidth, 224);
  Actions.Align := alTop;
  Actions.TabOrder := 0;

  NewButton := TButton.Create(Self);
  NewButton.Parent := Actions;
  NewButton.Caption := 'NUOVA';
  NewButton.SetBounds((Actions.ClientWidth - 220) div 2, 12, 220, 48);
  NewButton.Anchors := [];
  NewButton.TabOrder := 0;
  NewButton.OnClick := @NewClick;

  LoadButton := TButton.Create(Self);
  LoadButton.Parent := Actions;
  LoadButton.Caption := 'CARICA';
  LoadButton.SetBounds(NewButton.Left, 80, 220, 48);
  LoadButton.Anchors := [];
  LoadButton.TabOrder := 1;
  LoadButton.OnClick := @LoadClick;
  CatalogButton:=TButton.Create(Self); CatalogButton.Parent:=Actions; CatalogButton.Caption:='CATALOGO';
  CatalogButton.SetBounds(NewButton.Left,148,220,48); CatalogButton.Anchors:=[]; CatalogButton.TabOrder:=2;
  CatalogButton.OnClick:=@CatalogClick;

  Footer := TPanel.Create(Self);
  Footer.Parent := Self;
  Footer.BevelOuter := bvNone;
  Footer.Height := 44;
  Footer.BorderSpacing.Left := 16;
  Footer.BorderSpacing.Right := 16;
  Footer.BorderSpacing.Bottom := 12;
  Footer.Align := alBottom;
  Footer.TabOrder := 1;

  IdentityLabel := TLabel.Create(Self);
  IdentityLabel.Parent := Footer;
  IdentityLabel.AutoSize := True;
  IdentityLabel.Caption := ApplicationVersion + '  |  ' + ApplicationAuthor;
  IdentityLabel.SetBounds(0, 20, IdentityLabel.Width, IdentityLabel.Height);
  IdentityLabel.Anchors := [akLeft, akBottom];

  ExitButton := TButton.Create(Self);
  ExitButton.Parent := Footer;
  ExitButton.Caption := 'EXIT';
  ExitButton.SetBounds(Footer.ClientWidth - 80, 12, 80, 32);
  ExitButton.Anchors := [akRight, akBottom];
  ExitButton.TabOrder := 0;
  ExitButton.OnClick := @ExitClick;
  ActiveControl := NewButton;
end;

procedure TMainMenuForm.NewClick(Sender: TObject);
var Form: TNewJobForm; Job: TJob;
begin
  Form := TNewJobForm.Create(Self);
  try
    Hide;
    if Form.ShowModal <> mrOK then Exit;
    Job := Form.TakeJob;
  finally Form.Free; Show; end;
  ShowJob(Self, Job);
end;

procedure TMainMenuForm.LoadClick(Sender: TObject);
var Dialog: TOpenDialog; Job: TJob;
begin
  Dialog := TOpenDialog.Create(Self);
  try
   try
    EnsureWorkDirectory;
    Dialog.Title := 'Carica lavorazione';
    Dialog.InitialDir := WorkDirectory;
    Dialog.Filter := 'Lavorazioni JSON (*.json)|*.json';
    Dialog.Options := [ofPathMustExist, ofNoChangeDir];
    // Non ofFileMustExist: consente il recupero del principale mancante dal backup.
    if not Dialog.Execute then Exit;
    Job := OpenJobWithRecovery(Dialog.FileName);
    if Job <> nil then ShowJob(Self, Job);
  except on E: Exception do
    MessageDlg('Caricamento non riuscito', E.Message, mtError, [mbOK], 0);
   end;
  finally Dialog.Free; end;
end;

procedure TMainMenuForm.ExitClick(Sender: TObject);
begin
  Close;
end;
procedure TMainMenuForm.CatalogClick(Sender: TObject);
var Catalog: TCatalogManagerForm;
begin
  try
    Catalog:=TCatalogManagerForm.Create(Self);
    try Hide; Catalog.ShowModal; finally Catalog.Free; Show; end;
  except on E: Exception do MessageDlg('Catalogo non disponibile',E.Message,mtError,[mbOK],0); end;
end;

end.
