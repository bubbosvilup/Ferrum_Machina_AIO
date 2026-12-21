program fm_job_forms_tests;
{$mode objfpc}{$H+}{$codepage utf8}
uses Interfaces, Forms, Controls, StdCtrls, ExtCtrls, SysUtils, LazFileUtils,
  fm_jobs, fm_job_forms, fm_storage;

type TModalReturnDriver = class
  Form: TOpenJobForm;
  procedure Tick(Sender: TObject);
end;

procedure Check(Condition: Boolean; const Text: string);
begin if not Condition then raise Exception.Create(Text); end;

function Button(Form: TForm; const Text: string): TButton;
var I: Integer;
begin
  Result := nil;
  for I := 0 to Form.ComponentCount - 1 do
    if (Form.Components[I] is TButton) and
      (TButton(Form.Components[I]).Caption = Text) then
      Exit(TButton(Form.Components[I]));
  raise Exception.Create('Pulsante non trovato: ' + Text);
end;

procedure TModalReturnDriver.Tick(Sender: TObject);
begin
  TTimer(Sender).Enabled := False;
  TEdit(Form.FindComponent('JobDescription')).Text := 'Salvataggio al ritorno';
  Button(Form, 'Torna al menu').Click;
end;

procedure Pump(Milliseconds: QWord);
var Start: QWord;
begin
  Start := GetTickCount64;
  repeat Application.ProcessMessages; Sleep(10); until GetTickCount64 - Start >= Milliseconds;
end;

procedure Run;
var NewForm: TNewJobForm; OpenForm: TOpenJobForm; Job, Loaded: TJob;
  Family, Version, Device: TComboBox; Other: TEdit;
  Path, Before: string;
  I: Integer; C: TControl;
  Driver: TModalReturnDriver; Timer: TTimer;
begin
  Check(not DirectoryExistsUTF8(WorkDirectory), 'Usare una nuova cartella dedicata.');
  NewForm := TNewJobForm.Create(nil);
  try
    NewForm.Show; Application.ProcessMessages;
    Check(TEdit(NewForm.FindComponent('JobNumber')).Text = '', 'Numero iniziale non vuoto');
    Family := TComboBox(NewForm.FindComponent('OSFamily'));
    Device := TComboBox(NewForm.FindComponent('DeviceType'));
    Version := TComboBox(NewForm.FindComponent('OSVersion'));
    Other := TEdit(NewForm.FindComponent('OtherVersion'));
    Check((Family.ItemIndex = -1) and (Device.ItemIndex = -1) and
      (Version.ItemIndex = -1), 'Campi obbligatori preselezionati');
    Family.ItemIndex := 0; Family.OnChange(Family);
    Check((Version.Items.Count = 7) and not Other.Visible, 'Versioni Windows GUI errate');
    Version.ItemIndex := 6;
    Family.ItemIndex := 1; Family.OnChange(Family);
    Check((Version.Items.Count = 19) and (Version.ItemIndex = -1), 'Cambio famiglia non resetta versione');
    Version.ItemIndex := 18; Version.OnChange(Version);
    Check(Other.Visible, 'Versione manuale non visibile');
    Other.Text := 'Versione speciale';
    Family.ItemIndex := 0; Family.OnChange(Family);
    Check((Other.Text = '') and not Other.Visible and (Version.ItemIndex = -1), 'Manuale residuo dopo cambio OS');
    Button(NewForm, 'Annulla').Click;
    Check((NewForm.ModalResult = mrCancel) and not DirectoryExistsUTF8(WorkDirectory), 'Annulla ha creato dati');
  finally NewForm.Free; end;
  NewForm := TNewJobForm.Create(nil);
  try
    TEdit(NewForm.FindComponent('JobNumber')).Text := '000GUI';
    TComboBox(NewForm.FindComponent('DeviceType')).ItemIndex := 1;
    Family := TComboBox(NewForm.FindComponent('OSFamily'));
    Family.ItemIndex := 0; Family.OnChange(Family);
    TComboBox(NewForm.FindComponent('OSVersion')).ItemIndex := 6;
    Button(NewForm, 'Crea lavorazione').Click;
    Check(NewForm.ModalResult = mrOK, 'Creazione dalla GUI fallita');
    Job := NewForm.TakeJob;
  finally NewForm.Free; end;
  try
    Path := Job.Path;
    OpenForm := TOpenJobForm.CreateForJob(nil, Job);
    try
      OpenForm.Show; Application.ProcessMessages;
      for I := 0 to OpenForm.ComponentCount - 1 do
        if OpenForm.Components[I] is TControl then begin
          C := TControl(OpenForm.Components[I]);
          Check((C.Left >= 0) and (C.Top >= 0) and
            (C.Left + C.Width <= C.Parent.ClientWidth) and
            (C.Top + C.Height <= C.Parent.ClientHeight), 'Controllo fuori contenitore: ' + C.ClassName);
        end;
      TEdit(OpenForm.FindComponent('JobDescription')).Text := 'Descrizione città Ω';
      TMemo(OpenForm.FindComponent('JobNotes')).Text := 'Note 日本語 Ω';
      Pump(1100);
      Check(TLabel(OpenForm.FindComponent('SaveStatus')).Caption = 'Salvato', 'Autosalvataggio non completato');
      Loaded := TJob.LoadJob(Path);
      try Check((Loaded.Description = UTF8String('Descrizione città Ω')) and
        (Pos(UTF8String('Note 日本語 Ω'), Loaded.Notes) = 1), 'Autosalvataggio Unicode errato');
      finally Loaded.Free; end;
      OpenForm.Hide;
      Driver := TModalReturnDriver.Create; Timer := TTimer.Create(nil);
      try
        Driver.Form := OpenForm; Timer.Enabled := False; Timer.Interval := 50;
        Timer.OnTimer := @Driver.Tick; Timer.Enabled := True;
        OpenForm.ShowModal;
      finally Timer.Free; Driver.Free; end;
      Check(OpenForm.ReturnToMenu and (Job.Description = 'Salvataggio al ritorno'), 'Ritorno senza salvataggio');
    finally OpenForm.Free; end;
  finally Job.Free; end;
  Job := TJob.LoadJob(Path);
  try
    Before := ReadUTF8(Path);
    OpenForm := TOpenJobForm.CreateForJob(nil, Job);
    try
      OpenForm.Show; Application.ProcessMessages;
      Check(ReadUTF8(Path) = Before, 'Aprire la finestra altera il JSON');
      TEdit(OpenForm.FindComponent('JobDescription')).Text := 'Salvato alla chiusura';
      OpenForm.Close;
      Check(not OpenForm.ReturnToMenu and (Job.Description = 'Salvato alla chiusura'), 'Chiusura senza salvataggio');
    finally OpenForm.Free; end;
  finally Job.Free; end;
  Loaded := TJob.LoadJob(Path);
  try Check(Loaded.Description = 'Salvato alla chiusura', 'Ripristino dopo chiusura fallito'); finally Loaded.Free; end;
  WriteLn('OK: campi obbligatori, cambio OS/versioni/manuale, annulla senza file, creazione dal pulsante.');
  WriteLn('OK: autosalvataggio Unicode, ritorno al menu, salvataggio alla chiusura, riapertura senza alterazioni.');
end;

begin
  Application.MainFormOnTaskBar := True; Application.Initialize;
  try Run; except on E: Exception do begin WriteLn('ERRORE: ', E.Message); Halt(1); end; end;
end.
