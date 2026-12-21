program fm_board_refinement_tests;
{$mode objfpc}{$H+}{$codepage utf8}
uses Classes, SysUtils, Types, fpjson, LazFileUtils, fm_jobs, fm_storage, fm_board_data;
procedure Check(Value: Boolean; const Text: string);
begin if not Value then raise Exception.Create(Text); end;
procedure RejectBoard(D: TJSONObject);
var Failed: Boolean;
begin Failed:=False; try ValidateBoard(D); except Failed:=True; end;
  Check(Failed,'JSON invalido accettato'); end;
procedure Run;
var J: TJob; M: TBoardModel; D, Original, C: TJSONObject;
  ID, OtherID, Path, Before, DiskBefore: string; I: Integer; R: TRect;
  procedure Save;
  var Doc: TJSONObject;
  begin Doc:=M.Document; try J.SaveDocument(Doc); M.Saved; finally Doc.Free; end; end;
  procedure Reload;
  begin FreeAndNil(M); FreeAndNil(J); J:=TJob.LoadJob(Path);
    D:=J.Document; try M:=TBoardModel.Create(D); finally D.Free; end; end;
begin
  M:=nil; Original:=nil;
  Check(not DirectoryExistsUTF8(WorkDirectory),'Usare cartella dedicata');
  J:=TJob.CreateJob('000R2','Notebook','Windows','XP'); Path:=J.Path;
  try
    D:=J.Document; try M:=TBoardModel.Create(D); finally D.Free; end;
    M.ImportDemo([0,1],False); ID:=M.Card(0).Get('instance_id',''); OtherID:=M.Card(1).Get('instance_id','');
    M.SetCommand(ID,'echo città Ω'+#10+'echo 日本語'); M.SetNotes(ID,'Note individuali Ω');
    M.SetStatus(ID,'anomaly'); Save;
    D:=M.Document; try Before:=D.AsJSON; finally D.Free; end;
    Check(not IsCardCompact(M.FindCard(ID)),'Campo assente non espanso');
    Check(EffectiveCardHeight(M.FindCard(ID))=288,'Altezza precedente alterata');
    Check(M.SetCompact(ID,False) and not M.Dirty,'Lettura precedente riscrive il modello');
    D:=M.Document; try Check(D.AsJSON=Before,'Campo aggiunto senza modifica esplicita'); finally D.Free; end;
    Original:=TJSONObject(M.FindCard(ID).Clone);
    Check(M.SetCompact(ID,True),'Compattazione rifiutata');
    Check(EffectiveCardHeight(M.FindCard(ID))=144,'Altezza compatta errata');
    C:=M.FindCard(ID);
    for I:=0 to Original.Count-1 do if Original.Names[I]<>'modified_at' then
      Check(C.Find(Original.Names[I]).AsJSON=Original.Items[I].AsJSON,'Compattazione altera '+Original.Names[I]);
    Save; Reload;
    Check(IsCardCompact(M.FindCard(ID)),'Modalità compatta non persistita');
    Check(M.MoveCard(OtherID,24,168),'Spazio liberato dalla card non utilizzabile'); Save;
    D:=M.Document; try Before:=D.AsJSON; finally D.Free; end;
    Check(not M.SetCompact(ID,False),'Espansione sovrapposta accettata');
    Check(not M.Dirty,'Espansione rifiutata modifica il modello');
    D:=M.Document; try Check(D.AsJSON=Before,'Espansione rifiutata altera dati/coordinate'); finally D.Free; end;
    Check(M.CanPlaceCard(ID,24,24),'Anteprima ignora altezza compatta');
    Check(not M.CanPlaceCard(ID,24,48),'Anteprima accetta collisione');
    Check(not M.CanPlaceCard(ID,-24,24),'Anteprima accetta coordinata negativa');
    Check(not M.CanPlaceCard(ID,25,24),'Anteprima accetta fuori griglia');
    Check(not M.CanPlaceCard(ID,BoardLimit+24,24),'Anteprima accetta fuori banco');
    DiskBefore:=ReadUTF8(Path);
    for I:=0 to 999 do begin
      R:=BoardPreviewRect(72,648,EffectiveCardHeight(M.FindCard(ID)),700,500);
      Check((R.Left=-628) and (R.Top=148) and (R.Right-R.Left=360) and (R.Bottom-R.Top=144),'Traslazione scrollbar errata');
      Check(M.CanPlaceCard(ID,24,24),'Destinazione valida rifiutata');
    end;
    Check(not M.Dirty and (ReadUTF8(Path)=DiskBefore),'Anteprima modifica modello/disco');
    D:=M.Document; try Check(D.AsJSON=Before,'Anteprima modifica documento'); finally D.Free; end;
    D:=M.Document;
    try
      ValidateBoard(D); C:=TJSONObject(TJSONArray(D.Find('cards'))[0]);
      C.Booleans['compact']:=False; RejectBoard(D);
      C.Delete('compact'); RejectBoard(D); // Senza campo si usa l'altezza espansa.
      C.Add('compact','true'); RejectBoard(D); // Il campo deve essere booleano.
    finally D.Free; end;
    M.RemoveCard(ID); Save; Reload;
    M.UndoRemoval; Check(IsCardCompact(M.FindCard(ID)),'Ripristino perde modalità compatta');
    Check(M.FindCard(ID).Get('notes','')=Original.Get('notes',''),'Ripristino perde note');
    Check(M.FindCard(ID).Get('current_command','')=Original.Get('current_command',''),'Ripristino perde comando');
    Check(M.FindCard(ID).Get('status','')='anomaly','Ripristino perde stato');
    Check(not M.MoveCard(OtherID,24,144),'Collisione con card compatta accettata');
    Check(M.MoveCard(OtherID,408,24),'Spostamento da espansione bloccata fallito');
    Check(M.SetCompact(ID,False),'Espansione libera rifiutata');
    Check(EffectiveCardHeight(M.FindCard(ID))=288,'Altezza espansa errata');
    Check(TJSONObject(M.FindCard(OtherID).Find('position')).Get('x',0)=408,'Espansione sposta altra card');
    Save; Reload; Check(not IsCardCompact(M.FindCard(ID)),'Espansione non persistita');
    WriteLn('OK: default precedente, compact booleano, altezze/collisioni miste, espansione bloccata senza modifiche.');
    WriteLn('OK: dati Unicode conservati, salvataggio/riapertura, rimozione/annullamento compatto.');
    WriteLn('OK: 1000 calcoli anteprima con scrollbar, nessuna modifica al modello o al JSON.');
  finally Original.Free; M.Free; J.Free; end;
end;
begin try Run; except on E: Exception do begin WriteLn('ERRORE: ',E.Message); Halt(1); end; end; end.
