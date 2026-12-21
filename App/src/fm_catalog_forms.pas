unit fm_catalog_forms;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes, SysUtils, Forms, Controls, StdCtrls, ExtCtrls, ComCtrls, Grids, Graphics,
  fpjson, fm_catalog_management;
type
  TCatalogManagerForm = class(TForm)
  private
    FStore: TCatalogStore;
    FPages: TPageControl;
    FCommands,FProcedures: TListBox;
    FSearch: TEdit;
    FStatus: TLabel;
    procedure RefreshLists(Sender: TObject);
    procedure NewItem(Sender: TObject);
    procedure EditItem(Sender: TObject);
    procedure DuplicateItem(Sender: TObject);
    procedure DeleteItem(Sender: TObject);
    procedure ImportPackage(Sender: TObject);
    procedure ExportPackage(Sender: TObject);
    procedure DrawItem(Control: TWinControl; Index: Integer; ARect: TRect; State: TOwnerDrawState);
    procedure OpenEditor(NewEntry, Duplicate: Boolean);
  public
    constructor Create(TheOwner: TComponent); override;
    destructor Destroy; override;
  end;
implementation
uses Dialogs, LCLType, LazUTF8, LazFileUtils, fm_catalog, fm_board_data, fm_jobs;
type
  TCatalogEditor = class(TForm)
  private
    FStore: TCatalogStore;
    FDraft: TJSONObject;
    FProcedure,FDuplicatesConfirmed: Boolean;
    FTitle: TEdit;
    FDescription,FCommand,FVersions,FKeywords,FSymptoms,FPrerequisites,FSources: TMemo;
    FFamily,FTerminal,FCategory,FVersionChoice: TComboBox;
    FAdmin,FInternet,FRisk: TCheckBox;
    FAdvanced: TPanel;
    FAdvancedToggle: TButton;
    FParameters: TStringGrid;
    FAvailable,FPlaylist: TListBox;
    FSearch: TEdit;
    procedure SaveClick(Sender: TObject);
    procedure ToggleAdvanced(Sender: TObject);
    procedure FamilyChanged(Sender: TObject);
    procedure AddVersion(Sender: TObject);
    procedure ParameterAdd(Sender: TObject);
    procedure ParameterRemove(Sender: TObject);
    procedure SearchCommands(Sender: TObject);
    procedure PlaylistAdd(Sender: TObject);
    procedure PlaylistRemove(Sender: TObject);
    procedure PlaylistMove(Sender: TObject);
    procedure DrawPlaylist(Control: TWinControl; Index: Integer; ARect: TRect; State: TOwnerDrawState);
  public
    constructor CreateFor(Store: TCatalogStore; IsProcedure: Boolean; Source: TJSONObject; Duplicate: Boolean);
    destructor Destroy; override;
  end;
function Button(Owner: TComponent; Parent: TWinControl; const Caption: string; Handler: TNotifyEvent): TButton;
begin
  Result:=TButton.Create(Owner); Result.Parent:=Parent; Result.Caption:=Caption;
  Result.Align:=alLeft; Result.Width:=120; Result.OnClick:=Handler;
end;
procedure LabelAt(Parent: TWinControl; const Caption: string; Y: Integer);
var L: TLabel;
begin L:=TLabel.Create(Parent); L.Parent:=Parent; L.Caption:=Caption; L.SetBounds(12,Y,730,18); end;
function EditAt(Parent: TWinControl; const Caption: string; var Y: Integer): TEdit;
begin
  LabelAt(Parent,Caption,Y); Result:=TEdit.Create(Parent); Result.Parent:=Parent;
  Result.SetBounds(12,Y+20,730,25); Result.Anchors:=[akLeft,akTop,akRight]; Inc(Y,52);
end;
function MemoAt(Parent: TWinControl; const Caption: string; var Y: Integer; H: Integer): TMemo;
begin
  LabelAt(Parent,Caption,Y); Result:=TMemo.Create(Parent); Result.Parent:=Parent;
  Result.SetBounds(12,Y+20,730,H); Result.Anchors:=[akLeft,akTop,akRight]; Result.ScrollBars:=ssBoth; Result.WordWrap:=False; Inc(Y,H+28);
end;
function ComboAt(Parent: TWinControl; const Caption: string; var Y: Integer): TComboBox;
begin
  LabelAt(Parent,Caption,Y); Result:=TComboBox.Create(Parent); Result.Parent:=Parent; Result.Style:=csDropDownList;
  Result.SetBounds(12,Y+20,360,25); Inc(Y,52);
