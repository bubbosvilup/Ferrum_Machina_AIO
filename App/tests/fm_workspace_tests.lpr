program fm_workspace_tests;
{$mode objfpc}{$H+}{$codepage utf8}
uses Interfaces, Forms, Controls, StdCtrls, ExtCtrls, SysUtils, Classes, fpjson,
  Clipbrd, LazFileUtils, fm_jobs, fm_storage, fm_board_data, fm_workspace;
procedure Check(Value: Boolean; const Text: string);
begin if not Value then raise Exception.Create(Text); end;
function Button(Owner: TComponent; const Caption: string): TButton;
var I: Integer;
begin
  for I:=0 to Owner.ComponentCount-1 do
    if (Owner.Components[I] is TButton) and (TButton(Owner.Components[I]).Caption=Caption) then
      Exit(TButton(Owner.Components[I]));
  raise Exception.Create('Pulsante non trovato: '+Caption);
end;
procedure Pump(Milliseconds: QWord);
var Start: QWord;
begin Start:=GetTickCount64; repeat Application.ProcessMessages; Sleep(5); until GetTickCount64-Start>=Milliseconds; end;
procedure Run;
var J: TJob; F: TWorkspaceForm; C: TCommandCard; I, X,Y, W,H: Integer; D: TJSONObject;
  ID, Path, Before: string; States: TRadioGroup; Start, Elapsed: QWord;
  Header: TPanel;
  procedure CheckCards;
  var K: Integer; P: TCommandCard; Obj: TJSONObject;
  begin
    Application.ProcessMessages;
    for K:=0 to F.Surface.ControlCount-1 do if F.Surface.Controls[K] is TCommandCard then begin
      P:=TCommandCard(F.Surface.Controls[K]); Obj:=F.Model.FindCard(P.InstanceID);
      Check((P.Width=CardWidth) and (P.Height=CardHeight),'Dimensioni card alterate');
      Check((P.Left=TJSONObject(Obj.Find('position')).Get('x',0)) and
        (P.Top=TJSONObject(Obj.Find('position')).Get('y',0)),'Coordinate alterate da viewport/layout');
    end;
  end;
