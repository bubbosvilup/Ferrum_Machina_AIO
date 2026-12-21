unit fm_export;
{$mode objfpc}{$H+}{$codepage utf8}
interface
uses Classes, SysUtils, fpjson;
function WorkSummary(Document: TJSONObject; ExportedAt: TDateTime): string;
function ExportWorkSummary(const JSONPath: string; Document: TJSONObject): string;
implementation
uses fm_identity, fm_board_data, fm_jobs, fm_storage, LazFileUtils, LazUTF8;

function ActionLabel(const Action: string): string;
begin
  case Action of
    'execution_requested': Result:='Richiesta di avvio';
    'execution_started': Result:='Avvio accettato dalla shell; completamento/esito NON verificati';
    'execution_failed': Result:='Errore di avvio / eventuale rifiuto elevazione (vedere dettaglio)';
    'execution_blocked': Result:='Avvio bloccato dai controlli';
    'card_imported': Result:='Card importata'; 'card_removed': Result:='Rimozione registrata';
    'card_restored': Result:='Rimozione annullata: card ripristinata';
    'card_moved': Result:='Card spostata'; 'card_compacted': Result:='Card compattata';
    'card_expanded': Result:='Card espansa'; 'status_changed': Result:='Esito manuale modificato';
    'command_changed': Result:='Comando modificato'; 'parameters_resolved': Result:='Parametri inseriti';
    'card_notes_changed': Result:='Note individuali modificate';
    'notes_changed': Result:='Note generali modificate'; 'description_changed': Result:='Descrizione modificata';
  else Result:=Action; end;
end;
function WorkSummary(Document: TJSONObject; ExportedAt: TDateTime): string;
var Lines: TStringList; Cards,History,Procedures,Pending: TJSONArray; C,P,E,Checkpoint: TJSONObject;
  I,J,Index: Integer; Counts: array[0..3] of Integer; Any: Boolean;
  procedure Line(const Text: string=''); begin Lines.Add(Text); end;
  procedure Section(const Title: string); begin Line; Line('=== '+Title+' ==='); end;
  procedure Field(O: TJSONObject; const LabelText, Key: string);
  var V: TJSONData;
  begin
    V:=O.Find(Key); if V=nil then Exit;
    if (V.JSONType=jtString) and (V.AsString='') then Line(LabelText+':')
    else if V.JSONType=jtString then Line(LabelText+': '+V.AsString)
    else Line(LabelText+': '+V.AsJSON);
  end;
  procedure Block(const Title, Text: string);
  begin Line('--- '+Title+' ---'); Line(Text); Line('--- fine '+Title+' ---'); end;
  procedure RenderCard(Card: TJSONObject);
  var N: Integer;
  begin
    Line; Field(Card,'Titolo','title'); Field(Card,'ID card','instance_id'); Field(Card,'ID comando','command_id');
    Field(Card,'Descrizione','description'); N:=CategoryIndex(Card.Get('category',''));
    if N>=0 then Line('Categoria: '+CategoryNames[N]+' ('+Card.Get('category','')+')');
    Line('Esito manuale: '+StatusNames[StatusIndex(Card.Get('status',''))]);
    Field(Card,'Terminale','terminal'); Field(Card,'Richiede amministratore','requires_admin');
    Field(Card,'Richiede Internet','requires_internet'); Field(Card,'Rischio dichiarato','risk');
    Field(Card,'Famiglia OS','os_family'); Field(Card,'Versioni compatibili dichiarate','os_versions');
    Field(Card,'Prerequisiti','prerequisites'); Field(Card,'Parametri dichiarati','parameters');
    Field(Card,'Valori parametri','parameter_values'); Field(Card,'Contesto adattamento','adaptation_context');
    Field(Card,'Ultima modifica card','modified_at');
    if IsCardCompact(Card) then Line('Visualizzazione: compatta (dati completi inclusi)') else Line('Visualizzazione: espansa');
    if Card.Get('original_command','')=Card.Get('current_command','') then
      Block('Comando originale e corrente (identici)',Card.Get('current_command',''))
    else begin Block('Comando originale',Card.Get('original_command','')); Block('Comando corrente',Card.Get('current_command','')); end;
    Block('Note individuali',Card.Get('notes',''));
  end;
  procedure RenderEvent(Value: TJSONData);
  var Event: TJSONObject; K: Integer;
  begin
    Line;
    if Value.JSONType<>jtObject then begin Line(Value.AsJSON); Exit; end;
    Event:=TJSONObject(Value); Line(ActionLabel(Event.Get('action','')));
    // Ogni campo conservato viene riportato, senza inventare esiti o perdere estensioni.
    for K:=0 to Event.Count-1 do begin
      if (Event.Names[K]='command') and (Event.Items[K].JSONType=jtString) then Block('Comando effettivo registrato',Event.Items[K].AsString)
      else Field(Event,Event.Names[K],Event.Names[K]);
    end;
  end;