end;
function CheckAt(Parent: TWinControl; const Caption: string; var Y: Integer): TCheckBox;
begin Result:=TCheckBox.Create(Parent); Result.Parent:=Parent; Result.Caption:=Caption; Result.SetBounds(12,Y,700,25); Inc(Y,29); end;
function LinesArray(Lines: TStrings): TJSONArray;
var I: Integer;
begin Result:=TJSONArray.Create; for I:=0 to Lines.Count-1 do if Trim(Lines[I])<>'' then Result.Add(Trim(Lines[I])); end;
procedure ArrayLines(Value: TJSONData; Lines: TStrings);
var I: Integer;
begin Lines.Clear; if Value=nil then Exit; for I:=0 to TJSONArray(Value).Count-1 do Lines.Add(TJSONArray(Value)[I].AsString); end;
procedure Put(O: TJSONObject; const Key: string; Value: TJSONData);
begin if O.Find(Key)<>nil then O.Delete(Key); O.Add(Key,Value); end;
function CatalogArray(Data: TJSONObject; IsProcedure: Boolean): TJSONArray;
begin if IsProcedure then Result:=TJSONArray(Data.Find('procedures')) else Result:=TJSONArray(Data.Find('commands')); end;
function ItemText(O: TJSONObject): string;
var I,J: Integer; V: TJSONData; S: string;
begin
  Result:='';
  for I:=0 to O.Count-1 do begin
    V:=O.Items[I]; S:=O.Names[I]+': ';
    if V.JSONType=jtArray then begin
      for J:=0 to TJSONArray(V).Count-1 do begin
        if J>0 then S:=S+', '; if TJSONArray(V)[J].JSONType=jtString then S:=S+TJSONArray(V)[J].AsString else S:=S+TJSONArray(V)[J].AsJSON;
      end;
    end else if V.JSONType=jtString then S:=S+V.AsString else S:=S+V.AsJSON;
    Result:=Result+S+LineEnding;
  end;
end;
function ReviewDialog(const Title, Text, First, Second: string; EnableFirst: Boolean=True): Integer;
var F: TForm; M: TMemo; P: TPanel; B: TButton;
begin
  F:=TForm.CreateNew(nil);
  try
    F.Caption:=Title; F.ClientWidth:=760; F.ClientHeight:=520; F.Position:=poScreenCenter;
    P:=TPanel.Create(F); P.Parent:=F; P.Align:=alBottom; P.Height:=40;
    B:=Button(F,P,'Annulla',nil); B.ModalResult:=mrCancel; B.Cancel:=True;
    if Second<>'' then begin B:=Button(F,P,Second,nil); B.Width:=230; B.ModalResult:=mrNo; end;
    B:=Button(F,P,First,nil); B.Width:=230; B.ModalResult:=mrYes; B.Enabled:=EnableFirst;
    M:=TMemo.Create(F); M.Parent:=F; M.Align:=alClient; M.ReadOnly:=True; M.ScrollBars:=ssBoth; M.WordWrap:=False; M.Text:=Text;
    Result:=F.ShowModal;
  finally F.Free; end;
