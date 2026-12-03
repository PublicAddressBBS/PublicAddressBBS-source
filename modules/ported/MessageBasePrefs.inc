{Message Base's MPRF resource has a 280-byte header followed by 518-byte
 command rows. Edits are provisional until the command-list OK button writes
 the resource; Cancel releases and reloads it. Runtime contexts retain the
 address of mbPrefs, so a reloaded handle is seen by every caller.}
type MBBooleanPtr = ^Boolean;
     MBCommandBytes = packed array[0..517] of Byte;
var mbList: ListHandle;
    mbSelectedRow, mbEditedIndex: Integer;
    mbLastClick: LongInt;
    mbNewCommand: Boolean;

function MBCommand(index: Integer): Ptr;
begin MBCommand := MBAt(mbPrefs^,Integer(LongInt(index)*518-238)) end;

{The release uses word index arithmetic, including its overflow. Keyword
 addresses add the fixed20-byte displacement after sign-extending the index.}
function MBPrefsField(index,fieldOffset: Integer): Ptr;
begin
    if fieldOffset=258 then MBPrefsField := MBAt(mbPrefs^,LongInt(Integer(LongInt(index)*518))+20)
    else MBPrefsField := MBAt(mbPrefs^,Integer(LongInt(index)*518-238+fieldOffset))
end;

procedure MBClobberPreferences(d: DialogPtr);
begin
    if d=mbPrefsDialog then begin
        mbPrefsOpen := false; UnLockModule(mbHost^.procs)
    end;
    DisposeDialog(d)
end;

procedure MBClosePreferences(d: DialogPtr);
var s: Str255;
begin
    if d=mbPrefsDialog then begin
        GetEB(mbPrefsDialog,2,@s,mbHost^.procs);
        if length(s)>10 then s[0] := chr(10);
        MBStoreText(mbPrefs^,s);
        GetEB(mbPrefsDialog,5,@s,mbHost^.procs);
        if length(s)>10 then s[0] := chr(10);
        MBStoreText(MBAt(mbPrefs^,12),s);
        GetEB(mbPrefsDialog,7,@s,mbHost^.procs);
        MBStoreText(MBAt(mbPrefs^,24),s);
        ChangedResource(mbPrefs); WriteResource(mbPrefs)
    end;
    BBSRmveDlog(d,mbHost^.procs)
end;

{The displayed trigger is the low byte of the stored word. Keep the original
 wording, including conditional threading and the message-list-change flag.}
function MBCommandLabel(row: Ptr): Str255;
var s,key: Str255;
begin
    key := ' '; key[1] := chr(MBAt(row,1)^);
    if MBAt(row,515)^<>0 then s := 'If threading Msg base, when "'
    else s := 'When "';
    s := concat(s,key,'" is pressed, display "',MBReadText(MBAt(row,2)),
                '" and link to "',MBReadText(MBAt(row,258)),'"');
    if MBAt(row,514)^<>0 then s := concat(s,', and return when done');
    if MBAt(row,516)^<>0 then s := concat(s,' (Might modify Msg list)');
    MBCommandLabel := s
end;

procedure MBSetCommandCell(index: Integer);
var s: Str255; cell: Point;
begin
    s := MBCommandLabel(MBCommand(index)); SetPt(cell,0,index-1);
    LSetCell(@s[1],length(s),cell,mbList)
end;

procedure MBSetItemProc(d: DialogPtr; item: Integer; callback: ProcPtr);
var kind: Integer; h: Handle; r: Rect;
begin
    GetDItem(d,item,kind,h,r); SetDItem(d,item,kind,Handle(callback),r)
end;

procedure MBEditorAppearance(d: DialogPtr);
var font: Integer;
begin
    GetFNum('Geneva',font); SetDlgFont(font,9,mbHost^.procs);
    MBSetItemProc(d,3,ProcPtr(MBPointer(Ptr(mbHost),462)^))
end;

