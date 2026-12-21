unit fm_workspace;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes, SysUtils, Forms, Controls, StdCtrls, ExtCtrls, Graphics, Types,
  fpjson, fm_jobs, fm_board_data, fm_catalog, fm_execution;
type
  TWorkspaceForm = class;
  TDragPreview = class(TCustomControl)
  private
    FAllowed, FHasTarget: Boolean;
    FLastFrame, FLastTarget: TRect;
  protected
    procedure Paint; override;
  public
    constructor Create(TheOwner: TComponent); override;
    procedure ShowTarget(const Frame, Target: TRect; Allowed: Boolean);
  end;
  TCircleButton = class(TCustomControl)
  private FDocument: Boolean;
  protected
    procedure Paint; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor Create(TheOwner: TComponent); override;
    property DocumentIcon: Boolean read FDocument write FDocument;
    property OnClick;
    property Color;
  end;
  TCommandCard = class(TPanel)
  private
    FWorkspace: TWorkspaceForm;
    FID: string;
    FCommand: TMemo;
    FStatus: TLabel;
    FHeader: TPanel;
    FCompactButton, FRemoveButton, FExecuteButton, FCopyButton: TButton;
    FCategory, FDescription, FMetadata: TLabel;
    FNotesButton, FStatesButton: TCircleButton;
    procedure CompactClick(Sender: TObject);
    procedure CommandChanged(Sender: TObject);
    procedure CopyClick(Sender: TObject);
    procedure ExecuteClick(Sender: TObject);
    procedure NotesClick(Sender: TObject);
    procedure StatusClick(Sender: TObject);
    procedure RemoveClick(Sender: TObject);
    procedure DragDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,Y: Integer);
    procedure DragMove(Sender: TObject; Shift: TShiftState; X,Y: Integer);
    procedure DragUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,Y: Integer);
    procedure HeaderKey(Sender: TObject; var Key: Word; Shift: TShiftState);
  public
    constructor CreateForCard(Workspace: TWorkspaceForm; Data: TJSONObject);
    procedure RefreshStatus;
    procedure RefreshLayout;
    property InstanceID: string read FID;
    property CommandMemo: TMemo read FCommand;
  end;
  TWorkspaceForm = class(TForm)
  private
    FJob: TJob;
    FModel: TBoardModel;
    FCatalog: TCatalog;
    FCardControls: TList;
    FLoading, FReturnToMenu, FDragging, FExecuting: Boolean;
    FHeader, FGeneral, FInspector, FBottom: TPanel;
    FCatalogSplitter: TSplitter;
    FPreferredCatalogHeight: Integer;
    FDescription: TEdit;
    FGeneralNotes, FHistory, FIndividualNotes: TMemo;
    FClock, FSaveStatus, FInspectorTitle: TLabel;
    FSearch: TEdit; FResults, FProcedures: TListBox;
    FImportOne, FImportGroup: TButton;
    FResultInfo, FProcedureInfo: TLabel;
    FStates: TRadioGroup; FUndo: TButton;
    FSaveTimer, FClockTimer: TTimer;
    FSurface: TScrollBox;
    FSelectedID: string;
    FDragCard: TCommandCard; FDragStart: TPoint;
    FOldX, FOldY, FDropX, FDropY: Integer;
    FDropScrollX, FDropScrollY: Integer;
    FPreview: TDragPreview;
    FDragTimer: TTimer;
    procedure PreviewTick(Sender: TObject);
    procedure RefreshPreview;
    procedure Deactivated(Sender: TObject);
    procedure Edited(Sender: TObject);
    procedure Changed;
    procedure Autosave(Sender: TObject);
    procedure ClockTick(Sender: TObject);
    procedure Closing(Sender: TObject; var CanClose: Boolean);
    procedure ReturnClick(Sender: TObject);
    procedure ExportClick(Sender: TObject);
    procedure GeneralClick(Sender: TObject);
    procedure GeneralResize(Sender: TObject);
    procedure BottomResize(Sender: TObject);
    procedure ResizePanels(Sender: TObject);
    procedure CatalogSplitterResize(Sender: TObject; var NewSize: Integer; var Accept: Boolean);
    procedure CatalogSplitterMoved(Sender: TObject);
    function MaxCatalogHeight: Integer;
    procedure SearchChanged(Sender: TObject);
    procedure CatalogSelection(Sender: TObject);
    procedure DrawCatalogItem(Control: TWinControl; Index: Integer; ARect: TRect; State: TOwnerDrawState);
    procedure ImportOne(Sender: TObject);
    procedure ImportGroup(Sender: TObject);
    procedure UndoClick(Sender: TObject);
    procedure StatesChanged(Sender: TObject);
    procedure IndividualChanged(Sender: TObject);
    procedure HideInspector(Sender: TObject);
    procedure ImportDefinitions(Definitions: TJSONArray; ProcedureData: TJSONObject = nil);
    procedure ExecuteCard(Card: TCommandCard);
    procedure RebuildAsync(Data: PtrInt);
  public
    constructor CreateForJob(TheOwner: TComponent; Job: TJob);
    destructor Destroy; override;
    procedure RebuildCards;
    function SavePending: Boolean;
    procedure ShowDetails(const ID: string; Notes: Boolean);
    procedure BeginDragCard(Card: TCommandCard; X,Y: Integer);
    procedure UpdateDragCard(X,Y: Integer);
    procedure EndDragCard;
    procedure CancelDrag;
    property Model: TBoardModel read FModel;
    property Surface: TScrollBox read FSurface;
    property ReturnToMenu: Boolean read FReturnToMenu;
  end;
implementation
uses Dialogs, Clipbrd, LCLType, LCLIntf, fm_identity, fm_storage, fm_export, fm_script_files, Math, LazUTF8;

const
  HeaderHeight = 128;
  ExpandedHeaderHeight = 288;
  MinCatalogHeight = 156;
  MinBoardHeight = 150; // Includes the scroll box margins.
  SplitterHeight = 8;

constructor TDragPreview.Create(TheOwner: TComponent);
begin
  inherited Create(TheOwner);
  Visible:=False; Enabled:=False; TabStop:=False;
end;
procedure TDragPreview.Paint;
begin
  if FAllowed then Canvas.Brush.Color:=RGBToColor(0,140,0)
  else Canvas.Brush.Color:=RGBToColor(210,0,0);
  Canvas.FillRect(ClientRect); // Il ritaglio della finestra contiene soltanto il bordo.