end;
constructor TCatalogEditor.CreateFor(Store: TCatalogStore; IsProcedure: Boolean; Source: TJSONObject; Duplicate: Boolean);
var Scroll: TScrollBox; Footer,PlaylistPanel,Bar: TPanel; Y,I,Index: Integer; A: TJSONArray; P: TJSONObject; B: TButton;
begin
  inherited CreateNew(nil); FStore:=Store; FProcedure:=IsProcedure;
  Caption:='Catalogo - editor'; ClientWidth:=790; ClientHeight:=720; Position:=poScreenCenter;
  Constraints.MinWidth:=600; Constraints.MinHeight:=440; Font.Name:='Tahoma'; Font.Size:=9;
  if Source=nil then begin
    FDraft:=TJSONObject.Create(['id',NewCatalogID('cmd'),'title','','description','','command','','category','diagnostic',
      'os_family','Windows','terminal','cmd','requires_admin',False,'requires_internet',False,'risk',False]);
    FDraft.Add('os_versions',TJSONArray.Create); FDraft.Add('keywords',TJSONArray.Create); FDraft.Add('symptoms',TJSONArray.Create);
    FDraft.Add('prerequisites',TJSONArray.Create); FDraft.Add('parameters',TJSONArray.Create);
    if IsProcedure then begin
      FDraft.Free; FDraft:=TJSONObject.Create(['id',NewCatalogID('proc'),'name','','description','','os_family','Windows']);
      FDraft.Add('os_versions',TJSONArray.Create); FDraft.Add('command_ids',TJSONArray.Create);
    end;
  end else begin FDraft:=TJSONObject(Source.Clone); if Duplicate then begin
    if IsProcedure then FDraft.Strings['id']:=NewCatalogID('proc') else FDraft.Strings['id']:=NewCatalogID('cmd'); end; end;
  Footer:=TPanel.Create(Self); Footer.Parent:=Self; Footer.Align:=alBottom; Footer.Height:=40;
  B:=Button(Self,Footer,'Annulla',nil); B.ModalResult:=mrCancel; B.Cancel:=True;
  Button(Self,Footer,'Salva',@SaveClick);
  Scroll:=TScrollBox.Create(Self); Scroll.Parent:=Self; Scroll.Align:=alClient; Scroll.AutoScroll:=True;
  Y:=8; LabelAt(Scroll,'ID stabile: '+FDraft.Get('id',''),Y); Inc(Y,24);
  FTitle:=EditAt(Scroll,'Titolo',Y); if IsProcedure then FTitle.Text:=FDraft.Get('name','') else FTitle.Text:=FDraft.Get('title','');
  if Duplicate then FTitle.Text:='Copia di '+FTitle.Text;
  if not IsProcedure then begin FCommand:=MemoAt(Scroll,'Comando o script (multilinea)',Y,85); FCommand.Text:=FDraft.Get('command',''); end;
  FDescription:=MemoAt(Scroll,'Descrizione e funzionamento',Y,65); FDescription.Text:=FDraft.Get('description','');
  FFamily:=ComboAt(Scroll,'Famiglia OS',Y); FFamily.Items.Add('Windows'); FFamily.Items.Add('Mac'); FFamily.ItemIndex:=FFamily.Items.IndexOf(FDraft.Get('os_family',''));
  LabelAt(Scroll,'Aggiungi una versione nota oppure usa una riga per versione nel campo seguente',Y);
  FVersionChoice:=TComboBox.Create(Self); FVersionChoice.Parent:=Scroll; FVersionChoice.Style:=csDropDownList; FVersionChoice.SetBounds(12,Y+20,360,25);
  B:=TButton.Create(Self); B.Parent:=Scroll; B.Caption:='Aggiungi versione'; B.SetBounds(384,Y+20,180,25); B.OnClick:=@AddVersion; Inc(Y,52);
  FVersions:=MemoAt(Scroll,'Versioni compatibili (una per riga)',Y,48); ArrayLines(FDraft.Find('os_versions'),FVersions.Lines);
  if not IsProcedure then begin
    FCategory:=ComboAt(Scroll,'Categoria cromatica',Y);
    for I:=0 to 5 do FCategory.Items.Add(CategoryNames[I]); FCategory.ItemIndex:=CategoryIndex(FDraft.Get('category',''));
    FTerminal:=ComboAt(Scroll,'Terminale',Y);
    FAdmin:=CheckAt(Scroll,'Richiede privilegi amministrativi',Y); FAdmin.Checked:=FDraft.Get('requires_admin',False);
    FInternet:=CheckAt(Scroll,'Richiede Internet',Y); FInternet.Checked:=FDraft.Get('requires_internet',False);
    FRisk:=CheckAt(Scroll,'Operazione a rischio (conferma obbligatoria)',Y); FRisk.Checked:=CatalogRisk(FDraft);
    FKeywords:=MemoAt(Scroll,'Parole chiave (una per riga)',Y,42); ArrayLines(FDraft.Find('keywords'),FKeywords.Lines);
    FSymptoms:=MemoAt(Scroll,'Sintomi associati (uno per riga)',Y,42); ArrayLines(FDraft.Find('symptoms'),FSymptoms.Lines);
    FAdvancedToggle:=TButton.Create(Self); FAdvancedToggle.Parent:=Scroll; FAdvancedToggle.SetBounds(12,Y,230,30);
    FAdvancedToggle.Caption:='Opzioni avanzate +'; FAdvancedToggle.OnClick:=@ToggleAdvanced; Inc(Y,38);
    FAdvanced:=TPanel.Create(Self); FAdvanced.Parent:=Scroll; FAdvanced.BevelOuter:=bvNone;
    FAdvanced.SetBounds(0,Y,760,500); FAdvanced.Anchors:=[akLeft,akTop,akRight]; FAdvanced.Visible:=False; Y:=0;
    FPrerequisites:=MemoAt(FAdvanced,'Prerequisiti (uno per riga)',Y,55); ArrayLines(FDraft.Find('prerequisites'),FPrerequisites.Lines);
    FSources:=MemoAt(FAdvanced,'Fonti documentali (una per riga)',Y,55); ArrayLines(FDraft.Find('sources'),FSources.Lines);
    LabelAt(FAdvanced,'Parametri: usare {{nome}} fuori dalle virgolette nel comando',Y); Inc(Y,23);
    FParameters:=TStringGrid.Create(Self); FParameters.Parent:=FAdvanced; FParameters.SetBounds(12,Y,730,150);
    FParameters.FixedCols:=0; FParameters.FixedRows:=1; FParameters.RowCount:=2;
    FParameters.Options:=FParameters.Options+[goEditing,goColSizing,goTabs];
    FParameters.Columns.Add.Title.Caption:='Nome'; FParameters.Columns.Add.Title.Caption:='Descrizione';
    FParameters.Columns.Add.Title.Caption:='Obbligatorio'; FParameters.Columns.Add.Title.Caption:='Valore predefinito';
    FParameters.Columns[0].Width:=150; FParameters.Columns[1].Width:=230; FParameters.Columns[2].Width:=100; FParameters.Columns[3].Width:=210;
    FParameters.Columns[2].ButtonStyle:=cbsCheckboxColumn; FParameters.Columns[2].ValueChecked:='true'; FParameters.Columns[2].ValueUnchecked:='false';
    A:=TJSONArray(FDraft.Find('parameters')); FParameters.RowCount:=A.Count+2;
    for I:=0 to A.Count-1 do begin P:=TJSONObject(A[I]); FParameters.Cells[0,I+1]:=P.Get('name',''); FParameters.Cells[1,I+1]:=P.Get('description','');
      if P.Get('required',True) then FParameters.Cells[2,I+1]:='true' else FParameters.Cells[2,I+1]:='false'; FParameters.Cells[3,I+1]:=P.Get('default',''); end;
    FParameters.Cells[2,FParameters.RowCount-1]:='false';
    Inc(Y,155); Bar:=TPanel.Create(Self); Bar.Parent:=FAdvanced; Bar.SetBounds(12,Y,730,30);
    Button(Self,Bar,'Parametro +',@ParameterAdd); Button(Self,Bar,'Rimuovi riga',@ParameterRemove);
  end else begin
    PlaylistPanel:=TPanel.Create(Self); PlaylistPanel.Parent:=Scroll; PlaylistPanel.SetBounds(12,Y,730,350); PlaylistPanel.BevelOuter:=bvNone;
    LabelAt(PlaylistPanel,'Cerca comandi della famiglia selezionata e aggiungili alla playlist ordinata',0);
    FSearch:=TEdit.Create(Self); FSearch.Parent:=PlaylistPanel; FSearch.SetBounds(0,22,730,25); FSearch.OnChange:=@SearchCommands;
    FAvailable:=TListBox.Create(Self); FAvailable.Parent:=PlaylistPanel; FAvailable.SetBounds(0,53,350,240);
    FPlaylist:=TListBox.Create(Self); FPlaylist.Parent:=PlaylistPanel; FPlaylist.SetBounds(375,53,350,240);
    FAvailable.Style:=lbOwnerDrawFixed; FPlaylist.Style:=lbOwnerDrawFixed; FAvailable.OnDrawItem:=@DrawPlaylist; FPlaylist.OnDrawItem:=@DrawPlaylist;
    Bar:=TPanel.Create(Self); Bar.Parent:=PlaylistPanel; Bar.SetBounds(0,300,730,34);
    Button(Self,Bar,'Aggiungi >',@PlaylistAdd); Button(Self,Bar,'Rimuovi',@PlaylistRemove);
    B:=Button(Self,Bar,'Su',@PlaylistMove); B.Tag:=-1; B:=Button(Self,Bar,'Giu',@PlaylistMove); B.Tag:=1;
    A:=TJSONArray(FDraft.Find('command_ids'));
    for I:=0 to A.Count-1 do begin
      Index:=-1; for Y:=0 to CatalogArray(Store.Data,False).Count-1 do if TJSONObject(CatalogArray(Store.Data,False)[Y]).Get('id','')=A[I].AsString then Index:=Y;
      if Index>=0 then FPlaylist.Items.AddObject(TJSONObject(CatalogArray(Store.Data,False)[Index]).Get('title',''),TObject(PtrInt(Index)));
    end;
    FDuplicatesConfirmed:=Source<>nil;
  end;
  FamilyChanged(nil); if not IsProcedure then FTerminal.ItemIndex:=FTerminal.Items.IndexOf(FDraft.Get('terminal',''));
  FFamily.OnChange:=@FamilyChanged;