procedure MBToggleControl(d: DialogPtr; item: Integer);
var kind,value: Integer; h: Handle; r: Rect;
begin
    GetDItem(d,item,kind,h,r); value := GetCtlValue(ControlHandle(h))-1;
    if value<0 then value := -value;
    SetCtlValue(ControlHandle(h),value)
end;

procedure MBEditCommand(index: Integer); forward;

procedure MBCommandEvent(hit: Integer; event: EventRecord; d: DialogPtr);
var s: Str255; cell: Point;
begin
    case hit of
        10,11,12: MBToggleControl(d,hit);
        1: begin
            GetEB(d,5,@s,mbHost^.procs);
            if length(s)=0 then s := chr(13);
            MBWord(MBCommand(mbEditedIndex),0)^ := ord(s[1]);
            GetEB(d,7,@s,mbHost^.procs);
            MBStoreText(MBPrefsField(mbEditedIndex,2),s);
            GetEB(d,9,@s,mbHost^.procs);
            MBStoreText(MBPrefsField(mbEditedIndex,258),s);
            MBPrefsField(mbEditedIndex,514)^ := ord(GetCtl(d,10,mbHost^.procs));
            MBPrefsField(mbEditedIndex,515)^ := ord(GetCtl(d,11,mbHost^.procs));
            MBPrefsField(mbEditedIndex,516)^ := ord(GetCtl(d,12,mbHost^.procs));
            MBSetCommandCell(mbEditedIndex); SetPt(cell,0,mbEditedIndex-1);
            LDraw(cell,mbList); mbNewCommand := false;
            BBSRmveDlog(d,mbHost^.procs)
        end;
        2: begin
            if mbNewCommand then begin
                mbNewCommand := false; mbCommandCount := mbCommandCount-1;
                SetHandleSize(mbPrefs,Integer(280+LongInt(mbCommandCount)*518));
                LDelRow(1,mbEditedIndex-1,mbList)
            end;
            BBSRmveDlog(d,mbHost^.procs)
        end;
        otherwise
    end
end;

procedure MBEditCommand(index: Integer);
var d: DialogPtr; registered: Boolean; key: Str255;
begin
    mbEditedIndex := index; d := GetNewDialog(132,nil,WindowPtr(-1));
    registered := BBSDialog(d,@MBCommandEvent,@MBClosePreferences,
                           @MBClobberPreferences,true,mbHost^.procs);
    QuasiModal(d,true,mbHost^.procs); MBEditorAppearance(d);
    key := '';
    if MBWord(MBCommand(index),0)^<>13 then begin
        key := ' '; key[1] := chr(MBPrefsField(index,1)^)
    end;
    SetEB(d,5,key,mbHost^.procs);
    SetEB(d,7,MBReadText(MBPrefsField(index,2)),mbHost^.procs);
    SetEB(d,9,MBReadText(MBPrefsField(index,258)),mbHost^.procs);
    SetCtl(d,10,MBBooleanPtr(MBPrefsField(index,514))^,mbHost^.procs);
    SetCtl(d,11,MBBooleanPtr(MBPrefsField(index,515))^,mbHost^.procs);
    SetCtl(d,12,MBBooleanPtr(MBPrefsField(index,516))^,mbHost^.procs);
    ShowWindow(d); DrawDialog(d); ValidRect(d^.portRect)
end;