end;
procedure TDragPreview.ShowTarget(const Frame, Target: TRect; Allowed: Boolean);
var Border, Inner, Clip: HRGN;
begin
  if Visible and FHasTarget and EqualRect(Frame,FLastFrame) and
    EqualRect(Target,FLastTarget) and (Allowed=FAllowed) then Exit;
  FHasTarget:=False;
  Border:=LCLIntf.CreateRectRgn(Target.Left,Target.Top,Target.Right,Target.Bottom);
  Inner:=LCLIntf.CreateRectRgn(Target.Left+3,Target.Top+3,Target.Right-3,Target.Bottom-3);
  Clip:=LCLIntf.CreateRectRgn(0,0,Frame.Right-Frame.Left,Frame.Bottom-Frame.Top);
  try
    if (Border=0) or (Inner=0) or (Clip=0) then begin Hide; Exit; end;
    LCLIntf.CombineRgn(Border,Border,Inner,RGN_DIFF);
    LCLIntf.CombineRgn(Border,Border,Clip,RGN_AND);
    SetBounds(Frame.Left,Frame.Top,Frame.Right-Frame.Left,Frame.Bottom-Frame.Top);
    // SetWindowRgn trasferisce la proprietà del bordo al sistema, anche quando è vuoto.
    if LCLIntf.SetWindowRgn(Handle,Border,True)=0 then begin Hide; Exit; end;
    Border:=0;
    FAllowed:=Allowed; FLastFrame:=Frame; FLastTarget:=Target; FHasTarget:=True;
    Show; BringToFront; Invalidate;
  finally
    if Border<>0 then LCLIntf.DeleteObject(Border);
    if Inner<>0 then LCLIntf.DeleteObject(Inner);
    if Clip<>0 then LCLIntf.DeleteObject(Clip);
  end;
end;

constructor TCircleButton.Create(TheOwner: TComponent);
begin
  inherited Create(TheOwner); Width := 32; Height := 32; TabStop := True;
  Cursor := crHandPoint;
end;
procedure TCircleButton.Paint;
var R: TRect; C: TColor;
begin
  if Enabled then C := clBlack else C := RGBToColor(110,110,110);
  Canvas.Brush.Color:=Color; Canvas.FillRect(ClientRect);
  Canvas.Brush.Color := clWhite; Canvas.Pen.Color := C;
  Canvas.Ellipse(1,1,Width-2,Height-2);
  if FDocument then begin
    Canvas.Rectangle(Width div 2-6,7,Width div 2+6,Height-7);
    Canvas.Line(Width div 2-3,12,Width div 2+3,12);
    Canvas.Line(Width div 2-3,16,Width div 2+3,16);
    Canvas.Line(Width div 2-3,20,Width div 2+3,20);
  end else begin
    Canvas.Font.Color := C; Canvas.Font.Name := 'Tahoma'; Canvas.Font.Size := 9;
    R := Rect(0,0,Width,Height);
    Canvas.TextRect(R,(Width-Canvas.TextWidth(Caption)) div 2,(Height-Canvas.TextHeight(Caption)) div 2,Caption);
  end;
  if Focused then begin R := Rect(5,5,Width-5,Height-5); Canvas.DrawFocusRect(R); end;
end;
procedure TCircleButton.KeyDown(var Key: Word; Shift: TShiftState);
begin inherited KeyDown(Key,Shift); if (Key=VK_SPACE) or (Key=VK_RETURN) then begin Click; Key:=0; end; end;

function LabelAt(Owner: TComponent; Parent: TWinControl; const Text: string;
  X,Y,W,H: Integer; Color: TColor = clBlack): TLabel;
begin
  Result := TLabel.Create(Owner); Result.Parent := Parent; Result.AutoSize := False;
  Result.SetBounds(X,Y,W,H); Result.Caption := Text; Result.WordWrap := True;
  Result.Font.Color := Color; Result.Transparent := True;
end;
function ButtonAt(Owner: TComponent; Parent: TWinControl; const Text: string;
  X,Y,W,H: Integer; Handler: TNotifyEvent): TButton;
begin
  Result := TButton.Create(Owner); Result.Parent := Parent; Result.Caption := Text;
  Result.SetBounds(X,Y,W,H); Result.OnClick := Handler;
end;
function ConfirmExecution(const Reasons, Command: string): Boolean;
var Dialog: TForm; Memo: TMemo; Footer: TPanel; Button: TButton;
begin
  Dialog:=TForm.CreateNew(nil);
  try
    Dialog.Caption:='Conferma comando effettivo'; Dialog.Position:=poScreenCenter;
    Dialog.ClientWidth:=640; Dialog.ClientHeight:=400; Dialog.Constraints.MinWidth:=400; Dialog.Constraints.MinHeight:=260;
    Footer:=TPanel.Create(Dialog); Footer.Parent:=Dialog; Footer.BevelOuter:=bvNone; Footer.Height:=44; Footer.Align:=alBottom;
    Button:=TButton.Create(Dialog); Button.Parent:=Footer; Button.Caption:='Annulla'; Button.Align:=alRight; Button.Width:=100; Button.ModalResult:=mrCancel; Button.Cancel:=True;
    Button:=TButton.Create(Dialog); Button.Parent:=Footer; Button.Caption:='Confermo ed eseguo'; Button.Align:=alRight; Button.Width:=160; Button.ModalResult:=mrYes;
    Memo:=TMemo.Create(Dialog); Memo.Parent:=Dialog; Memo.Align:=alClient; Memo.ReadOnly:=True;
    Memo.ScrollBars:=ssBoth; Memo.WordWrap:=False;
    Memo.Text:=Reasons+LineEnding+'COMANDO EFFETTIVO:'+LineEnding+Command;
    Result:=Dialog.ShowModal=mrYes;
  finally Dialog.Free; end;
end;