end;
destructor TCatalogEditor.Destroy;
begin FDraft.Free; inherited Destroy; end;
procedure TCatalogEditor.FamilyChanged(Sender: TObject);
begin
  FillOSVersions(FFamily.Text,FVersionChoice.Items); if FVersionChoice.Items.Count>0 then FVersionChoice.ItemIndex:=0;
  if not FProcedure then begin FTerminal.Items.Clear;
    if FFamily.Text='Windows' then begin FTerminal.Items.Add('cmd'); FTerminal.Items.Add('powershell'); end else FTerminal.Items.Add('terminal');
    FTerminal.ItemIndex:=0;
  end else SearchCommands(nil);
end;
procedure TCatalogEditor.AddVersion(Sender: TObject);
begin if (FVersionChoice.Text<>'') and (FVersionChoice.Text<>'Altra versione') and (FVersions.Lines.IndexOf(FVersionChoice.Text)<0) then FVersions.Lines.Add(FVersionChoice.Text); end;
procedure TCatalogEditor.ToggleAdvanced(Sender: TObject);
begin FAdvanced.Visible:=not FAdvanced.Visible; if FAdvanced.Visible then FAdvancedToggle.Caption:='Opzioni avanzate -' else FAdvancedToggle.Caption:='Opzioni avanzate +'; end;
procedure TCatalogEditor.ParameterAdd(Sender: TObject);
begin FParameters.RowCount:=FParameters.RowCount+1; FParameters.Row:=FParameters.RowCount-1; FParameters.Cells[2,FParameters.Row]:='false'; end;
procedure TCatalogEditor.ParameterRemove(Sender: TObject);
var I,J: Integer;
begin
  for I:=FParameters.Row to FParameters.RowCount-2 do for J:=0 to 3 do FParameters.Cells[J,I]:=FParameters.Cells[J,I+1];
  if FParameters.RowCount>2 then FParameters.RowCount:=FParameters.RowCount-1 else begin
    for J:=0 to 3 do FParameters.Cells[J,1]:=''; FParameters.Cells[2,1]:='false';
  end;