procedure MBCommandsEvent(hit: Integer; event: EventRecord; d: DialogPtr);
var clicked,selected: Point; ignored: Boolean; tick: LongInt; added: Integer;
begin
    case hit of
        1: begin
            ChangedResource(mbPrefs); WriteResource(mbPrefs);
            BBSRmveDlog(d,mbHost^.procs)
        end;
        2: begin
            HUnlock(mbPrefs); ReleaseResource(mbPrefs);
            mbPrefs := Get1Resource('MPRF',0);
            if mbPrefs<>nil then begin
                MoveHHi(mbPrefs); HLock(mbPrefs);
                mbCommandCount := (GetHandleSize(mbPrefs)-280) div 518
            end;
            BBSRmveDlog(d,mbHost^.procs)
        end;
        4: begin
            clicked := event.where; GlobalToLocal(clicked); mbList^^.mouseLoc := clicked;
            ignored := LClick(clicked,0,mbList); SetPt(selected,0,0);
            if LGetSelect(true,selected,mbList) then begin
                tick := TickCount;
                if mbSelectedRow=selected.v then begin
                    if tick<=mbLastClick+GetDblTime then MBEditCommand(mbSelectedRow+1)
                    else mbLastClick := tick
                end else begin mbSelectedRow := selected.v; mbLastClick := tick end
            end else begin mbLastClick := 0; mbSelectedRow := -1 end
        end;
        5: begin
            mbCommandCount := mbCommandCount+1;
            added := LAddRow(1,mbCommandCount,mbList);
            HUnlock(mbPrefs); SetHandleSize(mbPrefs,Integer(280+LongInt(mbCommandCount)*518));
            MoveHHi(mbPrefs); HLock(mbPrefs);
            MBWord(MBCommand(mbCommandCount),0)^ := 0;
            MBPrefsField(mbCommandCount,2)^ := 0;
            MBPrefsField(mbCommandCount,258)^ := 0;
            MBPrefsField(mbCommandCount,514)^ := 1;
            MBPrefsField(mbCommandCount,515)^ := 0;
            MBPrefsField(mbCommandCount,516)^ := 0;
            mbNewCommand := true; MBEditCommand(mbCommandCount)
        end;
        6: if mbSelectedRow=-1 then SysBeep(5) else MBEditCommand(mbSelectedRow+1);
        7: begin
            if mbSelectedRow=-1 then SysBeep(5)
            else begin
                if mbSelectedRow+1<mbCommandCount then
                    BlockMove(MBCommand(mbSelectedRow+2),MBCommand(mbSelectedRow+1),
                              Integer(LongInt(mbCommandCount-mbSelectedRow-1)*518));
                LDelRow(1,mbSelectedRow,mbList); mbSelectedRow := -1;
                mbCommandCount := mbCommandCount-1
            end
        end;
        otherwise
    end
end;

procedure MBDrawCommandList(d: DialogPtr; item: Integer);
var kind: Integer; h: Handle; r: Rect;
begin
    GetDItem(d,item,kind,h,r); LUpdate(d^.visRgn,mbList);
    r.top := r.top-1; r.bottom := r.bottom+1; r.left := r.left-1;
    FrameRect(r)
end;

{Move a complete row, retaining unused string storage and the final pad byte.
 The destination is one-based "after", with zero meaning the first position.}
procedure MBMoveCommandAfter(source,after: Integer);
var held: MBCommandBytes; i: Integer;
begin
    BlockMove(MBCommand(source),@held,518);
    if source<after then begin
        for i := source to after-1 do begin
            BlockMove(MBCommand(i+1),MBCommand(i),518); MBSetCommandCell(i)
        end;
        BlockMove(@held,MBCommand(after),518); MBSetCommandCell(after)
    end else begin
        for i := source downto after+2 do begin
            BlockMove(MBCommand(i-1),MBCommand(i),518); MBSetCommandCell(i)
        end;
        BlockMove(@held,MBCommand(after+1),518); MBSetCommandCell(after+1)
    end
end;

{The outline follows only the vertical coordinate. Edge scrolling contributes
 to the eventual displacement; release outside the view cancels the move.}
function MBDragListItem(list: ListHandle; start: Point; r: Rect): LongInt;
var current,next,resultPoint: Point; outline: Rect; inside: Boolean;
    lastTick: LongInt; scrolled,rowHeight,direction: Integer;
    dragPattern,normalPattern: Pattern; result: LongInt;