constructor TCommandCard.CreateForCard(Workspace: TWorkspaceForm; Data: TJSONObject);
var Category: TLabel; B: TButton; Badge: TCircleButton; Index: Integer; TextColor: TColor;
begin
  inherited Create(Workspace);
  FWorkspace := Workspace; FID := Data.Get('instance_id',''); Parent := Workspace.Surface;
  BevelOuter := bvNone; ParentBackground := False;
  Index := CategoryIndex(Data.Get('category','')); Color := CategoryColors[Index];
  TextColor := clBlack; if Index = 5 then TextColor := clWhite;
  Font.Name := 'Tahoma'; Font.Size := 9;
  SetBounds(TJSONObject(Data.Find('position')).Get('x',0),
    TJSONObject(Data.Find('position')).Get('y',0),CardWidth,CardHeight);
  Anchors := [akLeft,akTop];
  FHeader := TPanel.Create(Self); FHeader.Parent := Self; FHeader.BevelOuter := bvNone;
  FHeader.ParentBackground := False; FHeader.Color := Color; FHeader.SetBounds(0,0,CardWidth,28);
  FHeader.TabStop := True; FHeader.Cursor := crSizeAll;
  FHeader.Caption:=Data.Get('title',''); FHeader.Alignment:=taLeftJustify;
  FHeader.Font.Style:=[fsBold]; FHeader.Font.Color:=TextColor; FHeader.BorderWidth:=4;
  FHeader.Name:='CardHeader'; FHeader.OnMouseDown:=@DragDown;
  FHeader.OnMouseMove:=@DragMove; FHeader.OnMouseUp:=@DragUp;
  FHeader.OnKeyDown := @HeaderKey;
  B := ButtonAt(Self,FHeader,'×',CardWidth-28,2,24,24,@RemoveClick);
  B.Hint := 'Rimuovi card (con conferma)'; B.ShowHint := True;
  FRemoveButton:=B;
  FCompactButton:=ButtonAt(Self,FHeader,'-',CardWidth-56,2,24,24,@CompactClick);
  FCompactButton.ShowHint:=True;
  Category := LabelAt(Self,Self,CategoryNames[Index],12,32,CardWidth-24,18,TextColor);
  if Pos('demo-',Data.Get('command_id',''))=1 then Category.Caption:=UTF8String('DEMO · ')+Category.Caption;
  FCategory:=Category;
  Category.Font.Size := 8;
  FCommand := TMemo.Create(Self); FCommand.Parent := Self;
  FCommand.SetBounds(12,54,CardWidth-24,56); FCommand.ScrollBars := ssBoth; FCommand.WordWrap := False;
  FCommand.Font.Name := 'Courier New'; FCommand.Font.Size := 9;
  FCommand.Color := clWhite; FCommand.Font.Color := clBlack;
  FCommand.Text := Data.Get('current_command',''); FCommand.OnChange := @CommandChanged;
  B := ButtonAt(Self,Self,'Esegui',12,116,90,26,@ExecuteClick);
  B.Enabled:=(Data.Get('os_family','')='Windows') and (Data.Find('os_versions')<>nil) and (Data.Find('risk')<>nil);
  {$IFNDEF MSWINDOWS}B.Enabled:=False;{$ENDIF}
  FExecuteButton:=B;
  if B.Enabled then B.Hint:='Esecuzione esplicita sulla macchina corrente, con controlli preventivi'
  else B.Hint:='Esecuzione non disponibile per card Mac/DEMO o prive dei metadati.';
  B.ShowHint := True;
  FCopyButton:=ButtonAt(Self,Self,'Copia',110,116,80,26,@CopyClick);
  FDescription:=LabelAt(Self,Self,Data.Get('description',''),12,148,CardWidth-24,50,TextColor);
  FDescription.Font.Size:=8;
  FMetadata:=LabelAt(Self,Self,'Terminale: '+Data.Get('terminal','')+'  |  Admin: '+BoolToStr(Data.Get('requires_admin',False),True),
    12,202,CardWidth-24,18,TextColor); FMetadata.Font.Size:=8;
  FStatus := LabelAt(Self,Self,'',12,222,CardWidth-24,22,TextColor); FStatus.Font.Style := [fsBold];
  Badge := TCircleButton.Create(Self); Badge.Parent := Self; Badge.SetBounds(12,248,28,28);
  Badge.Color:=Color;
  Badge.Caption := 'N'; Badge.Hint := 'Apri/chiudi note della card'; Badge.ShowHint := True;
  Badge.OnClick := @NotesClick;
  FNotesButton:=Badge;
  Badge := TCircleButton.Create(Self); Badge.Parent := Self; Badge.SetBounds(CardWidth-40,248,28,28);
  Badge.Color:=Color;
  Badge.Caption := 'v'; Badge.Hint := 'Apri/chiudi selezione esito manuale'; Badge.ShowHint := True;
  Badge.OnClick := @StatusClick;
  FStatesButton:=Badge;
  RefreshStatus; RefreshLayout;
end;
procedure TCommandCard.RefreshLayout;
var Compact: Boolean;
begin
  Compact:=IsCardCompact(FWorkspace.Model.FindCard(FID));
  Height:=EffectiveCardHeight(FWorkspace.Model.FindCard(FID));
  FCategory.Visible:=not Compact; FDescription.Visible:=not Compact;
  FMetadata.Visible:=not Compact; FStatus.Visible:=not Compact;
  FNotesButton.Visible:=not Compact; FStatesButton.Visible:=not Compact;
  FRemoveButton.Visible:=not Compact;
  if Compact then begin
    FCommand.Top:=36; FExecuteButton.Top:=98; FCopyButton.Top:=98;
    FCompactButton.Left:=CardWidth-28; FCompactButton.Caption:='+';
    FCompactButton.Hint:='Espandi card';
  end else begin
    FCommand.Top:=54; FExecuteButton.Top:=116; FCopyButton.Top:=116;
    FCompactButton.Left:=CardWidth-56; FCompactButton.Caption:='-';
    FCompactButton.Hint:='Compatta card';
  end;
end;
procedure TCommandCard.CompactClick(Sender: TObject);
var Compact: Boolean;
begin
  Compact:=not IsCardCompact(FWorkspace.Model.FindCard(FID));
  if not FWorkspace.Model.SetCompact(FID,Compact) then begin
    MessageDlg('Espansione non disponibile','Lo spazio è occupato. Spostare la card che lo occupa e riprovare.',mtInformation,[mbOK],0);
    Exit;
  end;
  if Compact and (FWorkspace.FSelectedID=FID) then FWorkspace.HideInspector(nil);
  RefreshLayout; FWorkspace.Changed;
end;
procedure TCommandCard.RefreshStatus;
begin FStatus.Caption := StatusNames[StatusIndex(FWorkspace.Model.FindCard(FID).Get('status',''))]; end;
procedure TCommandCard.CommandChanged(Sender: TObject);
begin if FWorkspace.FLoading then Exit; FWorkspace.Model.SetCommand(FID,FCommand.Text); FWorkspace.Changed; end;
procedure TCommandCard.CopyClick(Sender: TObject);
begin
  try Clipboard.AsText := FCommand.Text;
  except on E: Exception do MessageDlg('Copia non riuscita',E.Message,mtError,[mbOK],0); end;
end;
procedure TCommandCard.ExecuteClick(Sender: TObject);
begin FWorkspace.ExecuteCard(Self); end;
procedure TCommandCard.NotesClick(Sender: TObject); begin FWorkspace.ShowDetails(FID,True); end;
procedure TCommandCard.StatusClick(Sender: TObject); begin FWorkspace.ShowDetails(FID,False); end;
procedure TCommandCard.RemoveClick(Sender: TObject);
begin
  if MessageDlg('Rimuovi card','Rimuovere questa card? Puoi annullare l’ultima rimozione.',mtConfirmation,[mbYes,mbNo],0) <> mrYes then Exit;
  FWorkspace.Model.RemoveCard(FID); FWorkspace.HideInspector(nil);
  // La card corrente viene liberata dopo il ritorno dal click tramite callback asincrona.
  Application.QueueAsyncCall(@FWorkspace.RebuildAsync,0);
  FWorkspace.Changed;
end;
procedure TCommandCard.DragDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,Y: Integer);
begin if Button<>mbLeft then Exit; FHeader.SetFocus; FWorkspace.BeginDragCard(Self,X,Y); SetCaptureControl(FHeader); end;
procedure TCommandCard.DragMove(Sender: TObject; Shift: TShiftState; X,Y: Integer);
begin if FWorkspace.FDragging then FWorkspace.UpdateDragCard(X,Y); end;
procedure TCommandCard.DragUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X,Y: Integer);
begin
  if (Button<>mbLeft) or not FWorkspace.FDragging then Exit;
  FWorkspace.UpdateDragCard(X,Y); FWorkspace.EndDragCard; SetCaptureControl(nil);
end;
procedure TCommandCard.HeaderKey(Sender: TObject; var Key: Word; Shift: TShiftState);
var X,Y: Integer;
begin
  if Key=VK_ESCAPE then begin FWorkspace.CancelDrag; Key:=0; Exit; end;
  X:=Left; Y:=Top;
  case Key of VK_LEFT:Dec(X,BoardGrid); VK_RIGHT:Inc(X,BoardGrid);
    VK_UP:Dec(Y,BoardGrid); VK_DOWN:Inc(Y,BoardGrid); else Exit; end;
  if FWorkspace.Model.MoveCard(FID,X,Y) then begin
    SetBounds(SnapBoard(X),SnapBoard(Y),CardWidth,EffectiveCardHeight(FWorkspace.Model.FindCard(FID)));
    FWorkspace.Changed;
  end;
  Key:=0;