end;
procedure TCatalogEditor.SearchCommands(Sender: TObject);
var A: TJSONArray; O: TJSONObject; I: Integer; S: string;
begin
  FAvailable.Items.Clear; A:=CatalogArray(FStore.Data,False);
  for I:=0 to A.Count-1 do begin O:=TJSONObject(A[I]); S:=O.Get('title','')+' '+O.Get('description','')+' '+O.Get('command','');
    if (O.Get('os_family','')=FFamily.Text) and ((FSearch.Text='') or (Pos(UTF8LowerCase(FSearch.Text),UTF8LowerCase(S))>0)) then
      FAvailable.Items.AddObject(O.Get('title',''),TObject(PtrInt(I)));
  end;
  if FAvailable.Items.Count>0 then FAvailable.ItemIndex:=0;
end;
procedure TCatalogEditor.PlaylistAdd(Sender: TObject);
var I,Index: Integer;
begin
  Index:=FAvailable.ItemIndex; if Index<0 then Exit;
  for I:=0 to FPlaylist.Count-1 do if FPlaylist.Items.Objects[I]=FAvailable.Items.Objects[Index] then begin
    if MessageDlg('Duplicato nella playlist','Aggiungere un altro riferimento allo stesso comando?',mtConfirmation,[mbYes,mbNo],0)<>mrYes then Exit;
    FDuplicatesConfirmed:=True; Break;
  end;
  FPlaylist.Items.AddObject(FAvailable.Items[Index],FAvailable.Items.Objects[Index]);
end;
procedure TCatalogEditor.PlaylistRemove(Sender: TObject);
begin if FPlaylist.ItemIndex>=0 then FPlaylist.Items.Delete(FPlaylist.ItemIndex); end;
procedure TCatalogEditor.PlaylistMove(Sender: TObject);
var I,J: Integer;
begin I:=FPlaylist.ItemIndex; J:=I+TButton(Sender).Tag; if (I>=0) and (J>=0) and (J<FPlaylist.Count) then begin FPlaylist.Items.Exchange(I,J); FPlaylist.ItemIndex:=J; end; end;
procedure DrawCommandList(List: TListBox; O: TJSONObject; Index: Integer; R: TRect; State: TOwnerDrawState);
var N: Integer; C: TColor;
begin
  if odSelected in State then begin List.Canvas.Brush.Color:=clHighlight; List.Canvas.Font.Color:=clHighlightText; end
  else begin List.Canvas.Brush.Color:=clWindow; List.Canvas.Font.Color:=clWindowText; end;
  List.Canvas.FillRect(R); N:=CategoryIndex(O.Get('category','')); if N>=0 then C:=CategoryColors[N] else C:=clSilver;
  List.Canvas.Brush.Color:=C; List.Canvas.FillRect(Rect(R.Left+2,R.Top+2,R.Left+16,R.Bottom-2));
  List.Canvas.Brush.Style:=bsClear; List.Canvas.TextOut(R.Left+22,R.Top,List.Items[Index]); List.Canvas.Brush.Style:=bsSolid;
