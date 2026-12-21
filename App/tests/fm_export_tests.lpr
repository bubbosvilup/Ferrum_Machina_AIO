program fm_export_tests;
{$mode objfpc}{$H+}{$codepage utf8}
uses Classes, SysUtils, fpjson, LazFileUtils, LazUTF8, fm_jobs, fm_board_data,
  fm_export, fm_storage, fm_identity {$IFDEF MSWINDOWS}, Windows{$ENDIF};
procedure Check(Value: Boolean; const Msg: string);
begin if not Value then raise Exception.Create(Msg); end;
procedure PutRaw(const Path, Value: string);
var S: TFileStream;
begin S:=TFileStream.Create(Path,fmCreate); try if Value<>'' then S.WriteBuffer(Value[1],Length(Value)); finally S.Free; end; end;
procedure Run;
var Job: TJob; Model: TBoardModel; D,BeforeSnapshot: TJSONObject; I: Integer; IDs: array[0..5] of string;
  OutPath,EmptyPath,JSONBefore,BackupBefore,Text,OldText,RemovedTitle,Command,HistoricalCommand: string;
  Failed: Boolean;
  {$IFDEF MSWINDOWS}Attrs: DWORD; W: UnicodeString;{$ENDIF}
  procedure Save;
  var Doc: TJSONObject;
  begin Doc:=Model.Document; try Job.SaveDocument(Doc); Model.Saved; finally Doc.Free; end; end;
  procedure CheckUnchanged;
  var Doc: TJSONObject;
  begin
    Check(ReadUTF8(Job.Path)=JSONBefore,'JSON su disco modificato');
    Check(ReadUTF8(Job.Path+'.bak')=BackupBefore,'Backup JSON modificato');
    Doc:=Model.ExportSnapshot;
    try Check(Doc.AsJSON=BeforeSnapshot.AsJSON,'Esportazione modifica stato o storico in memoria'); finally Doc.Free; end;
    Check(Model.Dirty,'Esportazione consuma le modifiche da salvare');
  end;