end;

constructor TWorkspaceForm.CreateForJob(TheOwner: TComponent; Job: TJob);
var D: TJSONObject; LeftHeader, RightHeader, LeftBottom, RightBottom, GroupNotes, GroupHistory: TPanel;
  L: TLabel; B: TButton; ExportButton: TCircleButton; I: Integer;
begin
  inherited CreateNew(TheOwner); FLoading:=True; FJob:=Job;
  D:=Job.Document; try FModel:=TBoardModel.Create(D); finally D.Free; end;
  FCatalog:=TCatalog.Create; FCatalog.Load(CatalogDirectory);
  FCardControls:=TList.Create;
  Caption:=ApplicationName+UTF8String(' — Lavorazione ')+Job.Number; Position:=poScreenCenter; ShowInTaskBar:=stAlways;
  Font.Name:='Tahoma'; Font.Size:=9; Color:=RGBToColor(244,244,244);
  ClientWidth:=Min(1240,Screen.WorkAreaWidth-48); ClientHeight:=Min(960,Screen.WorkAreaHeight-80);
  Constraints.MinWidth:=800; Constraints.MinHeight:=520;
  FHeader:=TPanel.Create(Self); FHeader.Parent:=Self; FHeader.BevelOuter:=bvNone;
  FHeader.SetBounds(0,0,ClientWidth,HeaderHeight); FHeader.Align:=alTop;
  RightHeader:=TPanel.Create(Self); RightHeader.Parent:=FHeader; RightHeader.BevelOuter:=bvNone;
  RightHeader.SetBounds(ClientWidth-320,0,320,128); RightHeader.Align:=alRight;
  FClock:=LabelAt(Self,RightHeader,'',8,8,180,22); FClock.Font.Style:=[fsBold]; FClock.Font.Size:=12;
  LabelAt(Self,RightHeader,'Lavorazione: '+Job.Number,8,34,244,18);
  LabelAt(Self,RightHeader,Job.Device+'  |  '+Job.Family+' '+Job.Version,8,55,300,36);
  ExportButton:=TCircleButton.Create(Self); ExportButton.Parent:=RightHeader; ExportButton.SetBounds(280,5,32,32);
  ExportButton.DocumentIcon:=True; ExportButton.Caption:='TXT'; ExportButton.OnClick:=@ExportClick;
  ExportButton.Hint:='Esporta il riepilogo TXT nella cartella della lavorazione'; ExportButton.ShowHint:=True;
  LabelAt(Self,RightHeader,'TXT',264,38,52,14,clGray).Font.Size:=7;
  FSaveStatus:=LabelAt(Self,RightHeader,'Salvato',8,98,184,26);
  ButtonAt(Self,RightHeader,'Torna al menu',196,94,116,28,@ReturnClick);
  LeftHeader:=TPanel.Create(Self); LeftHeader.Parent:=FHeader; LeftHeader.BevelOuter:=bvNone;
  LeftHeader.SetBounds(0,0,ClientWidth-320,128); LeftHeader.Align:=alClient;
  LeftHeader.BorderSpacing.Left:=12; LeftHeader.BorderSpacing.Right:=12; LeftHeader.BorderSpacing.Top:=8;
  L:=TLabel.Create(Self); L.Parent:=LeftHeader; L.Caption:='Breve descrizione del problema'; L.AutoSize:=False; L.Height:=20; L.Align:=alTop;
  L.Name:='ProblemLabel';
  FDescription:=TEdit.Create(Self); FDescription.Parent:=LeftHeader; FDescription.Name:='WorkspaceDescription';
  FDescription.Text:=Job.Description; FDescription.Top:=20; FDescription.Align:=alTop; FDescription.OnChange:=@Edited;
  B:=TButton.Create(Self); B.Parent:=LeftHeader; B.Caption:='Cronologia e note generali';
  B.Top:=48; B.Height:=28; B.Align:=alTop; B.BorderSpacing.Top:=6; B.OnClick:=@GeneralClick;
  FGeneral:=TPanel.Create(Self); FGeneral.Parent:=LeftHeader; FGeneral.BevelOuter:=bvNone;
  FGeneral.Align:=alClient; FGeneral.Visible:=False; FGeneral.OnResize:=@GeneralResize;
  GroupNotes:=TPanel.Create(Self); GroupNotes.Parent:=FGeneral; GroupNotes.Name:='GeneralNotesGroup';
  GroupNotes.BevelOuter:=bvNone; GroupNotes.Align:=alLeft;
  L:=TLabel.Create(Self); L.Parent:=GroupNotes; L.Caption:='Note generali'; L.AutoSize:=False; L.Height:=20; L.Align:=alTop;
  FGeneralNotes:=TMemo.Create(Self); FGeneralNotes.Parent:=GroupNotes; FGeneralNotes.Name:='GeneralNotes';
  FGeneralNotes.Text:=Job.Notes; FGeneralNotes.Align:=alClient; FGeneralNotes.ScrollBars:=ssVertical; FGeneralNotes.OnChange:=@Edited;
  GroupHistory:=TPanel.Create(Self); GroupHistory.Parent:=FGeneral; GroupHistory.BevelOuter:=bvNone;
  GroupHistory.Align:=alClient; GroupHistory.BorderSpacing.Left:=8;
  L:=TLabel.Create(Self); L.Parent:=GroupHistory; L.Caption:='Cronologia (sola lettura)'; L.AutoSize:=False; L.Height:=20; L.Align:=alTop;
  FHistory:=TMemo.Create(Self); FHistory.Parent:=GroupHistory; FHistory.ReadOnly:=True;
  FHistory.Align:=alClient; FHistory.ScrollBars:=ssBoth; FHistory.WordWrap:=False; FHistory.Text:=FModel.HistoryText;

  FBottom:=TPanel.Create(Self); FBottom.Parent:=Self; FBottom.BevelOuter:=bvNone;
  FBottom.SetBounds(0,ClientHeight-MinCatalogHeight,ClientWidth,MinCatalogHeight);
  FBottom.Constraints.MinHeight:=MinCatalogHeight;
  FBottom.Align:=alBottom; FBottom.OnResize:=@BottomResize;
  FCatalogSplitter:=TSplitter.Create(Self);
  FCatalogSplitter.Align:=alBottom;
  FCatalogSplitter.SetBounds(0,FBottom.Top-SplitterHeight,ClientWidth,SplitterHeight);
  FCatalogSplitter.MinSize:=MinCatalogHeight;
  FCatalogSplitter.AutoSnap:=False;
  FCatalogSplitter.Beveled:=True;
  FCatalogSplitter.Hint:='Trascina per ridimensionare il catalogo';
  FCatalogSplitter.ShowHint:=True;
  FCatalogSplitter.OnCanResize:=@CatalogSplitterResize;
  FCatalogSplitter.OnMoved:=@CatalogSplitterMoved;
  FCatalogSplitter.Parent:=Self;
  LeftBottom:=TPanel.Create(Self); LeftBottom.Parent:=FBottom; LeftBottom.Name:='ProceduresGroup';
  LeftBottom.BevelOuter:=bvNone; LeftBottom.Align:=alLeft; LeftBottom.BorderSpacing.Around:=8;
  L:=TLabel.Create(Self); L.Parent:=LeftBottom; L.Caption:='LAVORAZIONI STANDARD'; L.AutoSize:=False; L.Height:=20; L.Align:=alTop;
  B:=TButton.Create(Self); B.Parent:=LeftBottom; B.Caption:='Importa'; B.Height:=28; B.Align:=alBottom; B.OnClick:=@ImportGroup; FImportGroup:=B;
  FProcedureInfo:=TLabel.Create(Self); FProcedureInfo.Parent:=LeftBottom; FProcedureInfo.AutoSize:=False;
  FProcedureInfo.Height:=30; FProcedureInfo.WordWrap:=True; FProcedureInfo.Align:=alBottom; FProcedureInfo.ShowHint:=True;
  FProcedures:=TListBox.Create(Self); FProcedures.Parent:=LeftBottom; FProcedures.Align:=alClient;
  FProcedures.Style:=lbOwnerDrawFixed; FProcedures.OnDrawItem:=@DrawCatalogItem; FProcedures.OnClick:=@CatalogSelection;
  for I:=0 to FCatalog.ProcedureCount-1 do
    if FCatalog.StandardProcedure(I).Get('os_family','')=Job.Family then
      FProcedures.Items.AddObject(FCatalog.StandardProcedure(I).Get('name',''),TObject(PtrInt(I)));
  if FProcedures.Items.Count>0 then FProcedures.ItemIndex:=0;
  RightBottom:=TPanel.Create(Self); RightBottom.Parent:=FBottom; RightBottom.BevelOuter:=bvNone;
  RightBottom.Align:=alClient; RightBottom.BorderSpacing.Around:=8;
  L:=TLabel.Create(Self); L.Parent:=RightBottom; L.Caption:='RICERCA COMANDO'; L.AutoSize:=False; L.Height:=20; L.Align:=alTop;
  FSearch:=TEdit.Create(Self); FSearch.Parent:=RightBottom; FSearch.Clear; FSearch.Top:=20; FSearch.Align:=alTop; FSearch.OnChange:=@SearchChanged;
  B:=TButton.Create(Self); B.Parent:=RightBottom; B.Caption:='Importa selezionata'; B.Align:=alBottom; B.Height:=28; B.OnClick:=@ImportOne; FImportOne:=B;
  FResultInfo:=TLabel.Create(Self); FResultInfo.Parent:=RightBottom; FResultInfo.AutoSize:=False;
  FResultInfo.Height:=30; FResultInfo.WordWrap:=True; FResultInfo.Align:=alBottom; FResultInfo.ShowHint:=True;
  FResults:=TListBox.Create(Self); FResults.Parent:=RightBottom; FResults.Align:=alClient;
  FResults.Name:='CatalogResults'; FResults.Style:=lbOwnerDrawFixed;
  FResults.OnDrawItem:=@DrawCatalogItem; FResults.OnClick:=@CatalogSelection;
  FResults.Top:=50;

  FInspector:=TPanel.Create(Self); FInspector.Parent:=Self; FInspector.BevelOuter:=bvNone;
  FInspector.Width:=300; FInspector.Align:=alRight; FInspector.Visible:=False; FInspector.BorderSpacing.Around:=8;
  FInspectorTitle:=TLabel.Create(Self); FInspectorTitle.Parent:=FInspector; FInspectorTitle.AutoSize:=False;
  FInspectorTitle.Height:=48; FInspectorTitle.Align:=alTop; FInspectorTitle.WordWrap:=True;
  B:=TButton.Create(Self); B.Parent:=FInspector; B.Caption:='Chiudi dettagli card'; B.Align:=alBottom; B.Height:=28; B.OnClick:=@HideInspector;
  FStates:=TRadioGroup.Create(Self); FStates.Parent:=FInspector; FStates.Caption:='Esito manuale';
  FStates.Height:=140; FStates.Align:=alBottom; for I:=0 to 3 do FStates.Items.Add(StatusNames[I]);
  FStates.OnClick:=@StatesChanged;
  FIndividualNotes:=TMemo.Create(Self); FIndividualNotes.Parent:=FInspector;
  FIndividualNotes.Name:='IndividualNotes'; FIndividualNotes.Align:=alClient; FIndividualNotes.ScrollBars:=ssVertical;
  FIndividualNotes.OnChange:=@IndividualChanged;
  FSurface:=TScrollBox.Create(Self); FSurface.Parent:=Self; FSurface.Name:='WorkSurface';
  FSurface.Align:=alClient; FSurface.BorderSpacing.Around:=8; FSurface.AutoScroll:=True;
  FSurface.Color:=RGBToColor(250,250,250);
  FPreview:=TDragPreview.Create(Self); FPreview.Parent:=Self;
  FDragTimer:=TTimer.Create(Self); FDragTimer.Enabled:=False; FDragTimer.Interval:=50;
  FDragTimer.OnTimer:=@PreviewTick;
  FUndo:=ButtonAt(Self,LeftBottom,'Annulla ultima rimozione',0,0,180,28,@UndoClick);
  FUndo.Align:=alBottom; FUndo.Enabled:=FModel.CanUndo;
  FSaveTimer:=TTimer.Create(Self); FSaveTimer.Enabled:=False; FSaveTimer.Interval:=800; FSaveTimer.OnTimer:=@Autosave;
  FClockTimer:=TTimer.Create(Self); FClockTimer.Enabled:=False; FClockTimer.Interval:=1000; FClockTimer.OnTimer:=@ClockTick;
  ClockTick(nil); FClockTimer.Enabled:=True;
  OnCloseQuery:=@Closing;
  OnDeactivate:=@Deactivated;
  OnResize:=@ResizePanels;
  ResizePanels(nil);
  FLoading:=False; BottomResize(nil); GeneralResize(nil); SearchChanged(nil); RebuildCards;
  if FCatalog.Issues.Count>0 then MessageDlg('Catalogo: problemi di caricamento',
    FCatalog.Issues.Text+LineEnding+UTF8String('I file non validi sono esclusi. Le card già salvate restano disponibili.'),mtWarning,[mbOK],0);