end;
procedure TCatalogEditor.DrawPlaylist(Control: TWinControl; Index: Integer; ARect: TRect; State: TOwnerDrawState);
var List: TListBox;
begin List:=TListBox(Control); DrawCommandList(List,TJSONObject(CatalogArray(FStore.Data,False)[PtrInt(List.Items.Objects[Index])]),Index,ARect,State); end;
procedure TCatalogEditor.SaveClick(Sender: TObject);
var A: TJSONArray; P: TJSONObject; I: Integer;
begin
  try
    FDraft.Strings['description']:=FDescription.Text; FDraft.Strings['os_family']:=FFamily.Text;
    Put(FDraft,'os_versions',LinesArray(FVersions.Lines));
    if FProcedure then begin
      FDraft.Strings['name']:=FTitle.Text; A:=TJSONArray.Create; Put(FDraft,'command_ids',A);
      for I:=0 to FPlaylist.Count-1 do A.Add(TJSONObject(CatalogArray(FStore.Data,False)[PtrInt(FPlaylist.Items.Objects[I])]).Get('id',''));
    end else begin
      FDraft.Strings['title']:=FTitle.Text; FDraft.Strings['command']:=FCommand.Text;
      if FCategory.ItemIndex<0 then raise Exception.Create('Selezionare una categoria');
      FDraft.Strings['category']:=CategoryIDs[FCategory.ItemIndex]; FDraft.Strings['terminal']:=FTerminal.Text;
      Put(FDraft,'risk',TJSONBoolean.Create(FRisk.Checked)); FDraft.Booleans['requires_admin']:=FAdmin.Checked; FDraft.Booleans['requires_internet']:=FInternet.Checked;
      Put(FDraft,'keywords',LinesArray(FKeywords.Lines)); Put(FDraft,'symptoms',LinesArray(FSymptoms.Lines));
      Put(FDraft,'prerequisites',LinesArray(FPrerequisites.Lines));
      if FDraft.Find('sources')<>nil then FDraft.Delete('sources'); if Trim(FSources.Text)<>'' then FDraft.Add('sources',LinesArray(FSources.Lines));
      A:=TJSONArray.Create; Put(FDraft,'parameters',A);
      for I:=1 to FParameters.RowCount-1 do begin
        if (FParameters.Cells[0,I]='') and (FParameters.Cells[1,I]='') and (FParameters.Cells[3,I]='') then Continue;
        P:=TJSONObject.Create(['name',Trim(FParameters.Cells[0,I]),'description',FParameters.Cells[1,I],
          'required',FParameters.Cells[2,I]='true','default',FParameters.Cells[3,I]]); A.Add(P);
      end;
    end;
    FStore.PutItem(FDraft,FProcedure,FDuplicatesConfirmed); ModalResult:=mrOK;
  except on E: Exception do MessageDlg('Salvataggio catalogo non riuscito',E.Message,mtError,[mbOK],0); end;
end;
constructor TCatalogManagerForm.Create(TheOwner: TComponent);
var Tab: TTabSheet; Bar: TPanel; B: TButton; I: Integer;
begin
  inherited CreateNew(TheOwner); Caption:='Ferrum Machina - Catalogo'; Position:=poScreenCenter;
  ClientWidth:=900; ClientHeight:=600; Constraints.MinWidth:=650; Constraints.MinHeight:=400; Font.Name:='Tahoma'; Font.Size:=9;
  FStore:=TCatalogStore.Create(CatalogDirectory);
  try FStore.Load;
  except on E: Exception do begin
    if FileExistsUTF8(CatalogDirectory+'.fm-catalog-transaction.json') then begin
      if MessageDlg('Catalogo da recuperare',E.Message+LineEnding+'Ripristinare la versione precedente dalla transazione?',mtConfirmation,[mbYes,mbNo],0)<>mrYes then raise;
      FStore.Recover;
    end else begin
      if MessageDlg('Catalogo non valido',E.Message+LineEnding+'Tentare il ripristino dai tre backup validati?',mtConfirmation,[mbYes,mbNo],0)<>mrYes then raise;
      FStore.RestoreBackup;
    end;
  end; end;
  FStatus:=TLabel.Create(Self); FStatus.Parent:=Self; FStatus.AutoSize:=False; FStatus.Height:=36; FStatus.Align:=alBottom;
  FStatus.Caption:='I salvataggi saranno disponibili alla prossima apertura di una lavorazione. Le card salvate non vengono modificate.';
  FPages:=TPageControl.Create(Self); FPages.Parent:=Self; FPages.Align:=alClient;
  for I:=0 to 1 do begin
    Tab:=TTabSheet.Create(Self); Tab.PageControl:=FPages;
    if I=0 then Tab.Caption:='Comandi' else Tab.Caption:='Procedure standard';
    Bar:=TPanel.Create(Self); Bar.Parent:=Tab; Bar.Align:=alBottom; Bar.Height:=36;
    Button(Self,Bar,'Nuovo',@NewItem); Button(Self,Bar,'Modifica',@EditItem); Button(Self,Bar,'Duplica',@DuplicateItem); Button(Self,Bar,'Elimina',@DeleteItem);
    if I=0 then begin
      FSearch:=TEdit.Create(Self); FSearch.Parent:=Tab; FSearch.Align:=alTop; FSearch.OnChange:=@RefreshLists; FSearch.Hint:='Ricerca per titolo, descrizione o comando'; FSearch.ShowHint:=True;
      FCommands:=TListBox.Create(Self); FCommands.Parent:=Tab; FCommands.Align:=alClient; FCommands.MultiSelect:=True;
      FCommands.Style:=lbOwnerDrawFixed; FCommands.OnDrawItem:=@DrawItem;
    end else begin FProcedures:=TListBox.Create(Self); FProcedures.Parent:=Tab; FProcedures.Align:=alClient; FProcedures.MultiSelect:=True; end;
  end;
  Tab:=TTabSheet.Create(Self); Tab.PageControl:=FPages; Tab.Caption:='Importazione ed esportazione pacchetti';
  Bar:=TPanel.Create(Self); Bar.Parent:=Tab; Bar.Align:=alTop; Bar.Height:=40; Button(Self,Bar,'Importa FMP/JSON',@ImportPackage).Width:=180;
  Bar:=TPanel.Create(Self); Bar.Parent:=Tab; Bar.Align:=alTop; Bar.Height:=40;
  B:=Button(Self,Bar,'Esporta comandi selezionati',@ExportPackage); B.Width:=240; B.Tag:=0;
  B:=Button(Self,Bar,'Esporta procedure complete',@ExportPackage); B.Width:=240; B.Tag:=1;
  B:=Button(Self,Bar,'Esporta tutto',@ExportPackage); B.Tag:=2;
  FPages.ActivePageIndex:=0; RefreshLists(nil);
