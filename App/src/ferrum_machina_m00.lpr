program ferrum_machina_m00;

{$mode objfpc}{$H+}{$codepage utf8}

uses Interfaces, Forms, fm_main;

begin
  Application.Title := 'Ferrum Machina';
  Application.MainFormOnTaskBar := True;
  Application.Initialize;
  Application.CreateForm(TPrototypeForm, PrototypeForm);
  PrototypeForm.Show;
  Application.ProcessMessages;
  PrototypeForm.RestoreCheckpoint;
  Application.Run;
end.