end;
destructor TWorkspaceForm.Destroy;
begin
  FLoading:=True;
  CancelDrag;
  Application.RemoveAsyncCalls(Self);
  if FSaveTimer<>nil then FSaveTimer.Enabled:=False;
  FCardControls.Free; FModel.Free; FCatalog.Free; inherited Destroy;
end;
procedure TWorkspaceForm.RebuildAsync(Data: PtrInt);
begin RebuildCards; end;
procedure TWorkspaceForm.RebuildCards;
var I, X,Y: Integer;
begin
  CancelDrag;
  X:=FSurface.HorzScrollBar.Position; Y:=FSurface.VertScrollBar.Position;
  FLoading:=True; FSurface.DisableAlign;
  try
    for I:=FCardControls.Count-1 downto 0 do TObject(FCardControls[I]).Free;
    FCardControls.Clear;
    for I:=0 to FModel.Count-1 do FCardControls.Add(TCommandCard.CreateForCard(Self,FModel.Card(I)));
  finally FSurface.EnableAlign; FLoading:=False; end;
  FSurface.HorzScrollBar.Position:=X; FSurface.VertScrollBar.Position:=Y;
  FUndo.Enabled:=FModel.CanUndo;
end;
procedure TWorkspaceForm.Edited(Sender: TObject);
begin
  if FLoading then Exit;
  if Sender=FDescription then FModel.SetJobText('description',FDescription.Text)
  else FModel.SetJobText('notes',FGeneralNotes.Text);
  Changed;
