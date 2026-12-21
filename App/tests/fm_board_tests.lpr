program fm_board_tests;
{$mode objfpc}{$H+}{$codepage utf8}
uses Classes, SysUtils, fpjson, jsonparser, LazFileUtils, fm_jobs, fm_storage, fm_board_data;
procedure Check(Value: Boolean; const Text: string);
begin if not Value then raise Exception.Create(Text); end;
procedure PutRaw(const Path, Value: string);
var S: TFileStream;
begin S:=TFileStream.Create(Path,fmCreate); try if Value<>'' then S.WriteBuffer(Value[1],Length(Value)); finally S.Free; end; end;
procedure RejectBoard(D: TJSONObject);
var Failed: Boolean;
begin Failed:=False; try ValidateBoard(D); except Failed:=True; end; Check(Failed,'Banco invalido accettato'); end;
procedure Run;
var J: TJob; M: TBoardModel; D, C, Removed: TJSONObject; PriorHistory: TJSONArray;
  ID, ID2, Command, NoteText, Path, Before: string;
  I, OldX, OldY, X2,Y2, HistoryCount, Bytes: Integer; Failed: Boolean; Start: QWord;
  procedure Save;
  var Doc: TJSONObject;
  begin Doc:=M.Document; try J.SaveDocument(Doc); M.Saved; finally Doc.Free; end; end;
