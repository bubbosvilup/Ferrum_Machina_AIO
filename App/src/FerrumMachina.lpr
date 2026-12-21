program FerrumMachina;
{$mode objfpc}{$H+}{$codepage utf8}
uses Interfaces, Forms, fm_identity, fm_menu;
begin
  Application.Title := ApplicationName;
  Application.MainFormOnTaskBar := True;
  Application.Initialize;
  Application.CreateForm(TMainMenuForm, MainMenuForm);
  MainMenuForm.Show;
  Application.Run;
end.