end;
procedure TWorkspaceForm.Changed;
begin
  if FLoading then Exit;
  if FModel.Dirty then begin FSaveStatus.Caption:='Modifiche da salvare'; FSaveTimer.Enabled:=False; FSaveTimer.Enabled:=True; end;
  FUndo.Enabled:=FModel.CanUndo;
end;
function TWorkspaceForm.SavePending: Boolean;
var D: TJSONObject;
begin
  Result:=True; FSaveTimer.Enabled:=False;
  if not FModel.Dirty then Exit;
  try
    D:=FModel.Document;
    try FJob.SaveDocument(D); finally D.Free; end;
    FModel.Saved; FSaveStatus.Caption:='Salvato'; FHistory.Text:=FModel.HistoryText;
  except on E: Exception do begin
    Result:=False; FSaveStatus.Caption:='Non salvato: modifiche conservate';
    MessageDlg('Salvataggio non riuscito',E.Message+LineEnding+
      'Le modifiche restano nel banco. Correggere il problema e riprovare a tornare al menu o chiudere.',mtError,[mbOK],0);
  end; end;
end;
procedure TWorkspaceForm.Autosave(Sender: TObject); begin if not FDragging then SavePending; end;
procedure TWorkspaceForm.ClockTick(Sender: TObject);
var Cleanup: string;
begin
  FClock.Caption:=FormatDateTime('hh:nn:ss',Now); Cleanup:=PollProtectedScripts;
  if Cleanup<>'' then begin FSaveStatus.Caption:='Pulizia script: file residuo'; FSaveStatus.Hint:=Cleanup; FSaveStatus.ShowHint:=True; end;
end;
procedure TWorkspaceForm.Closing(Sender: TObject; var CanClose: Boolean);
begin
  if FExecuting then begin CanClose:=False; FReturnToMenu:=False; Exit; end;
  CancelDrag; CanClose:=SavePending;
  if CanClose and ProtectedScriptsActive then begin
    CanClose:=False;
    MessageDlg('Script PowerShell ancora protetto','Chiudere le finestre PowerShell avviate da file prima di uscire o tornare al menu: FM deve mantenerne la protezione fino alla chiusura.',mtInformation,[mbOK],0);
  end;
  if not CanClose then FReturnToMenu:=False;
end;
procedure TWorkspaceForm.ReturnClick(Sender: TObject); begin FReturnToMenu:=True; Close; end;
procedure TWorkspaceForm.ExportClick(Sender: TObject);
var Snapshot: TJSONObject; Path: string;
begin
  try
    Snapshot:=FModel.ExportSnapshot;
    try Path:=ExportWorkSummary(FJob.Path,Snapshot); finally Snapshot.Free; end;
    FSaveStatus.Hint:=Path; FSaveStatus.ShowHint:=True;
    FSaveStatus.Caption:='TXT esportato: '+Path;
  except on E: Exception do MessageDlg('Esportazione non riuscita',E.Message,mtError,[mbOK],0); end;
end;
procedure TWorkspaceForm.GeneralClick(Sender: TObject);
begin
  FGeneral.Visible:=not FGeneral.Visible;
  ResizePanels(nil);
end;
procedure TWorkspaceForm.GeneralResize(Sender: TObject);
var P: TPanel;
begin P:=TPanel(FindComponent('GeneralNotesGroup')); if P<>nil then P.Width:=FGeneral.ClientWidth div 2; end;
procedure TWorkspaceForm.BottomResize(Sender: TObject);
var P: TPanel;
begin P:=TPanel(FindComponent('ProceduresGroup')); if P<>nil then P.Width:=FBottom.ClientWidth div 2-16; end;

function TWorkspaceForm.MaxCatalogHeight: Integer;
begin
  Result:=Max(MinCatalogHeight,ClientHeight-FHeader.Height-FCatalogSplitter.Height-MinBoardHeight);
end;

procedure TWorkspaceForm.ResizePanels(Sender: TObject);
var Preferred: Integer;
begin
  DisableAlign;
  try
    if FGeneral.Visible then
      FHeader.Height:=EnsureRange(ClientHeight-FCatalogSplitter.Height-MinBoardHeight-MinCatalogHeight,
        HeaderHeight,ExpandedHeaderHeight)
    else
      FHeader.Height:=HeaderHeight;
    Preferred:=FPreferredCatalogHeight;
    if Preferred=0 then
      Preferred:=(ClientHeight-FHeader.Height-FCatalogSplitter.Height) div 3;
    FBottom.Height:=EnsureRange(Preferred,MinCatalogHeight,MaxCatalogHeight);
  finally
    EnableAlign;
  end;
end;

procedure TWorkspaceForm.CatalogSplitterResize(Sender: TObject; var NewSize: Integer; var Accept: Boolean);
begin
  NewSize:=EnsureRange(NewSize,MinCatalogHeight,MaxCatalogHeight);
end;

procedure TWorkspaceForm.CatalogSplitterMoved(Sender: TObject);
begin
  FPreferredCatalogHeight:=FBottom.Height;
end;

procedure TWorkspaceForm.SearchChanged(Sender: TObject);
var I: Integer; C: TJSONObject;
begin
  if FLoading then Exit;
  FResults.Items.BeginUpdate;
  try
    FResults.Items.Clear;
    for I:=0 to FCatalog.CommandCount-1 do begin
      C:=FCatalog.Command(I);
      if FCatalog.Matches(C,FJob.Family,FSearch.Text) then
        FResults.Items.AddObject(C.Get('title',''),TObject(PtrInt(I)));
    end;
    if FResults.Items.Count>0 then FResults.ItemIndex:=0;
  finally FResults.Items.EndUpdate; end;
  CatalogSelection(nil);
end;
procedure TWorkspaceForm.CatalogSelection(Sender: TObject);
var C: TJSONObject; Reason: string;
begin
  FImportOne.Enabled:=False; FResultInfo.Caption:='Nessun risultato';
  if FResults.ItemIndex>=0 then begin
    C:=FCatalog.Command(PtrInt(FResults.Items.Objects[FResults.ItemIndex]));
    FImportOne.Enabled:=CatalogCompatible(C,FJob.Family,FJob.Version,Reason);
    if FImportOne.Enabled then FResultInfo.Caption:=C.Get('description','') else FResultInfo.Caption:=Reason;
  end;
  FResultInfo.Hint:=FResultInfo.Caption;
  FImportGroup.Enabled:=False; FProcedureInfo.Caption:='Nessuna procedura';
  if FProcedures.ItemIndex>=0 then begin
    C:=FCatalog.StandardProcedure(PtrInt(FProcedures.Items.Objects[FProcedures.ItemIndex]));
    FImportGroup.Enabled:=CatalogCompatible(C,FJob.Family,FJob.Version,Reason);
    if FImportGroup.Enabled then FProcedureInfo.Caption:=C.Get('description','') else FProcedureInfo.Caption:=Reason;
  end;
  FProcedureInfo.Hint:=FProcedureInfo.Caption;