end;
destructor TCatalogManagerForm.Destroy;
begin FStore.Free; inherited Destroy; end;
procedure TCatalogManagerForm.RefreshLists(Sender: TObject);
var I: Integer; A: TJSONArray; O: TJSONObject; S: string;
begin
  if (FCommands=nil) or (FProcedures=nil) then Exit;
  FCommands.Items.BeginUpdate; FProcedures.Items.BeginUpdate;
  try
    FCommands.Items.Clear; FProcedures.Items.Clear; A:=CatalogArray(FStore.Data,False);
    for I:=0 to A.Count-1 do begin O:=TJSONObject(A[I]); S:=O.Get('title','')+' '+O.Get('description','')+' '+O.Get('command','');
      if (FSearch.Text='') or (Pos(UTF8LowerCase(FSearch.Text),UTF8LowerCase(S))>0) then
        FCommands.Items.AddObject(O.Get('title','')+' ['+O.Get('os_family','')+']',TObject(PtrInt(I)));
    end;
    A:=CatalogArray(FStore.Data,True); for I:=0 to A.Count-1 do begin O:=TJSONObject(A[I]); FProcedures.Items.AddObject(O.Get('name','')+' ['+O.Get('os_family','')+']',TObject(PtrInt(I))); end;
  finally FCommands.Items.EndUpdate; FProcedures.Items.EndUpdate; end;
end;
procedure TCatalogManagerForm.DrawItem(Control: TWinControl; Index: Integer; ARect: TRect; State: TOwnerDrawState);
begin DrawCommandList(FCommands,TJSONObject(CatalogArray(FStore.Data,False)[PtrInt(FCommands.Items.Objects[Index])]),Index,ARect,State); end;
procedure TCatalogManagerForm.OpenEditor(NewEntry, Duplicate: Boolean);
var IsProcedure: Boolean; List: TListBox; Source: TJSONObject; Editor: TCatalogEditor;
begin
  IsProcedure:=FPages.ActivePageIndex=1; if IsProcedure then List:=FProcedures else List:=FCommands;
  Source:=nil;
  if not NewEntry then begin if List.ItemIndex<0 then Exit; Source:=TJSONObject(CatalogArray(FStore.Data,IsProcedure)[PtrInt(List.Items.Objects[List.ItemIndex])]); end;
  Editor:=TCatalogEditor.CreateFor(FStore,IsProcedure,Source,Duplicate);
  try if Editor.ShowModal=mrOK then RefreshLists(nil); finally Editor.Free; end;
end;
procedure TCatalogManagerForm.NewItem(Sender: TObject); begin OpenEditor(True,False); end;
procedure TCatalogManagerForm.EditItem(Sender: TObject); begin OpenEditor(False,False); end;
procedure TCatalogManagerForm.DuplicateItem(Sender: TObject); begin OpenEditor(False,True); end;
procedure TCatalogManagerForm.DeleteItem(Sender: TObject);
var List: TListBox; IsProcedure: Boolean; O: TJSONObject; Refs: string;
begin
  IsProcedure:=FPages.ActivePageIndex=1; if IsProcedure then List:=FProcedures else List:=FCommands; if List.ItemIndex<0 then Exit;
  O:=TJSONObject(CatalogArray(FStore.Data,IsProcedure)[PtrInt(List.Items.Objects[List.ItemIndex])]);
  if not IsProcedure then begin Refs:=FStore.Dependents(O.Get('id','')); if Refs<>'' then begin MessageDlg('Eliminazione bloccata','Comando usato da:'+LineEnding+Refs,mtWarning,[mbOK],0); Exit; end; end;
  if MessageDlg('Elimina dal catalogo','Eliminare '+List.Items[List.ItemIndex]+'? Le card delle lavorazioni restano invariate.',mtConfirmation,[mbYes,mbNo],0)<>mrYes then Exit;
  try FStore.DeleteItem(O.Get('id',''),IsProcedure); RefreshLists(nil);
  except on E: Exception do MessageDlg('Eliminazione non riuscita',E.Message,mtError,[mbOK],0); end;