begin
    current := start; outline := r; scrolled := 0; rowHeight := r.bottom-r.top;
    lastTick := TickCount;
    GetIndPattern(dragPattern,128,1); GetIndPattern(normalPattern,128,2);
    PenPat(dragPattern); PenMode(srcXor); FrameRect(outline); inside := true;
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
    PenPat(normalPattern); PenMode(srcCopy); result := $80008000;
    if inside then begin
        resultPoint.v := scrolled+current.v-start.v; resultPoint.h := start.h;
        BlockMove(@resultPoint,@result,4)
    end;
    MBDragListItem := result
end;

function MBDragCommand: Boolean;
var cell,selected,origin,displacement: Point; r: Rect; delta: LongInt;
    i,after,rowHeight: Integer; found,movingUp: Boolean; region: RgnHandle;
begin
    MBDragCommand := false;
    if mbList^^.dataBounds.bottom<=0 then exit(MBDragCommand);
    origin := mbList^^.mouseLoc; SetPt(cell,0,0);
    while LGetSelect(true,cell,mbList) do LSetSelect(false,cell,mbList);
    found := false; i := 0;
    while (i<mbList^^.dataBounds.bottom) and not found do begin
        SetPt(selected,0,i); LRect(r,selected,mbList);
        found := PtInRect(origin,r);
        if found then LSetSelect(true,selected,mbList) else i := i+1
    end;
    if not found then exit(MBDragCommand);
    if StillDown then begin
        region := NewRgn; RectRgn(region,r);
        delta := MBDragListItem(mbList,origin,r); BlockMove(@delta,@displacement,4);
        rowHeight := r.bottom-r.top;
        if (delta<>$80008000) and (displacement.v<>0) then begin
            movingUp := displacement.v<0;
            if movingUp then after := (displacement.v+1) div rowHeight-1
            else after := displacement.v div rowHeight;
            after := selected.v+after;
            if after>=mbList^^.dataBounds.bottom then after := mbList^^.dataBounds.bottom-1;
            if after< -1 then after := -1;
            if (after<>selected.v) and (after<>selected.v-1) then begin
                mbSelectedRow := -1; LDoDraw(false,mbList);
                MBMoveCommandAfter(selected.v+1,after+1); LDoDraw(true,mbList);
                MBDrawCommandList(FrontWindow,4);
                if movingUp then selected.v := after+1 else selected.v := after
            end
        end;
        DisposeRgn(region)
    end;
    SetPt(cell,0,0);
    while LGetSelect(true,cell,mbList) do LSetSelect(false,cell,mbList);
    LSetSelect(true,selected,mbList)
end;

procedure MBOpenCommandList;
var d: DialogPtr; registered: Boolean; kind,i,added: Integer;
    h: Handle; view,bounds: Rect; size: Point;
begin
    d := GetNewDialog(133,nil,WindowPtr(-1));
    registered := BBSDialog(d,@MBCommandsEvent,@MBClosePreferences,
                           @MBClobberPreferences,true,mbHost^.procs);
    MBEditorAppearance(d); mbSelectedRow := -1; mbLastClick := TickCount-GetDblTime;
    MBSetItemProc(d,4,@MBDrawCommandList); GetDItem(d,4,kind,h,view);
    view.right := view.right-16; SetRect(bounds,0,0,1,0); SetPt(size,0,0);
    mbList := LNew(view,bounds,size,0,d,false,false,false,true);
    mbList^^.lClickLoop := @MBDragCommand;
    if mbCommandCount>0 then begin
        added := LAddRow(mbCommandCount,0,mbList);
        for i := 1 to mbCommandCount do MBSetCommandCell(i)
    end;
    LDoDraw(true,mbList); ShowWindow(d); DrawDialog(d); ValidRect(d^.portRect)
end;

procedure MBPreferencesEvent(hit: Integer; event: EventRecord; d: DialogPtr);
begin if hit=3 then MBOpenCommandList end;