end;
procedure TWorkspaceForm.DrawCatalogItem(Control: TWinControl; Index: Integer; ARect: TRect; State: TOwnerDrawState);
var List: TListBox; C: TJSONObject; Reason: string; Allowed: Boolean;
begin
  List:=TListBox(Control);
  if List=FResults then C:=FCatalog.Command(PtrInt(List.Items.Objects[Index]))
  else C:=FCatalog.StandardProcedure(PtrInt(List.Items.Objects[Index]));
  Allowed:=CatalogCompatible(C,FJob.Family,FJob.Version,Reason);
  List.Canvas.Font.Assign(List.Font);
  if odSelected in State then begin List.Canvas.Brush.Color:=clHighlight; List.Canvas.Font.Color:=clHighlightText; end
  else begin List.Canvas.Brush.Color:=clWindow; List.Canvas.Font.Color:=clWindowText; end;
  if not Allowed then List.Canvas.Font.Color:=clGrayText;
  List.Canvas.FillRect(ARect); List.Canvas.TextOut(ARect.Left+3,ARect.Top,List.Items[Index]);
end;
procedure TWorkspaceForm.ImportDefinitions(Definitions: TJSONArray; ProcedureData: TJSONObject);
var I: Integer; Duplicate: Boolean; IDs: TStringList; ID: string; Context: TExecutionContext;
begin
  if Definitions.Count=0 then Exit;
  IDs:=TStringList.Create;
  try
    Duplicate:=False;
    for I:=0 to Definitions.Count-1 do begin
      ID:=TJSONObject(Definitions[I]).Get('command_id','');
      Duplicate:=Duplicate or FModel.HasCommand(ID) or (IDs.IndexOf(ID)>=0); IDs.Add(ID);
    end;
    if Duplicate and (MessageDlg('Card duplicata','Sono già presenti card dello stesso comando. Importare altre istanze indipendenti?',
      mtConfirmation,[mbYes,mbNo],0)<>mrYes) then Exit;
    Context:=ReadExecutionContext;
    try for I:=0 to Definitions.Count-1 do AdaptDefinition(TJSONObject(Definitions[I]),Context);
    finally Context.Free; end;
    FModel.ImportCards(Definitions,True,ProcedureData); RebuildCards; Changed;
  finally IDs.Free; end;
end;
procedure TWorkspaceForm.ExecuteCard(Card: TCommandCard);
var Context: TExecutionContext; Data,P,Values: TJSONObject; Params: TJSONArray;
  Blocks,Confirmations: TStringList; I: Integer; ParamName,Value,Command,Attempt,EventAction,Detail: string;
  G: TGUID; Request: TLaunchRequest; LaunchResult: TLaunchResult; ChangedValues: Boolean;
begin
  if FExecuting then Exit;
  FExecuting:=True;
  Context:=nil; Values:=nil; Blocks:=TStringList.Create; Confirmations:=TStringList.Create;
  Request:=Default(TLaunchRequest); Attempt:='';
  try
    try
      CancelDrag; Context:=ReadExecutionContext; Data:=FModel.FindCard(Card.InstanceID);
      if Data.Find('parameters')=nil then raise Exception.Create('Card priva dei metadati di esecuzione.');
      ValidateCommandDefinition(Data);
      Values:=ParameterValues(Data); Params:=TJSONArray(Data.Find('parameters')); ChangedValues:=False;
      for I:=0 to Params.Count-1 do begin
        P:=TJSONObject(Params[I]); ParamName:=P.Get('name','');
        if not ParameterNeedsInput(P,Values) then Continue;
        if (Values.Find(ParamName)<>nil) and (Pos('{{'+ParamName+'}}',Data.Get('current_command',''))=0) then
          raise Exception.Create('Parametro salvato non valido: '+ParamName+'. Reinserire {{'+ParamName+'}} nella card per correggerlo esplicitamente.');
        Value:=Context.Paths.Values[ParamName]; if Value='' then Value:=P.Get('default','');
        Detail:=P.Get('description','')+LineEnding+'Parametro: '+ParamName;
        if ParamName='user_profile' then Detail:=Detail+LineEnding+UTF8String('Il profilo proposto è quello di FM, non necessariamente del cliente. Confermare o correggere.');
        if not InputQuery('Parametro da verificare',Detail,Value) then Exit;
        if P.Get('required',True) and (Trim(Value)='') then raise Exception.Create('Parametro obbligatorio vuoto: '+ParamName);
        if Values.Find(ParamName)<>nil then Values.Delete(ParamName); Values.Add(ParamName,Value); ChangedValues:=True;
      end;
      if ChangedValues then begin
        Command:=ResolveText(Data.Get('current_command',''),Data.Get('terminal',''),Values);
        FModel.SetExecutionParameters(Card.InstanceID,Command,Values);
        FLoading:=True; try Card.CommandMemo.Text:=Command; finally FLoading:=False; end;
        Changed;
      end;
      CheckExecution(Data,FJob.Family,FJob.Version,Context,Blocks,Confirmations);
      if CreateGUID(G)<>0 then raise Exception.Create('ID richiesta non disponibile.'); Attempt:=GUIDToString(G);
      if Blocks.Count>0 then begin
        FModel.RecordExecution(Card.InstanceID,Attempt,'execution_blocked',Data.Get('current_command',''),Data.Get('terminal',''),False,Blocks.Text);
        Changed; SavePending;
        MessageDlg('Esecuzione bloccata',Blocks.Text,mtWarning,[mbOK],0); Exit;
      end;
      try Request:=PrepareLaunch(Data,Context);
      except on E: Exception do begin
        FModel.RecordExecution(Card.InstanceID,Attempt,'execution_blocked',Data.Get('current_command',''),Data.Get('terminal',''),False,E.Message);
        Changed; SavePending; raise;
      end; end;
      if Request.Elevated then Confirmations.Add('Verrà richiesta elevazione nativa per questo comando, senza elevare FM.');
      if Confirmations.Count>0 then
        if not ConfirmExecution(Confirmations.Text,Request.Command) then Exit;
      // I controlli sono ripetuti dopo i dialoghi; nessun avvio se lo storico non è salvabile.
      Blocks.Clear; Confirmations.Clear; CheckExecution(Data,FJob.Family,FJob.Version,Context,Blocks,Confirmations);
      if Blocks.Count>0 then raise Exception.Create(Blocks.Text);
      FModel.RecordExecution(Card.InstanceID,Attempt,'execution_requested',Request.Command,Request.Interpreter,Request.Elevated,
        Request.Encoding+'; '+Request.Parameters);
      Changed; if not SavePending then Exit;
      try
        LaunchResult:=LaunchPreparedCommand(Request,PtrUInt(Handle));
      except on E: Exception do begin LaunchResult.Accepted:=False; LaunchResult.Detail:=E.Message; end; end;
      if LaunchResult.Accepted then EventAction:='execution_started' else EventAction:='execution_failed';
      FModel.RecordExecution(Card.InstanceID,Attempt,EventAction,Request.Command,Request.Interpreter,Request.Elevated,LaunchResult.Detail);
      Changed;
      if not SavePending then begin
        MessageDlg('Storico da salvare','La richiesta è già stata inviata alla shell; il risultato di avvio resta in memoria. Non ripetere il comando per ritentare il salvataggio.',mtWarning,[mbOK],0);
        Exit;
      end;
      if not LaunchResult.Accepted then MessageDlg('Errore di avvio',LaunchResult.Detail,mtError,[mbOK],0)
      else FSaveStatus.Caption:='Avvio accettato; esito del comando non verificato';
    except on E: Exception do MessageDlg('Esecuzione non avviata',E.Message,mtError,[mbOK],0); end;
  finally Values.Free; Context.Free; Blocks.Free; Confirmations.Free; FExecuting:=False; end;