begin
  Removed:=nil; PriorHistory:=nil;
  Check(not DirectoryExistsUTF8(WorkDirectory),'Usare cartella dedicata');
  J:=TJob.CreateJob('000M03','Notebook','Windows','XP'); Path:=J.Path;
  D:=J.Document; try M:=TBoardModel.Create(D); finally D.Free; end;
  try
    Check((M.Count=0) and not M.Dirty,'Banco nuovo non vuoto'); Before:=ReadUTF8(Path);
    Save; Check(ReadUTF8(Path)=Before,'Aprire M02 riscrive il file');
    Failed:=False; try M.ImportDemo([0,0],False); except Failed:=True; end;
    Check(Failed and (M.Count=0) and not M.Dirty,'Duplicato nel gruppo accettato o importazione parziale');
    M.ImportDemo([0],False); ID:=M.Card(0).Get('instance_id','');
    Check(TJSONObject(M.Card(0).Find('position')).Get('x',0)=24,'Prima posizione errata');
    Failed:=False; try M.ImportDemo([0],False); except Failed:=True; end;
    Check(Failed and (M.Count=1),'Duplicato senza conferma');
    M.ImportDemo([0],True); ID2:=M.Card(1).Get('instance_id',''); Check(ID<>ID2,'ID istanza duplicato');
    Command:='echo città Ω'+#10+'echo 日本語'; NoteText:='Note card è Ω'+#10+'Seconda riga 日本語';
    M.SetCommand(ID,Command); M.SetNotes(ID,NoteText);
    Check(M.FindCard(ID2).Get('current_command','')='ver','Istanze non indipendenti');
    for I:=0 to 3 do begin M.SetStatus(ID,StatusIDs[I]); Save; J.Free; J:=TJob.LoadJob(Path);
      D:=J.Document; try ValidateBoard(D); Check(TJSONObject(TJSONArray(D.Find('cards'))[0]).Get('status','')=StatusIDs[I],'Esito non persistito'); finally D.Free; end;
    end;
    M.ImportDemo([0,1,2,3,4,5],True,True);
    D:=M.Document; try Check(TJSONArray(D.Find('procedures')).Count=1,'Procedura assente'); ValidateBoard(D); finally D.Free; end;
    OldX:=TJSONObject(M.FindCard(ID).Find('position')).Get('x',0); OldY:=TJSONObject(M.FindCard(ID).Find('position')).Get('y',0);
    X2:=TJSONObject(M.FindCard(ID2).Find('position')).Get('x',0); Y2:=TJSONObject(M.FindCard(ID2).Find('position')).Get('y',0);
    Check(not M.MoveCard(ID,X2,Y2),'Collisione accettata');
    Check(TJSONObject(M.FindCard(ID).Find('position')).Get('x',0)=OldX,'Collisione altera posizione');
    Check(M.MoveCard(ID,1541,773),'Spostamento valido rifiutato');
    OldX:=TJSONObject(M.FindCard(ID).Find('position')).Get('x',0); OldY:=TJSONObject(M.FindCard(ID).Find('position')).Get('y',0);
    Check((OldX=1536) and (OldY=768),'Aggancio errato');
    Removed:=TJSONObject(M.FindCard(ID).Clone);
    D:=M.Document;
    try PriorHistory:=TJSONArray(D.Find('history').Clone); finally D.Free; end;
    M.RemoveCard(ID); Check(M.CanUndo and (M.Count=7),'Rimozione o annullamento non disponibili'); Save;
    FreeAndNil(M); FreeAndNil(J); J:=TJob.LoadJob(Path);
    D:=J.Document; try M:=TBoardModel.Create(D); finally D.Free; end;
    Check(M.CanUndo,'Annullamento non persistito');
    Check(M.MoveCard(ID2,OldX,OldY),'Posizione liberata non disponibile');
    Failed:=False; try M.UndoRemoval; except Failed:=True; end;
    Check(Failed and M.CanUndo,'Annullamento occupato perso o sovrapposto');
    M.MoveCard(ID2,X2,Y2); M.UndoRemoval;
    C:=M.FindCard(ID); Check((C.Get('current_command','')=Command) and
      (C.Get('notes','')=NoteText) and (C.Get('status','')='skipped') and
      (TJSONObject(C.Find('position')).Get('x',0)=OldX),'Ripristino incompleto');
    for I:=0 to Removed.Count-1 do
      if Removed.Names[I]<>'modified_at' then
        Check(C.Find(Removed.Names[I]).AsJSON=Removed.Items[I].AsJSON,
          'Ripristino non fedele: '+Removed.Names[I]);
    Check(not M.CanUndo,'Annullamento già consumato ancora disponibile');
    D:=M.Document;
    try
      Check(TJSONArray(D.Find('history')).Count>=PriorHistory.Count+4,'Eventi rimozione/ripristino mancanti');
      for I:=0 to PriorHistory.Count-1 do
        Check(TJSONArray(D.Find('history'))[I].AsJSON=PriorHistory[I].AsJSON,'Storico precedente alterato');
    finally D.Free; end;
    D:=M.Document; try HistoryCount:=TJSONArray(D.Find('history')).Count; finally D.Free; end;
    M.SetJobText('description','Banco Unicode città Ω'); Save;
    M.SetCommand(ID,Command+#10+'echo modificato'); PutRaw(Path+'.tmp','residuo');
    Before:=ReadUTF8(Path); Failed:=False; try Save; except Failed:=True; end;
    Check(Failed and M.Dirty and (ReadUTF8(Path)=Before),'Errore perde modifiche');
    DeleteFileUTF8(Path+'.tmp'); Save;
    M.Free; J.Free; J:=TJob.LoadJob(Path); D:=J.Document;
    try M:=TBoardModel.Create(D); Check(TJSONArray(D.Find('history')).Count>=HistoryCount,'Storico perso'); finally D.Free; end;
    Check(M.FindCard(ID).Get('notes','')=NoteText,'Note perse dopo riapertura');
    Start:=GetTickCount64;
    while M.Count<50 do begin I:=M.Count mod DemoCount; M.ImportDemo([I],True); end;
    for I:=0 to M.Count-1 do M.SetNotes(M.Card(I).Get('instance_id',''),StringOfChar('n',1024)+UTF8String(' Ω 日本語'));
    Save; Bytes:=Length(ReadUTF8(Path));
    Check(Bytes<1048576,'50 card superano 1 MiB');
    D:=M.Document;
    try
      ValidateBoard(D); Check(TJSONArray(D.Find('cards')).Count=50,'Card perse');
      C:=TJSONObject(TJSONArray(D.Find('cards'))[0]); C.Strings['status']:='automatic'; RejectBoard(D); C.Strings['status']:='pending';
      C.Strings['category']:='unknown'; RejectBoard(D); C.Strings['category']:='diagnostic';
      TJSONObject(C.Find('position')).Integers['x']:=-24; RejectBoard(D);
    finally D.Free; end;
    WriteLn('OK: 50 card con note da 1 KiB: ',Bytes,' byte; importazione/validazione/salvataggio in ',GetTickCount64-Start,' ms.');
    WriteLn('OK: M02 vuoto invariato, duplicati/conferma, Unicode multilinea, quattro stati, collisioni, griglia, coordinate e istanze indipendenti.');
    WriteLn('OK: rimozione/annullamento persistente, posizione occupata, storico, riapertura completa, errori e riprova.');
  finally PriorHistory.Free; Removed.Free; M.Free; J.Free; end;
end;
begin try Run; except on E: Exception do begin WriteLn('ERRORE: ',E.Message); Halt(1); end; end; end.