procedure MBOpenPreferences(host: MBHostPtr);
var registered: Boolean; font: Integer; module: Ptr; title: Str255;
begin
    if mbPrefs=nil then begin SysBeep(5); exit(MBOpenPreferences) end;
    if mbPrefsOpen then begin SelectWindow(mbPrefsDialog); exit(MBOpenPreferences) end;
    mbPrefsOpen := true; mbPrefsDialog := GetNewDialog(128,nil,WindowPtr(-1));
    module := MBHandle(host^.modules^,LongInt(host^.moduleID-1)*4)^^;
    title := MBReadText(MBAt(module,4)); SetWTitle(mbPrefsDialog,title);
    LockModule(host^.procs);
    registered := BBSDialog(mbPrefsDialog,@MBPreferencesEvent,@MBClosePreferences,
                           @MBClobberPreferences,false,host^.procs);
    GetFNum('Geneva',font); SetDlgFont(font,9,host^.procs);
    SetEB(mbPrefsDialog,2,MBReadText(mbPrefs^),host^.procs);
    SetEB(mbPrefsDialog,5,MBReadText(MBAt(mbPrefs^,12)),host^.procs);
    SetEB(mbPrefsDialog,7,MBReadText(MBAt(mbPrefs^,24)),host^.procs);
    ShowWindow(mbPrefsDialog); DrawDialog(mbPrefsDialog); ValidRect(mbPrefsDialog^.portRect)
end;

{Default literals in the release were copied in rounded blocks, sometimes
 including bytes following the Pascal string. Preserve those unused bytes as
 well as the visible defaults; they are part of the original resource image.}
procedure MBSeedDefault(offset: LongInt; bytes: Str255);
begin BlockMove(@bytes[1],MBAt(mbPrefs^,offset),length(bytes)) end;