begin
  Check(not DirectoryExistsUTF8(WorkDirectory),'Usare cartella nuova dedicata');
  // Senza catalogo il banco apre un avviso modale e il test resterebbe in attesa.
  Check(FileExistsUTF8(ExtractFilePath(ParamStr(0))+'Catalogo'+PathDelim+'procedure.json'),'Copiare Catalogo accanto al test');
  J:=TJob.CreateJob('000TESTGUI','Fisso','Windows','11'); Path:=J.Path;
  F:=TWorkspaceForm.CreateForJob(nil,J);
  try
    F.Show; Application.ProcessMessages;
    Check(F.FindComponent('CatalogResults') is TListBox,'Elenco catalogo assente');
    Check(TListBox(F.FindComponent('CatalogResults')).Items.Count>0,'Ricerca vuota non mostra il catalogo');
    Check(TEdit(F.FindComponent('WorkspaceDescription')).Top>=
      TLabel(F.FindComponent('ProblemLabel')).Top+TLabel(F.FindComponent('ProblemLabel')).Height,'Descrizione sopra la sua etichetta');
    Check((F.Model.Count=0) and (F.Surface.ControlCount=0),'Banco non vuoto');
    Before:=ReadUTF8(Path); F.Close; Check(ReadUTF8(Path)=Before,'Aprire M02 modifica il JSON');
    F.Show;
    Button(F,'Importa').Click; Pump(30); Check(F.Model.Count=2,'Importazione procedura non operativa');
    while F.Model.Count<6 do F.Model.ImportDemo([F.Model.Count],True);
    F.RebuildCards; Application.ProcessMessages;
    CheckCards; C:=nil;
    for I:=0 to F.Surface.ControlCount-1 do if F.Surface.Controls[I] is TCommandCard then begin C:=TCommandCard(F.Surface.Controls[I]); Break; end;
    Check(C<>nil,'Card grafica assente'); ID:=C.InstanceID;
    C.CommandMemo.Text:=UTF8String('echo città Ω')+#13#10+UTF8String('echo 日本語');
    Button(C,'Copia').Click; Check(Clipboard.AsText=C.CommandMemo.Text,'Copia non usa comando corrente multilinea');
    F.ShowDetails(ID,True); F.ShowDetails(ID,False);
    TMemo(F.FindComponent('IndividualNotes')).Text:='Note individuali Ω 日本語';
    States:=nil;
    for I:=0 to F.ComponentCount-1 do if F.Components[I] is TRadioGroup then States:=TRadioGroup(F.Components[I]);
    Check(States<>nil,'Selettore stato assente');
    for I:=0 to 3 do begin States.ItemIndex:=I; States.OnClick(States);
      Check(F.Model.FindCard(ID).Get('status','')=StatusIDs[I],'Stato non aggiornato'); end;
    X:=C.Left; Y:=C.Top; W:=F.Surface.Width; H:=F.Surface.Height;
    Button(F,'Cronologia e note generali').Click; Application.ProcessMessages;
    Check(F.Surface.Height<H,'Espansione generali non modifica viewport'); CheckCards;
    TMemo(F.FindComponent('GeneralNotes')).Text:='Note generali indipendenti Ω';
    Button(F,'Cronologia e note generali').Click;
    F.SetBounds(F.Left,F.Top,800,600); CheckCards;
    F.SetBounds(F.Left,F.Top,1320,1040); CheckCards;
    F.WindowState:=wsMaximized; CheckCards; F.WindowState:=wsNormal; CheckCards;
    Check((C.Left=X) and (C.Top=Y),'Resize sposta card');
    Start:=GetTickCount64;
    while F.Model.Count<50 do F.Model.ImportDemo([F.Model.Count mod 6],True);
    F.RebuildCards; Application.ProcessMessages;
    Elapsed:=GetTickCount64-Start;
    F.Surface.HorzScrollBar.Position:=500; F.Surface.VertScrollBar.Position:=400;
    CheckCards;
    Check(F.Surface.VertScrollBar.Position>0,'Scorrimento verticale assente');
    // Estendere orizzontalmente con uno spostamento logico, senza muovere le altre card.
    F.Model.MoveCard(ID,1920,960); F.RebuildCards; Application.ProcessMessages;
    F.Surface.HorzScrollBar.Position:=700; F.Surface.VertScrollBar.Position:=500; CheckCards;
    Check(F.Surface.HorzScrollBar.Position>0,'Scorrimento orizzontale assente');
    C:=nil;
    for I:=0 to F.Surface.ControlCount-1 do
      if (F.Surface.Controls[I] is TCommandCard) and
        (TCommandCard(F.Surface.Controls[I]).InstanceID=ID) then C:=TCommandCard(F.Surface.Controls[I]);
    Check(C<>nil,'Card spostata non trovata');
    Header:=TPanel(C.FindComponent('CardHeader'));
    Header.OnMouseDown(Header,mbLeft,[ssLeft],100,10);
    Header.OnMouseMove(Header,[ssLeft],148,34);
    Header.OnMouseUp(Header,mbLeft,[],148,34);
    Check((C.Left=1968) and (C.Top=984),'Drag con scroll applica offset due volte');
    CheckCards;
    Check(F.SavePending,'Salvataggio banco non riuscito');
    D:=J.Document; try ValidateBoard(D); Check(TJSONArray(D.Find('cards')).Count=50,'Card perse nel JSON'); finally D.Free; end;
    WriteLn('OK: 50 card grafiche create e disegnate in ',Elapsed,' ms; GUI ridimensionata e messaggi elaborati.');
    WriteLn('OK: banco vuoto M02 invariato, importazione reale, copia multilinea Unicode, note/stati indipendenti, espansione generali.');
    WriteLn('OK: normale/minimo/massimizzata/ripristinata, scrollbar X/Y, coordinate logiche e dimensioni fisse, salvataggio completo.');
  finally F.Free; J.Free; end;
end;
begin
  Application.MainFormOnTaskBar:=True; Application.Initialize;
  try Run; except on E: Exception do begin WriteLn('ERRORE: ',E.Message); Halt(1); end; end;
end.