end;
procedure TCatalogManagerForm.ImportPackage(Sender: TObject);
var Dialog: TOpenDialog; Package,Candidate,Incoming,Existing: TJSONObject; Choices: TStringList;
  A: TJSONArray; Preview,Policy,Errors: string; K,I,Answer: Integer;
begin
  Dialog:=TOpenDialog.Create(Self); Package:=nil; Candidate:=nil; Choices:=TStringList.Create;
  try
    try
      Dialog.Filter:='Ferrum Machina Package (*.fmp;*.json)|*.fmp;*.json'; Dialog.Options:=[ofFileMustExist,ofNoChangeDir];
      if not Dialog.Execute then Exit; Package:=ReadCatalogPackage(Dialog.FileName); Preview:=FStore.Preview(Package); Errors:='';
      try Candidate:=FStore.Merge(Package,'keep'); except on E: Exception do Errors:=E.Message; end; FreeAndNil(Candidate);
      Answer:=ReviewDialog('Anteprima pacchetto',Preview+LineEnding+'Verifica con elementi esistenti mantenuti: '+Errors,
        'Mantieni esistenti','Aggiorna / esamina'); if Answer=mrCancel then Exit;
      if Answer=mrYes then Policy:='keep' else begin
        Answer:=ReviewDialog('Gestione conflitti',Preview,'Aggiorna tutti','Esamina singolarmente'); if Answer=mrCancel then Exit;
        if Answer=mrYes then Policy:='update' else Policy:='review';
      end;
      if Policy='review' then for K:=0 to 1 do begin A:=CatalogArray(Package,K=1);
        for I:=0 to A.Count-1 do begin Incoming:=TJSONObject(A[I]); Existing:=FindCatalogItem(FStore.Data,Incoming.Get('id',''),K=1);
          if (Existing<>nil) and not CatalogEquivalent(Existing,Incoming) then begin
            Answer:=ReviewDialog('Conflitto '+Incoming.Get('id',''),'ESISTENTE'+LineEnding+ItemText(Existing)+LineEnding+'PACCHETTO'+LineEnding+ItemText(Incoming),'Aggiorna','Mantieni');
            if Answer=mrCancel then Exit; if Answer=mrYes then Choices.Values[Incoming.Get('id','')]:='update' else Choices.Values[Incoming.Get('id','')]:='keep';
          end;
        end;
      end;
      Candidate:=FStore.Merge(Package,Policy,Choices); FStore.Save(Candidate); RefreshLists(nil); FStatus.Caption:='Pacchetto importato: '+Package.Get('name','');
    except on E: Exception do MessageDlg('Importazione bloccata',E.Message,mtError,[mbOK],0); end;
  finally Candidate.Free; Package.Free; Choices.Free; Dialog.Free; end;
end;
procedure TCatalogManagerForm.ExportPackage(Sender: TObject);
var Dialog: TSaveDialog; CommandIDs,ProcedureIDs: TStringList; P: TJSONObject; I,Mode: Integer; PackageName,Version: string;
begin
  Mode:=TButton(Sender).Tag; CommandIDs:=TStringList.Create; ProcedureIDs:=TStringList.Create; P:=nil; Dialog:=TSaveDialog.Create(Self);
  try
    try
      if Mode=0 then for I:=0 to FCommands.Count-1 do if FCommands.Selected[I] then CommandIDs.Add(TJSONObject(CatalogArray(FStore.Data,False)[PtrInt(FCommands.Items.Objects[I])]).Get('id',''));
      if Mode=1 then for I:=0 to FProcedures.Count-1 do if FProcedures.Selected[I] then ProcedureIDs.Add(TJSONObject(CatalogArray(FStore.Data,True)[PtrInt(FProcedures.Items.Objects[I])]).Get('id',''));
      if (Mode<>2) and (CommandIDs.Count+ProcedureIDs.Count=0) then raise Exception.Create('Selezionare gli elementi nella relativa sezione (Ctrl per selezione multipla)');
      PackageName:='Catalogo Ferrum Machina'; Version:='1.0'; if not InputQuery('Esporta pacchetto','Nome del pacchetto',PackageName) then Exit;
      if not InputQuery('Esporta pacchetto','Versione',Version) then Exit;
      P:=FStore.ExportPackage(CommandIDs,ProcedureIDs,Mode=2,PackageName,Version);
      Dialog.Filter:='Ferrum Machina Package (*.fmp)|*.fmp|JSON (*.json)|*.json'; Dialog.DefaultExt:='fmp'; Dialog.FileName:='catalogo.fmp'; Dialog.Options:=[ofOverwritePrompt,ofNoChangeDir];
      if Dialog.Execute then begin WriteCatalogPackage(Dialog.FileName,P); FStatus.Caption:='Pacchetto esportato: '+Dialog.FileName; end;
    except on E: Exception do MessageDlg('Esportazione non riuscita',E.Message,mtError,[mbOK],0); end;
  finally Dialog.Free; P.Free; CommandIDs.Free; ProcedureIDs.Free; end;
end;
end.