begin
  ValidateBoard(Document); FillChar(Counts,SizeOf(Counts),0);
  Cards:=TJSONArray(Document.Find('cards')); History:=TJSONArray(Document.Find('history'));
  Procedures:=TJSONArray(Document.Find('procedures')); Checkpoint:=TJSONObject(Document.Find('checkpoint'));
  Lines:=TStringList.Create;
  try
    Lines.LineBreak:=#13#10;
    Line(ApplicationName+' '+ApplicationVersion+' - Riepilogo lavorazione');
    Line('Documento locale UTF-8. Gli esiti sono dichiarati manualmente dal tecnico.');
    Line('Avvio del terminale NON equivale a completamento o successo del comando.');
    Section('DATI LAVORAZIONE');
    Field(Document,'Numero','number'); Field(Document,'Dispositivo','device');
    Field(Document,'Sistema operativo','os_family'); Field(Document,'Versione OS','os_version');
    Field(Document,'Creazione','created_at'); Field(Document,'Ultima modifica','modified_at');
    Line('Esportazione: '+FormatDateTime('yyyy-mm-dd"T"hh:nn:ss',ExportedAt));
    Block('Descrizione del problema',Document.Get('description',''));
    Section('PROCEDURE STANDARD IMPORTATE');
    if Procedures.Count=0 then Line('(nessuna)');
    for I:=0 to Procedures.Count-1 do begin
      Line;
      if Procedures[I].JSONType<>jtObject then begin Line(Procedures[I].AsJSON); Continue; end;
      P:=TJSONObject(Procedures[I]);
      for J:=0 to P.Count-1 do Field(P,P.Names[J],P.Names[J]);
    end;
    Section('RIEPILOGO ESITI MANUALI - CARD PRESENTI');
    for I:=0 to Cards.Count-1 do Inc(Counts[StatusIndex(TJSONObject(Cards[I]).Get('status',''))]);
    Line('Totale card presenti: '+IntToStr(Cards.Count));
    for I:=0 to 3 do Line(StatusNames[I]+': '+IntToStr(Counts[I]));
    Section('CARD PRESENTI - DATI COMPLETI');
    if Cards.Count=0 then Line('(nessuna)');
    for Index:=0 to 3 do if Counts[Index]>0 then begin
      Line; Line('>>> '+StatusNames[Index]);
      for I:=0 to Cards.Count-1 do begin
        C:=TJSONObject(Cards[I]); if StatusIndex(C.Get('status',''))=Index then RenderCard(C);
      end;
    end;
    Section('CRONOLOGIA E NOTE GENERALI'); Block('Testo del tecnico',Document.Get('notes',''));
    Section('RICHIESTE DI AVVIO, RISULTATI DELLA SHELL ED ERRORI');
    Line('Sono riportati solo gli eventi registrati, senza dedurre il completamento dei comandi.'); Any:=False;
    for I:=0 to History.Count-1 do if History[I].JSONType=jtObject then begin
      E:=TJSONObject(History[I]); if Pos('execution_',E.Get('action',''))=1 then begin RenderEvent(E); Any:=True; end;
    end;
    if not Any then Line('(nessun evento di avvio registrato)');
    Section('OPERAZIONI RIMOSSE CONSERVATE');
    Line('Le rimozioni sono eventi storici: un successivo ripristino non viene nascosto.'); Any:=False;
    for I:=0 to History.Count-1 do if History[I].JSONType=jtObject then begin
      E:=TJSONObject(History[I]);
      if E.Get('action','')='card_removed' then begin RenderEvent(E); Any:=True; end;
    end;
    if Checkpoint.Find('last_removed')<>nil then begin
      Line; Line('Ultima card rimossa: snapshot completo conservato nel checkpoint');
      RenderCard(TJSONObject(Checkpoint.Find('last_removed'))); Any:=True;
    end;
    if not Any then Line('(nessuna rimozione conservata)');
    Line('Per rimozioni precedenti si includono soltanto i dati ancora conservati nello storico.');
    Section('STORICO DELLE MODIFICHE SIGNIFICATIVE'); Any:=False;
    for I:=0 to History.Count-1 do begin
      if (History[I].JSONType=jtObject) and (TJSONObject(History[I]).Get('action','')='card_moved') then Continue;
      RenderEvent(History[I]); Any:=True;
    end;
    if not Any then Line('(nessun evento registrato)');
    if Document.Find('export_pending_changes')<>nil then begin
      Pending:=TJSONArray(Document.Find('export_pending_changes'));
      if Pending.Count>0 then begin
        Section('MODIFICHE IN MEMORIA NON ANCORA CONSOLIDATE NELLO STORICO');
        Line('Il testo corrente e le note sopra includono queste modifiche. Nessun timestamp di evento ricostruito.');
        for I:=0 to Pending.Count-1 do RenderEvent(Pending[I]);
      end;
    end;
    Result:=Lines.Text;
  finally Lines.Free; end;
end;
function ExportWorkSummary(const JSONPath: string; Document: TJSONObject): string;
var Expected,Content: string;
begin
  Expected:=JobPath(Document.Get('number',''));
  if CompareText(ExpandFileNameUTF8(JSONPath),ExpandFileNameUTF8(Expected))<>0 then
    raise Exception.Create('Percorso JSON diverso dalla lavorazione nella distribuzione.');
  Result:=ChangeFileExt(JSONPath,'')+'_riepilogo.txt';
  Content:=WorkSummary(Document,Now);
  if FindInvalidUTF8Codepoint(PChar(Content),Length(Content))<>-1 then
    raise Exception.Create('Esportazione bloccata: testo UTF-8 non valido.');
  WriteAtomicUTF8(Result,Content);
end;
end.