begin
  Job:=nil; Model:=nil; BeforeSnapshot:=nil;
  try
    Check(not DirectoryExistsUTF8(WorkDirectory),'Usare cartella console nuova');
    Job:=TJob.CreateJob('000M06-vuota','Notebook','Windows','11');
    D:=Job.Document; try Model:=TBoardModel.Create(D); finally D.Free; end;
    JSONBefore:=ReadUTF8(Job.Path); D:=Model.ExportSnapshot;
    try EmptyPath:=ExportWorkSummary(Job.Path,D); finally D.Free; end;
    Text:=ReadUTF8(EmptyPath);
    Check((Pos('Totale card presenti: 0',Text)>0) and (Pos(ApplicationName+' '+ApplicationVersion,Text)>0),'Esportazione vuota incompleta');
    Check((ReadUTF8(Job.Path)=JSONBefore) and not Model.Dirty,'Lavorazione vuota modificata');
    FreeAndNil(Model); FreeAndNil(Job);

    Job:=TJob.CreateJob(UTF8String('000M06-città-Ω'),'Fisso','Windows','11');
    D:=Job.Document; try Model:=TBoardModel.Create(D); finally D.Free; end;
    Model.ImportDemo([0,1,2,3,4,5],False,True);
    for I:=0 to 5 do IDs[I]:=Model.Card(I).Get('instance_id','');
    for I:=0 to 3 do Model.SetStatus(IDs[I],StatusIDs[I]);
    Model.SetCompact(IDs[1],True); Model.SetNotes(IDs[1],UTF8String('NOTA COMPATTA: città 日本語 Ω'));
    RemovedTitle:=Model.FindCard(IDs[4]).Get('title','');
    Model.RemoveCard(IDs[4]); Model.SetNotes(IDs[5],'NOTA ULTIMA RIMOSSA'); Model.RemoveCard(IDs[5]);
    HistoricalCommand:=UTF8String('echo STORICO AVVIATO Ω')+#10+'ver';
    Model.RecordExecution(IDs[0],'richiesta-sintetica-1','execution_requested',HistoricalCommand,'cmd.exe (dato sintetico)',False,'Nessun processo reale avviato');
    Model.RecordExecution(IDs[0],'richiesta-sintetica-1','execution_started',HistoricalCommand,'cmd.exe (dato sintetico)',False,'Evento sintetico: shell accettata, completamento non verificato');
    Model.RecordExecution(IDs[2],'richiesta-sintetica-2','execution_requested','ver','cmd.exe (dato sintetico)',True,'Prova sintetica, nessun UAC reale');
    Model.RecordExecution(IDs[2],'richiesta-sintetica-2','execution_failed','ver','cmd.exe (dato sintetico)',True,'Annullamento elevazione sintetico: ERROR_CANCELLED 1223');
    Check(Model.MoveCard(IDs[0],1536,768),'Spostamento sintetico non valido');
    Save;
    // Modifiche correnti non ancora salvate: devono entrare nel TXT senza flush dello storico.
    Model.SetJobText('description',UTF8String('Problema sintetico: città Ω, nessun dato cliente.'));
    Model.SetJobText('notes',UTF8String('CRONOLOGIA GENERALE')+#10+'Tutti gli eventi di avvio sono sintetici; nessun comando eseguito.');
    Command:=UTF8String('echo COMANDO CORRENTE città 日本語 Ω')+#10+'ver';
    Model.SetCommand(IDs[0],Command);
    JSONBefore:=ReadUTF8(Job.Path); BackupBefore:=ReadUTF8(Job.Path+'.bak'); BeforeSnapshot:=Model.ExportSnapshot;
    Check(TJSONArray(BeforeSnapshot.Find('export_pending_changes')).Count=3,'Modifiche pendenti perse');
    OldText:='RIEPILOGO PRECEDENTE VALIDO'; OutPath:=ChangeFileExt(Job.Path,'')+'_riepilogo.txt'; PutRaw(OutPath,OldText);
    D:=Model.ExportSnapshot; try Check(ExportWorkSummary(Job.Path,D)=OutPath,'Percorso riepilogo errato'); finally D.Free; end;
    Text:=ReadUTF8(OutPath); Check(Text<>OldText,'Riepilogo non sovrascritto');
    Check(FindInvalidUTF8Codepoint(PChar(Text),Length(Text))=-1,'TXT non UTF-8');
    Check(Pos(Command,Text)>0,'Comando corrente multilinea/Unicode alterato');
    Check(Pos(HistoricalCommand,Text)>0,'Comando precedentemente avviato perso');
    Check(Pos('--- Comando originale ---'+#13#10+'ver',Text)>0,'Originale non conservato');
    Check(Pos('Totale card presenti: 4',Text)>0,'Rimosse contate come presenti');
    for I:=0 to 3 do Check(Pos(StatusNames[I]+': 1',Text)>0,'Riepilogo esito mancante');
    Check(Pos(UTF8String('NOTA COMPATTA: città 日本語 Ω'),Text)>0,'Dati compatti omessi');
    Check((Pos(RemovedTitle,Text)>0) and (Pos('NOTA ULTIMA RIMOSSA',Text)>0),'Rimozioni conservate omesse');
    Check((Pos('Procedura DEMO',Text)>0) and (Pos('CRONOLOGIA GENERALE',Text)>0),'Procedure/note generali omesse');
    Check((Pos('1223',Text)>0) and (Pos('elevation_requested: true',Text)>0),'Errore/annullamento registrato perso');
    Check(Pos('completamento/esito NON verificati',Text)>0,'Avvio confuso con successo');
    Check(Pos('MODIFICHE IN MEMORIA NON ANCORA CONSOLIDATE',Text)>0,'Modifiche pendenti non indicate');
    Check((Pos('card_moved',Text)=0) and (Pos('Card spostata',Text)=0) and (Pos('Posizione:',Text)=0),'Rumore degli spostamenti nel riepilogo diagnostico');
    CheckUnchanged;

    D:=Model.ExportSnapshot;
    try
      D.Strings['notes']:=#$FF; Failed:=False;
      try ExportWorkSummary(Job.Path,D); except Failed:=True; end;
      Check(Failed and (ReadUTF8(OutPath)=Text),'Testo non UTF-8 sostituisce riepilogo valido');
    finally D.Free; end;

    // Errore reale di sostituzione del TXT su Windows: il riepilogo precedente resta identico.
    {$IFDEF MSWINDOWS}
    W:=UTF8Decode(OutPath); Attrs:=GetFileAttributesW(PWideChar(W));
    Check(SetFileAttributesW(PWideChar(W),Attrs or FILE_ATTRIBUTE_READONLY),'Impostazione sola lettura');
    try
      D:=Model.ExportSnapshot;
      try Failed:=False; try ExportWorkSummary(Job.Path,D); except Failed:=True; end;
        Check(Failed and (ReadUTF8(OutPath)=Text),'Errore scrittura perde riepilogo precedente');
      finally D.Free; end;
    finally Check(SetFileAttributesW(PWideChar(W),Attrs),'Ripristino attributi fixture'); end;
    Check(not FileExistsUTF8(OutPath+'.tmp'),'Temporaneo di errore non ripulito'); CheckUnchanged;
    {$ENDIF}
    PutRaw(OutPath+'.tmp','residuo da conservare');
    D:=Model.ExportSnapshot;
    try Failed:=False; try ExportWorkSummary(Job.Path,D); except Failed:=True; end;
      Check(Failed and (ReadUTF8(OutPath)=Text),'Temporaneo residuo non protegge precedente');
      Check(ReadUTF8(OutPath+'.tmp')='residuo da conservare','Temporaneo preesistente cancellato');
    finally D.Free; end;
    CheckUnchanged;
    WriteLn('OK: vuota/quattro stati, multilinea Unicode, originali/correnti/avviati, compatte/rimosse, note e storico.');
    WriteLn('OK: sovrascrittura protetta, errore reale sola lettura e temporaneo residuo; precedente conservato.');
    WriteLn('OK: JSON/backup/stato/pending immutati; nessuna GUI o esecuzione di comandi.');
    WriteLn('ESEMPIO=',OutPath);
  finally BeforeSnapshot.Free; Model.Free; Job.Free; end;
end;
begin try Run; except on E: Exception do begin WriteLn('ERRORE: ',E.Message); Halt(1); end; end; end.
