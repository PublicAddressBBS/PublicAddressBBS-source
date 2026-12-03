{The DITL resources supply the controls. PRFS keeps template strings, the
 eight default flags and the ordered 100-byte command rows. ACTS is STR# data.}
var preferencesWindow: DialogPtr;
    editorList: ListHandle;
    listWindow, childWindow: DialogPtr;
    editorCommands: Boolean;
    editedRow: RoomRow;
    editedIndex: Integer;
    editedActionID: Integer;
    editingExistingAction: Boolean;
    editedActionName: Str255;
    newCommand: Boolean;
    lastSelected: Integer;
    lastClickTime: LongInt;
    newActionData: Handle;

procedure FillEditorList; forward;

procedure SetDefaultButton(d: DialogPtr);
var item: Integer; h: Handle; r: Rect; font: Integer;
begin
    GetFNum('Geneva',font); SetDlgFont(font,9,host^.procs);
    GetDItem(d,3,item,h,r);
    SetDItem(d,3,item,Handle(RoomPointer(OffsetPtr(Ptr(host),462))^),r)
end;

function MakeLinkString(row: RoomRow): Str255;
var s,comparison: Str255;
begin
    s := '';
    if row.sensitive<>0 then comparison := '(case sensitive) "'
    else comparison := '(case insensitive) "';
    case row.mode of
        1: s := concat('if str = ',comparison,row.trigger,'", ');
        2: s := concat('if str starts with ',comparison,row.trigger,'", ');
        3: s := concat('if str ends with ',comparison,row.trigger,'", ');
        4: s := 'unconditionally ';
        otherwise
    end;
    s := concat(s,'link to "',row.keyword,'"');
    if row.returns<>0 then s := concat(s,' (return when done)');
    MakeLinkString := s
end;

procedure CloseChild(d: DialogPtr);
begin BBSRmveDlog(d,host^.procs) end;

procedure DisposeChild(d: DialogPtr);
begin
    if newActionData<>nil then begin DisposeHandle(newActionData); newActionData := nil end;
    QuasiModal(d,false,host^.procs); childWindow := nil; DisposeDialog(d);
    if listWindow<>nil then FillEditorList;
    ReleaseCallbacks
end;

{Let the BBS own the event loop. A blocking ModalDialog here would stop callers
 while the sysop edits preferences. QuasiModal limits window interaction without
 stopping host work, and each registered window retains its callback code.}
function OpenChild(resourceID: Integer; callback: ProcPtr): Boolean;
var registered: Boolean;
begin
    OpenChild := false;
    if childWindow<>nil then begin SelectWindow(childWindow); exit(OpenChild) end;
    childWindow := GetNewDialog(resourceID,nil,Pointer(-1));
    if childWindow=nil then exit(OpenChild);
    registered := BBSDialog(childWindow,callback,@CloseChild,@DisposeChild,true,host^.procs);
    if not registered then begin DisposeDialog(childWindow); childWindow := nil; exit(OpenChild) end;
    RetainCallbacks;
    QuasiModal(childWindow,true,host^.procs); SetDefaultButton(childWindow); OpenChild := true
end;

function TemplateItem(index: Integer): Integer;
begin
    case index of
        0: TemplateItem := 27; 1: TemplateItem := 23; 2: TemplateItem := 25;
        3: TemplateItem := 21; 4: TemplateItem := 19; 5: TemplateItem := 29;
        6: TemplateItem := 17; 7: TemplateItem := 33; 8: TemplateItem := 31;
        9: TemplateItem := 15; 10: TemplateItem := 2; 11: TemplateItem := 4;
        14: TemplateItem := 8;
        otherwise TemplateItem := 0
    end
end;

procedure RefreshPrefs;
begin ChangedResource(Handle(prefs)); WriteResource(Handle(prefs)) end;

procedure ClosePrefs(d: DialogPtr);
var i,item: Integer;
begin
    for i := 0 to 14 do begin
        item := TemplateItem(i);
        if item<>0 then GetEB(d,item,@prefs^^.text[i],host^.procs)
    end;
    prefs^^.options[4] := ord(GetCtl(d,9,host^.procs));
    RefreshPrefs; BBSRmveDlog(d,host^.procs)
end;

procedure DisposePrefs(d: DialogPtr);
begin
    preferencesWindow := nil; DisposeDialog(d); ReleaseCallbacks
end;

function DefaultFlag(item: Integer): Integer;
begin
    case item of
        5: DefaultFlag := 1; 6: DefaultFlag := 3; 7: DefaultFlag := 2;
        8: DefaultFlag := 0; 9: DefaultFlag := 5; 10: DefaultFlag := 6;
        otherwise DefaultFlag := 7
    end
end;

procedure DefaultsEvent(hit: Integer; event: EventRecord; d: DialogPtr);
var i: Integer;
begin
    if (hit>=5) and (hit<=11) then SetCtl(d,hit,not GetCtl(d,hit,host^.procs),host^.procs);
    {The shipped defaults dialog treats either dismissal button as acceptance.
     These edits remain in PRFS until the enclosing preferences are saved.}
    if (hit=1) or (hit=2) then begin
        for i := 5 to 11 do prefs^^.options[DefaultFlag(i)] := ord(GetCtl(d,i,host^.procs));
        GetEB(d,13,@prefs^^.text[12],host^.procs); GetEB(d,15,@prefs^^.text[13],host^.procs);
        {Do not write the resource from this child dialog.}
    end;
    if (hit=1) or (hit=2) then CloseChild(d)
end;

procedure EditDefaults;
var i: Integer;
begin
    if not OpenChild(135,@DefaultsEvent) then exit(EditDefaults);
    for i := 5 to 11 do SetCtl(childWindow,i,prefs^^.options[DefaultFlag(i)]<>0,host^.procs);
    SetEB(childWindow,13,prefs^^.text[12],host^.procs); SetEB(childWindow,15,prefs^^.text[13],host^.procs);
    ShowWindow(childWindow)
end;

procedure LinkEvent(hit: Integer; event: EventRecord; d: DialogPtr);
var s: Str255;
begin
    if (hit=6) or (hit=11) then SetCtl(d,hit,not GetCtl(d,hit,host^.procs),host^.procs);
    if hit=1 then begin
        GetEB(d,7,@s,host^.procs);
        if s='' then begin s[0] := chr(1); s[1] := chr(13) end;
        if length(s)>80 then s[0] := chr(80);
        StoreText(@editedRow.trigger,s);
        GetEB(d,10,@s,host^.procs); if length(s)>11 then s[0] := chr(11);
        StoreText(@editedRow.keyword,s);
        editedRow.mode := GetCtlVal(d,5,host^.procs); editedRow.sensitive := ord(GetCtl(d,6,host^.procs));
        editedRow.returns := ord(GetCtl(d,11,host^.procs));
        prefs^^.rows[editedIndex] := editedRow; newCommand := false
    end else if (hit=2) and newCommand then begin
        numberOfLinks := numberOfLinks-1;
        HUnlock(Handle(prefs)); SetHandleSize(Handle(prefs),3848+100*numberOfLinks); HLock(Handle(prefs));
        newCommand := false
    end;
    if (hit=1) or (hit=2) then CloseChild(d)
end;

{Existing rows are edited in a copy. A new command reserves its blank row now,
 as in the original; Cancel removes that provisional row, while OK fills it.}
procedure EditLink(index: Integer);
var empty: Handle; size: LongInt;
begin
    if not OpenChild(131,@LinkEvent) then exit(EditLink);
    editedIndex := index; newCommand := index=0;
    if index>0 then editedRow := prefs^^.rows[index]
    else begin
        empty := NewHandleClear(SizeOf(editedRow));
        if empty=nil then begin newCommand := false; CloseChild(childWindow); exit(EditLink) end;
        BlockMove(empty^,@editedRow,SizeOf(editedRow)); DisposeHandle(empty);
        size := GetHandleSize(Handle(prefs)); HUnlock(Handle(prefs));
        SetHandleSize(Handle(prefs),size+100);
        if MemError<>noErr then begin HLock(Handle(prefs)); newCommand := false; CloseChild(childWindow); exit(EditLink) end;
        HLock(Handle(prefs)); numberOfLinks := numberOfLinks+1; editedIndex := numberOfLinks;
        prefs^^.rows[editedIndex] := editedRow; FillEditorList
    end;
    SetCtlVal(childWindow,5,editedRow.mode,host^.procs); SetCtl(childWindow,6,editedRow.sensitive<>0,host^.procs);
    SetCtl(childWindow,11,editedRow.returns<>0,host^.procs);
    SetEB(childWindow,7,editedRow.trigger,host^.procs); SetEB(childWindow,10,editedRow.keyword,host^.procs);
    ShowWindow(childWindow)
end;

function RoomActionText(h: Handle; index: Integer): Str255;
var p: LongInt; i,n: Integer;
begin
    RoomActionText := ''; if h=nil then exit(RoomActionText); p := 2;
    for i := 1 to index do begin
        if p>=GetHandleSize(h) then exit(RoomActionText);
        n := Byte(OffsetPtr(h^,p)^);
        if p+n>=GetHandleSize(h) then exit(RoomActionText);
        if i=index then RoomActionText := ReadText(OffsetPtr(h^,p));
        p := p+n+1
    end
end;

{Original $0C82 updates one STR# entry at a time. Preserve entries after the
 eight editable templates and retain the original Changed/Write boundary for
 each edit. The release ignored Munger/PtrAndHand errors after a valid handle;
 keep that behavior explicit rather than claiming it was reliable on low memory.}
function SetActionText(h: Handle; index: Integer; s: Str255): OSErr;
var offset: LongInt; i: Integer; blank: Byte; err: OSErr; ignored: LongInt;
begin
    SetActionText := -1; if index<1 then exit(SetActionText);
    if h=nil then begin SetActionText := ResError; exit(SetActionText) end;
    if index>RoomWord(h^)^ then begin
        blank := 0;
        for i := RoomWord(h^)^+1 to index-1 do err := PtrAndHand(@blank,h,1);
        err := PtrAndHand(@s,h,length(s)+1); RoomWord(h^)^ := index
    end else begin
        offset := 2;
        for i := 1 to index-1 do offset := offset+1+Byte(OffsetPtr(h^,offset)^);
        ignored := Munger(h,offset,nil,1+Byte(OffsetPtr(h^,offset)^),@s,length(s)+1)
    end;
    ChangedResource(h); WriteResource(h); SetActionText := noErr
end;

{Keep the resource ID across events, not its handle: a caller can perform this
 action and release its resource while the editor is open. Reacquire it in the
 correct resource file each time, then restore the host's resource context.}
procedure ActionEvent(hit: Integer; event: EventRecord; d: DialogPtr);
var h,duplicate: Handle; i,id,previous: Integer; name,text,number: Str255; err: OSErr;
begin
    previous := CurResFile; UseResFile(HomeResFile(Handle(prefs)));
    h := nil; id := editedActionID;
    if editingExistingAction then h := Get1Resource('ACTS',id);
    if editingExistingAction and (h=nil) then begin UseResFile(previous); CloseChild(d); exit(ActionEvent) end;
    name := '';
    if hit=1 then begin
        GetEB(d,5,@name,host^.procs); name := RoomUpper(name);
        if name='' then begin
            BetterAlertUser('You must specify an action name.',host^.procs);
            if h<>nil then ReleaseResource(h);
            UseResFile(previous); exit(ActionEvent)
        end;
        if name<>RoomUpper(editedActionName) then begin
            SetResLoad(false); duplicate := Get1NamedResource('ACTS',name); SetResLoad(true);
            if duplicate<>nil then begin
                BetterAlertUser('There is already an action of that name.',host^.procs);
                ReleaseResource(duplicate); if h<>nil then ReleaseResource(h);
                UseResFile(previous); exit(ActionEvent)
            end
        end;
        if h=nil then begin
            h := newActionData; id := Unique1ID('ACTS'); AddResource(h,'ACTS',id,name);
            newActionData := nil
        end else SetResInfo(h,id,name);
        for i := 1 to 8 do begin
            GetEB(d,5+2*i,@text,host^.procs); err := SetActionText(h,i,text);
            NumToString(i,number); CheckErr(err,concat('EditAction:',number),host^.procs)
        end;
        ChangedResource(h); WriteResource(h)
    end;
    if h<>nil then ReleaseResource(h);
    UseResFile(previous);
    if (hit=1) or (hit=2) then CloseChild(d)
end;

procedure EditAction(h: Handle);
var i,id: Integer; kind: ResType; name: Str255;
begin
    if childWindow<>nil then begin SelectWindow(childWindow); exit(EditAction) end;
    if h=nil then begin newActionData := NewHandleClear(2); if newActionData=nil then exit(EditAction) end;
    if not OpenChild(129,@ActionEvent) then begin
        if newActionData<>nil then begin DisposeHandle(newActionData); newActionData := nil end;
        exit(EditAction)
    end;
    editingExistingAction := h<>nil; name := '';
    if h<>nil then GetResInfo(h,id,kind,name) else id := 0;
    editedActionID := id; editedActionName := name;
    SetEB(childWindow,5,name,host^.procs);
    for i := 1 to 8 do SetEB(childWindow,5+2*i,RoomActionText(h,i),host^.procs);
    ShowWindow(childWindow)
end;

procedure DrawEditorList(d: DialogPtr; item: Integer);
var r: Rect; t: Integer; h: Handle; oldPort: GrafPtr;
begin
    if editorList=nil then exit(DrawEditorList);
    GetPort(oldPort); SetPort(d);
    GetDItem(d,item,t,h,r); LUpdate(d^.visRgn,editorList);
    {Original $2580 expands three edges around the list, leaving its right
     edge beside the scrollbar unchanged.}
    r.top := r.top-1; r.bottom := r.bottom+1; r.left := r.left-1;
    FrameRect(r); SetPort(oldPort)
end;

function EditorCellText(index: Integer): Str255;
var cell: Point; size: Integer; s: Str255;
begin
    SetPt(cell,0,index); size := 255; LGetCell(@s[1],size,cell,editorList);
    s[0] := chr(size); EditorCellText := s
end;

procedure FillEditorList;
var i,n,index,id,previous: Integer; row: RoomRow; labelText: Str255; found: Boolean;
    cell: Point; res: Handle; kind: ResType;
begin
    if editorList=nil then exit(FillEditorList);
    previous := CurResFile; UseResFile(HomeResFile(Handle(prefs)));
    LDelRow(0,0,editorList);
    if editorCommands then n := numberOfLinks else n := Count1Resources('ACTS');
    for i := 1 to n do begin
        if editorCommands then begin
            row := prefs^^.rows[i]; labelText := MakeLinkString(row); index := i-1
        end else begin
            SetResLoad(false); res := Get1IndResource('ACTS',i); SetResLoad(true);
            GetResInfo(res,id,kind,labelText); ReleaseResource(res);
            index := 0; found := false;
            while (index<i-1) and not found do begin
                found := IsBefore(labelText,EditorCellText(index),host^.procs);
                if not found then index := index+1
            end
        end;
        index := LAddRow(1,index,editorList); SetPt(cell,0,index);
        LSetCell(@labelText[1],length(labelText),cell,editorList)
    end;
    UseResFile(previous)
end;

procedure SetCommandCell(index: Integer; s: Str255);
var cell: Point;
begin
    SetPt(cell,0,index-1); LSetCell(@s[1],length(s),cell,editorList)
end;

{Move the whole 100-byte command, including flags, to just after another row.
 Row zero means before the first row. The table order is command precedence.}
procedure MoveAfter(source,after: Integer);
var held: RoomRow; i: Integer;
begin
    if (source<1) or (source>numberOfLinks) or (after<0) or (after>numberOfLinks) then exit(MoveAfter);
    if (source=after) or (source=after+1) then exit(MoveAfter);
    held := prefs^^.rows[source];
    if source<after then begin
        for i := source to after-1 do prefs^^.rows[i] := prefs^^.rows[i+1];
        prefs^^.rows[after] := held
    end else begin
        for i := source downto after+2 do prefs^^.rows[i] := prefs^^.rows[i-1];
        prefs^^.rows[after+1] := held
    end;
    for i := 1 to numberOfLinks do begin
        held := prefs^^.rows[i];
        SetCommandCell(i,MakeLinkString(held))
    end
end;

procedure CloseList(d: DialogPtr);
begin BBSRmveDlog(d,host^.procs) end;

{The original drag follows only the vertical mouse coordinate. Near either
 edge it scrolls a row every four ticks and includes that scroll in the final
 displacement. Releasing outside the list cancels the move.}
function MyDragListItem(list: ListHandle; start: Point; r: Rect): LongInt;
var current,next,resultPoint: Point; outline: Rect; inside: Boolean;
    lastTick: LongInt; scrolled,rowHeight,direction: Integer;
    dragPattern,normalPattern: Pattern; result: LongInt;
begin
    current := start; outline := r; scrolled := 0; rowHeight := r.bottom-r.top;
    GetIndPattern(dragPattern,128,1); GetIndPattern(normalPattern,128,2);
    PenPat(dragPattern); PenMode(srcXor); FrameRect(outline); inside := true; lastTick := TickCount;
    while WaitMouseUp do begin
        GetMouse(next); next.h := start.h;
        if next.v<>current.v then begin
            if inside then FrameRect(outline);
            OffsetRect(outline,0,next.v-current.v); current := next;
            inside := (current.v>=list^^.rView.top) and (current.v<=list^^.rView.bottom);
            if inside then FrameRect(outline)
        end;
        if inside then if TickCount>lastTick+4 then begin
            direction := 0;
            if current.v<=list^^.rView.top+rowHeight div 2 then begin
                if GetCtlValue(list^^.vScroll)>0 then direction := -1
            end else if current.v>=list^^.rView.bottom-rowHeight div 2 then
                if GetCtlValue(list^^.vScroll)<GetCtlMax(list^^.vScroll) then direction := 1;
            if direction<>0 then begin
                FrameRect(outline); PenMode(srcCopy); PenPat(normalPattern);
                LScroll(0,direction,list);
                PenMode(srcXor); PenPat(dragPattern); FrameRect(outline);
                scrolled := scrolled+direction*rowHeight; lastTick := TickCount
            end
        end
    end;
    if inside then FrameRect(outline);
    PenPat(normalPattern); PenMode(srcCopy);
    result := $80008000;
    if inside then begin
        resultPoint.v := scrolled+current.v-start.v; resultPoint.h := start.h;
        BlockMove(@resultPoint,@result,4)
    end;
    MyDragListItem := result
end;

function DragRoutine: Boolean;
var cell,selected,origin,displacement: Point; r: Rect; delta: LongInt;
    i,after,rowHeight: Integer; found: Boolean;
begin
    DragRoutine := false;
    if editorList=nil then exit(DragRoutine);
    if editorList^^.dataBounds.bottom<=0 then exit(DragRoutine);
    origin := editorList^^.mouseLoc; SetPt(cell,0,0);
    while LGetSelect(true,cell,editorList) do LSetSelect(false,cell,editorList);
    found := false; i := 0;
    while (i<editorList^^.dataBounds.bottom) and not found do begin
        SetPt(selected,0,i); LRect(r,selected,editorList);
        found := PtInRect(origin,r); if not found then i := i+1
    end;
    if not found then exit(DragRoutine);
    LSetSelect(true,selected,editorList);
    if StillDown then begin
        delta := MyDragListItem(editorList,origin,r);
        BlockMove(@delta,@displacement,4); rowHeight := r.bottom-r.top;
        if (delta<>$80008000) and (displacement.v<>0) and (rowHeight>0) then begin
            if displacement.v>=0 then after := displacement.v div rowHeight
            else after := (displacement.v+1) div rowHeight-1;
            after := selected.v+after;
            if after>=numberOfLinks then after := numberOfLinks-1;
            if after< -1 then after := -1;
            if (after<>selected.v) and (after<>selected.v-1) then begin
                lastSelected := -1; LDoDraw(false,editorList);
                MoveAfter(selected.v+1,after+1); LDoDraw(true,editorList);
                DrawEditorList(listWindow,4);
                if displacement.v>=0 then selected.v := after else selected.v := after+1
            end
        end
    end;
    SetPt(cell,0,0);
    while LGetSelect(true,cell,editorList) do LSetSelect(false,cell,editorList);
    LSetSelect(true,selected,editorList)
end;

procedure ReloadPreferences;
var previous,i: Integer; room: RoomHandle;
begin
    previous := CurResFile; UseResFile(HomeResFile(Handle(prefs)));
    HUnlock(Handle(prefs)); ReleaseResource(Handle(prefs));
    prefs := RoomPrefsHandle(Get1Resource('PRFS',0));
    numberOfLinks := 0;
    if prefs<>nil then begin
        numberOfLinks := (GetHandleSize(Handle(prefs))-3848) div 100;
        MoveHHi(Handle(prefs)); HLock(Handle(prefs))
    end;
    {Cancel reloads the resource, so every connected caller must follow the new
     handle rather than retaining a pointer into the discarded working copy.}
    for i := 1 to host^.entryCount do begin
        room := EntryRoom(i); if room<>nil then room^^.prefs := prefs
    end;
    UseResFile(previous)
end;

procedure ExportActionList;
var reply: SFReply; where: Point; refNum,i,n,previous,volume: Integer; busy: CursHandle;
    err: OSErr; count,position,directory: LongInt; s,number,prompt: Str255;
    procedure WriteText(s: Str255);
    begin count := length(s); err := FSWrite(refNum,count,@s[1]) end;
begin
    where.v := 40; where.h := 40; prompt := 'Save action list as:';
    SFPutFile(where,@prompt,'Action List.txt',nil,reply);
    if not reply.good then exit(ExportActionList);
    volume := -RoomWord($214)^; directory := RoomLong($398)^;
    previous := CurResFile; UseResFile(0); busy := GetCursor(4); UseResFile(previous);
    if busy<>nil then SetCursor(busy^^);
    err := HCreate(volume,directory,reply.fName,'PBAD','TEXT');
    err := HOpen(volume,directory,reply.fName,fsWrPerm,refNum);
    if err<>noErr then begin
        CheckErr(err,'Build Action List',host^.procs); InitCursor; exit(ExportActionList)
    end;
    err := SetFPos(refNum,fsFromStart,0); n := editorList^^.dataBounds.bottom;
    for i := 1 to n do begin
        s := EditorCellText(i-1);
        if i mod 4=0 then s := concat(s,chr(13),chr(10))
        else if i<n then while length(s)<20 do s := concat(s,' ');
        WriteText(s)
    end;
    s := ''; if n mod 4<>0 then s := concat(chr(13),chr(10));
    NumToString(n,number);
    WriteText(concat(s,chr(13),chr(10),'Total Actions : ',number,chr(13),chr(10),chr(10)));
    err := GetFPos(refNum,position); if err=noErr then err := SetEOF(refNum,position);
    CloseFile(refNum,host^.procs); InitCursor
end;

procedure DisposeList(d: DialogPtr);
begin
    QuasiModal(d,false,host^.procs);
    if editorList<>nil then LDispose(editorList);
    editorList := nil; listWindow := nil; DisposeDialog(d); ReleaseCallbacks
end;

procedure ListEvent(hit: Integer; event: EventRecord; d: DialogPtr);
var cell,where: Point; index,i,previous: Integer; res: Handle;
    oldPort: GrafPtr; ignored: Boolean; now: LongInt;
begin
    if editorList=nil then exit(ListEvent);
    previous := CurResFile; UseResFile(HomeResFile(Handle(prefs)));
    GetPort(oldPort); SetPort(d);
    if hit=4 then begin
        where := event.where; GlobalToLocal(where); editorList^^.mouseLoc := where;
        {The release passes no modifiers: Shift/Cmd do not change selection.}
        ignored := LClick(where,0,editorList)
    end;
    SetPt(cell,0,0); index := 0;
    if LGetSelect(true,cell,editorList) then index := cell.v+1;
    if hit=4 then begin
        if index=0 then begin lastSelected := -1; lastClickTime := 0 end
        else begin
            now := TickCount;
            if (lastSelected=index-1) and (now<=lastClickTime+GetDblTime) then hit := 6
            else begin lastSelected := index-1; lastClickTime := now end
        end
    end;
    if hit=5 then begin
        if editorCommands then EditLink(0) else EditAction(nil)
    end else if (index>0) and ((hit=6) or (hit=7)) then begin
        if editorCommands then begin
            if hit=6 then EditLink(index)
            else begin
                for i := index to numberOfLinks-1 do prefs^^.rows[i] := prefs^^.rows[i+1];
                numberOfLinks := numberOfLinks-1;
                HUnlock(Handle(prefs)); SetHandleSize(Handle(prefs),3848+100*numberOfLinks);
                HLock(Handle(prefs)); FillEditorList; lastSelected := -1
            end
        end else begin
            res := Get1NamedResource('ACTS',EditorCellText(index-1));
            if hit=6 then EditAction(res)
            else begin RmveResource(res); if ResError=noErr then DisposeHandle(res); FillEditorList end
        end
    end;
    if (index=0) and ((hit=6) or (hit=7)) then SysBeep(5);
    if (hit=8) and not editorCommands then ExportActionList;
    if editorCommands then begin
        if hit=1 then RefreshPrefs
        else if hit=2 then ReloadPreferences
    end else if (hit=1) or (hit=2) then RefreshPrefs;
    SetPort(oldPort); UseResFile(previous);
    if (hit=1) or (hit=2) then CloseList(d)
end;

procedure EditList(commands: Boolean);
var r,bounds: Rect; cell: Point; item: Integer; itemHandle: Handle;
    oldPort: GrafPtr; registered: Boolean;
begin
    if listWindow<>nil then begin SelectWindow(listWindow); exit(EditList) end;
    if commands then item := 133 else item := 132;
    listWindow := GetNewDialog(item,nil,Pointer(-1)); if listWindow=nil then exit(EditList);
    editorCommands := commands;
    GetPort(oldPort); SetPort(listWindow);
    GetDItem(listWindow,4,item,itemHandle,r); SetDItem(listWindow,4,item,@DrawEditorList,r);
    r.right := r.right-16; SetRect(bounds,0,0,1,0); SetPt(cell,0,0);
    editorList := LNew(r,bounds,cell,0,listWindow,true,false,false,true);
    if editorList=nil then begin DisposeDialog(listWindow); listWindow := nil; SetPort(oldPort); exit(EditList) end;
    if commands then editorList^^.lClickLoop := @DragRoutine;
    lastSelected := -1; lastClickTime := TickCount-GetDblTime;
    registered := BBSDialog(listWindow,@ListEvent,@CloseList,@DisposeList,true,host^.procs);
    if not registered then begin
        LDispose(editorList); editorList := nil; DisposeDialog(listWindow); listWindow := nil
    end else begin
        RetainCallbacks;
        QuasiModal(listWindow,true,host^.procs); SetDefaultButton(listWindow); FillEditorList; ShowWindow(listWindow)
    end;
    SetPort(oldPort)
end;
procedure EditFile(s: Str255; volume: Integer; directory: LongInt; p: ProcArray);
inline $205F,$2068,$040C,$4E90;

function PrefsBasePath: Str255;
var s: Str255;
begin
    PathNameFromDirID(RoomLong(OffsetPtr(Ptr(host),100))^,
        RoomWord(OffsetPtr(Ptr(host),76))^,@s,host^.procs);
    PrefsBasePath := s
end;

function FixPrefsPath(s: Str255): Str255;
var base: Str255;
begin
    if s<>'' then if s[1]=':' then begin
        {Original $0A92 strips the base's final byte before adding the relative
         path's leading colon; PathNameFromDirID normally supplies that colon.}
        base := PrefsBasePath; if base<>'' then delete(base,length(base),1);
        s := concat(base,s)
    end;
    FixPrefsPath := s
end;

function SimplifyPrefsPath(s: Str255): Str255;
var base: Str255;
begin
    base := PrefsBasePath;
    if length(s)>=length(base) then
        if copy(s,1,length(base))=base then
            s := concat(':',copy(s,length(base)+1,length(s)-length(base)));
    SimplifyPrefsPath := s
end;

procedure PrefsEvent(item: Integer; event: EventRecord; d: DialogPtr);
var reply: SFReply; types: SFTypeList; where: Point; name,path: Str255; previous: Integer; err: OSErr;
begin
    previous := CurResFile; UseResFile(HomeResFile(Handle(prefs)));
    case item of
        5: begin
            where.v := 55; where.h := 80; types[0] := 'TEXT';
            SFGetFile(where,'',nil,1,@types,nil,reply);
            if reply.good then begin
                {The release takes the selected directory from Standard File's
                 low-memory globals, not the reply's working-directory refnum.}
                PathNameFromDirID(RoomLong($398)^,-RoomWord($214)^,@path,host^.procs);
                SetEB(d,4,SimplifyPrefsPath(concat(path,reply.fName)),host^.procs)
            end
        end;
        6: begin
            GetEB(d,4,@path,host^.procs);
            if path='' then SysBeep(5)
            else begin
                path := FixPrefsPath(path); err := noErr;
                if not FileExists(path,0,0,host^.procs) then err := HCreate(0,0,path,'PBAD','TEXT');
                if err=noErr then EditFile(path,0,0,host^.procs) else SysBeep(5)
            end
        end;
        9: SetCtl(d,item,not GetCtl(d,item,host^.procs),host^.procs);
        10: EditDefaults;
        11: EditList(false);
        12: EditList(true);
        13: BetterAlertUser('Temporarily out of service.',host^.procs);
        otherwise
    end;
    UseResFile(previous)
end;

procedure ShowPreferences;
var i,item,font: Integer; registered: Boolean; module: Handle;
begin
    if preferencesWindow<>nil then begin SelectWindow(preferencesWindow); exit(ShowPreferences) end;
    preferencesWindow := GetNewDialog(128,nil,Pointer(-1)); if preferencesWindow=nil then exit(ShowPreferences);
    module := HandleAt(Handle(RoomPointer(OffsetPtr(Ptr(host),42))^),chatModuleID);
    if module<>nil then SetWTitle(preferencesWindow,ReadText(OffsetPtr(module^,4)));
    RetainCallbacks;
    registered := BBSDialog(preferencesWindow,@PrefsEvent,@ClosePrefs,@DisposePrefs,false,host^.procs);
    if not registered then begin DisposePrefs(preferencesWindow); exit(ShowPreferences) end;
    GetFNum('Geneva',font); SetDlgFont(font,9,host^.procs);
    for i := 0 to 14 do begin
        item := TemplateItem(i); if item<>0 then SetEB(preferencesWindow,item,prefs^^.text[i],host^.procs)
    end;
    SetCtl(preferencesWindow,9,prefs^^.options[4]<>0,host^.procs); ShowWindow(preferencesWindow)
end;