procedure MBInitialize(host: MBHostPtr);
begin
    LockModule(host^.procs); mbHost := host; mbModuleID := host^.moduleID;
    mbPrefs := Get1Resource('MPRF',0);
    if mbPrefs=nil then begin
        mbPrefs := NewHandleClear(8050);
        if mbPrefs<>nil then begin
            AddResource(mbPrefs,'MPRF',0,''); mbCommandCount := 0;
            MBSeedDefault(0,concat(chr(10),'PICKTHREAD'));
            MBSeedDefault(12,concat(chr(9),'MSGVIEWER'));
            MBSeedDefault(24,concat('9',chr(26),'P',chr(26),'B',chr(26),'X5[{MESSAGEBASE}{IF THREADING}/{THREAD}{ENDIF}]',chr(26),'P : ',chr(9),'M'));
            MBWord(mbPrefs^,280)^ := 81;
            MBSeedDefault(282,concat(chr(4),'Quit',chr(8),'9',chr(26)));
            MBSeedDefault(538,concat(chr(4),'QUIT',chr(152),chr(4),'Q'));
            MBWord(mbPrefs^,798)^ := 13;
            MBSeedDefault(800,concat(chr(12),'Next Message',chr(8),chr(4),'Q'));
            MBSeedDefault(1056,concat(chr(7),'NEXTMSG'));
            MBAt(mbPrefs^,1312)^ := 1;
            MBWord(mbPrefs^,1316)^ := 43;
            MBSeedDefault(1318,concat(chr(12),'Next Message',chr(8),chr(7),'N'));
            MBSeedDefault(1574,concat(chr(7),'NEXTMSG'));
            MBAt(mbPrefs^,1830)^ := 1;
            MBWord(mbPrefs^,1834)^ := 62;
            MBSeedDefault(1836,concat(chr(12),'Next Message',chr(8),chr(7),'N'));
            MBSeedDefault(2092,concat(chr(7),'NEXTMSG'));
            MBAt(mbPrefs^,2348)^ := 1;
            MBWord(mbPrefs^,2352)^ := 46;
            MBSeedDefault(2354,concat(chr(12),'Next Message',chr(8),chr(7),'N'));
            MBSeedDefault(2610,concat(chr(7),'NEXTMSG'));
            MBAt(mbPrefs^,2866)^ := 1;
            MBWord(mbPrefs^,2870)^ := 45;
            MBSeedDefault(2872,concat(chr(16),'Previous Message',chr(8),chr(7),'N'));
            MBSeedDefault(3128,concat(chr(7),'PREVMSG'));
            MBAt(mbPrefs^,3384)^ := 1;
            MBWord(mbPrefs^,3388)^ := 60;
            MBSeedDefault(3390,concat(chr(16),'Previous Message',chr(8),chr(7),'P'));
            MBSeedDefault(3646,concat(chr(7),'PREVMSG'));
            MBAt(mbPrefs^,3902)^ := 1;
            MBWord(mbPrefs^,3906)^ := 44;
            MBSeedDefault(3908,concat(chr(16),'Previous Message',chr(8),chr(7),'P'));
            MBSeedDefault(4164,concat(chr(7),'PREVMSG'));
            MBAt(mbPrefs^,4420)^ := 1;
            MBWord(mbPrefs^,4424)^ := 61;
            MBSeedDefault(4426,concat(chr(15),'Re-read Message'));
            MBSeedDefault(4682,concat(chr(9),'MSGVIEWER',chr(15),'R'));
            MBAt(mbPrefs^,4938)^ := 1;
            MBWord(mbPrefs^,4942)^ := 80;
            MBSeedDefault(4944,concat(chr(12),'Post Message',chr(8),chr(9),'M'));
            MBSeedDefault(5200,concat(chr(4),'POST',chr(152),chr(12),'P'));
            MBAt(mbPrefs^,5456)^ := 1;
            MBAt(mbPrefs^,5458)^ := 1;
            MBWord(mbPrefs^,5460)^ := 84;
            MBSeedDefault(5462,concat(chr(6),'Thread',chr(8)));
            MBSeedDefault(5718,concat(chr(10),'PICKTHREAD',chr(152)));
            MBAt(mbPrefs^,5974)^ := 1;
            MBAt(mbPrefs^,5975)^ := 1;
            MBAt(mbPrefs^,5976)^ := 1;
            MBWord(mbPrefs^,5978)^ := 82;
            MBSeedDefault(5980,concat(chr(5),'Reply',chr(10),'P'));
            MBSeedDefault(6236,concat(chr(9),'POSTREPLY',chr(5),'R'));
            MBAt(mbPrefs^,6492)^ := 1;
            MBAt(mbPrefs^,6494)^ := 1;
            MBWord(mbPrefs^,6496)^ := 68;
            MBSeedDefault(6498,concat(chr(6),'Delete',chr(8)));
            MBSeedDefault(6754,concat(chr(9),'DELETEMSG',chr(6),'D'));
            MBAt(mbPrefs^,7010)^ := 1;
            MBAt(mbPrefs^,7012)^ := 1;
            MBWord(mbPrefs^,7014)^ := 78;
            MBSeedDefault(7016,concat(chr(16),'Next New Message',chr(8),chr(9),'D'));
            MBSeedDefault(7272,concat(chr(10),'NEXTNEWMSG',chr(152)));
            MBAt(mbPrefs^,7528)^ := 1;
            MBWord(mbPrefs^,7532)^ := 63;
            MBSeedDefault(7534,concat(chr(4),'Help',chr(8),chr(10),'N'));
            MBSeedDefault(7790,concat(chr(7),'MSGHELP'));
            MBAt(mbPrefs^,8046)^ := 1;
            ChangedResource(mbPrefs); WriteResource(mbPrefs)
        end
    end;
    if mbPrefs<>nil then begin
        mbCommandCount := (GetHandleSize(mbPrefs)-280) div 518;
        MoveHHi(mbPrefs); HLock(mbPrefs)
    end
end;