end;
procedure TWorkspaceForm.ImportOne(Sender: TObject);
var C: TJSONObject; A: TJSONArray; Reason: string;
begin
  if FResults.ItemIndex<0 then Exit;
  C:=FCatalog.Command(PtrInt(FResults.Items.Objects[FResults.ItemIndex]));
  if not CatalogCompatible(C,FJob.Family,FJob.Version,Reason) then Exit;
  A:=TJSONArray.Create;
  try
    try A.Add(FCatalog.CardSnapshot(C)); ImportDefinitions(A);
    except on E: Exception do MessageDlg('Importazione non riuscita',E.Message,mtError,[mbOK],0); end;
  finally A.Free; end;
end;
procedure TWorkspaceForm.ImportGroup(Sender: TObject);
var P: TJSONObject; A: TJSONArray; Skipped: TStringList;
begin
  if FProcedures.ItemIndex<0 then Exit;
  P:=FCatalog.StandardProcedure(PtrInt(FProcedures.Items.Objects[FProcedures.ItemIndex]));
  Skipped:=TStringList.Create; A:=nil;
  try
    try
      A:=FCatalog.ProcedureCards(P,FJob.Family,FJob.Version,Skipped);
      if Skipped.Count>0 then MessageDlg('Comandi esclusi dalla procedura',Skipped.Text,mtInformation,[mbOK],0);
      ImportDefinitions(A,P);
    except on E: Exception do MessageDlg('Importazione non riuscita',E.Message,mtError,[mbOK],0); end;
  finally A.Free; Skipped.Free; end;
end;
procedure TWorkspaceForm.UndoClick(Sender: TObject);
begin
  try FModel.UndoRemoval; RebuildCards; Changed;
  except on E: Exception do MessageDlg('Annullamento non riuscito',E.Message,mtError,[mbOK],0); end;
end;
procedure TWorkspaceForm.ShowDetails(const ID: string; Notes: Boolean);
var C: TJSONObject;
begin
  if IsCardCompact(FModel.FindCard(ID)) then Exit;
  FLoading:=True;
  try
    if FSelectedID<>ID then begin FIndividualNotes.Visible:=False; FStates.Visible:=False; end;
    FSelectedID:=ID; C:=FModel.FindCard(ID); FInspectorTitle.Caption:=C.Get('title','')+LineEnding+'Dettagli della card selezionata';
    FIndividualNotes.Text:=C.Get('notes',''); FStates.ItemIndex:=StatusIndex(C.Get('status',''));
    if Notes then FIndividualNotes.Visible:=not FIndividualNotes.Visible else FStates.Visible:=not FStates.Visible;
    FInspector.Visible:=FIndividualNotes.Visible or FStates.Visible;
  finally FLoading:=False; end;
end;
procedure TWorkspaceForm.HideInspector(Sender: TObject);
begin FInspector.Visible:=False; FIndividualNotes.Visible:=False; FStates.Visible:=False; FSelectedID:=''; end;
procedure TWorkspaceForm.IndividualChanged(Sender: TObject);
begin if FLoading or (FSelectedID='') then Exit; FModel.SetNotes(FSelectedID,FIndividualNotes.Text); Changed; end;
procedure TWorkspaceForm.StatesChanged(Sender: TObject);
var I: Integer;
begin
  if FLoading or (FSelectedID='') or (FStates.ItemIndex<0) then Exit;
  FModel.SetStatus(FSelectedID,StatusIDs[FStates.ItemIndex]);
  for I:=0 to FCardControls.Count-1 do TCommandCard(FCardControls[I]).RefreshStatus;
  Changed;
end;
procedure TWorkspaceForm.BeginDragCard(Card: TCommandCard; X,Y: Integer);
begin
  CancelDrag;
  FDragging:=True; FSaveTimer.Enabled:=False; FDragCard:=Card; FDragStart:=Point(X,Y);
  FSaveStatus.Caption:='Trascinamento: rilascio su griglia';
  FOldX:=Card.Left; FOldY:=Card.Top; FDropX:=FOldX; FDropY:=FOldY;
  FDropScrollX:=FSurface.HorzScrollBar.Position; FDropScrollY:=FSurface.VertScrollBar.Position;
  RefreshPreview; FDragTimer.Enabled:=True;
end;
procedure TWorkspaceForm.UpdateDragCard(X,Y: Integer);
begin
  if not FDragging then Exit;
  // X/Y sono relativi all'intestazione catturata: includono già il movimento del viewport.
  FDropX:=SnapBoard(FOldX+X-FDragStart.X);
  FDropY:=SnapBoard(FOldY+Y-FDragStart.Y);
  FDropScrollX:=FSurface.HorzScrollBar.Position; FDropScrollY:=FSurface.VertScrollBar.Position;
  RefreshPreview;
end;
procedure TWorkspaceForm.RefreshPreview;
var Origin: TPoint; X,Y: Integer; Target, Frame: TRect;
begin
  if not FDragging then Exit;
  X:=SnapBoard(FDropX+FSurface.HorzScrollBar.Position-FDropScrollX);
  Y:=SnapBoard(FDropY+FSurface.VertScrollBar.Position-FDropScrollY);
  Origin:=ScreenToClient(FSurface.ClientToScreen(Point(0,0)));
  Frame:=Rect(Origin.X,Origin.Y,Origin.X+FSurface.ClientWidth,Origin.Y+FSurface.ClientHeight);
  Target:=BoardPreviewRect(X,Y,EffectiveCardHeight(FModel.FindCard(FDragCard.InstanceID)),
    FSurface.HorzScrollBar.Position,FSurface.VertScrollBar.Position);
  FPreview.ShowTarget(Frame,Target,FModel.CanPlaceCard(FDragCard.InstanceID,X,Y));
end;
procedure TWorkspaceForm.PreviewTick(Sender: TObject);
begin
  if not FDragging then Exit;
  if GetCaptureControl<>FDragCard.FHeader then CancelDrag else RefreshPreview;
end;
procedure TWorkspaceForm.Deactivated(Sender: TObject);
begin CancelDrag; end;
procedure TWorkspaceForm.CancelDrag;
var WasDragging: Boolean;
begin
  WasDragging:=FDragging; FDragging:=False;
  if FDragTimer<>nil then FDragTimer.Enabled:=False;
  if FPreview<>nil then FPreview.Hide;
  if WasDragging then begin
    SetCaptureControl(nil);
    if not FLoading then begin FSaveStatus.Caption:='Salvato'; Changed; end;
  end;
end;
procedure TWorkspaceForm.EndDragCard;
begin
  if not FDragging then Exit;
  try
    if FModel.MoveCard(FDragCard.InstanceID,FDropX,FDropY) then
      FDragCard.SetBounds(FDropX,FDropY,CardWidth,EffectiveCardHeight(FModel.FindCard(FDragCard.InstanceID)))
    else FSaveStatus.Caption:='Posizione occupata: card invariata';
  finally FDragging:=False; FDragTimer.Enabled:=False; FPreview.Hide; end;
  Changed;
end;
end.
