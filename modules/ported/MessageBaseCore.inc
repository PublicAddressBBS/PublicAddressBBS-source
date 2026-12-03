{Production Message Base ABI. Shared by the public and mail instances; their
 original MPRF resources retain their distinct commands and destinations.}
type
    MBWordPtr = ^Integer;
    MBLongPtr = ^LongInt;
    MBHandlePtr = ^Handle;
    MBPointerPtr = ^Ptr;
    MBHostRecord = record
        signature: LongInt;
        gap04: packed array[4..27] of Byte;
        entryCount: Integer;
        users: Handle;
        gap22: packed array[34..41] of Byte;
        modules: Handle;
        gap2E: packed array[46..137] of Byte;
        rootFolder: FolderInfoHand;
        gap8E: packed array[142..151] of Byte;
        event: Integer;
        gap9A: packed array[154..165] of Byte;
        moduleID: Integer;
        gapA8: packed array[168..171] of Byte;
        entry: Integer;
        gapAE: packed array[174..273] of Byte;
        procs: ProcArray;
    end;
    MBHostPtr = ^MBHostRecord;
    {This 38-byte outer state is private to the module. The 882-byte context
     it owns is shared with the message submodules through user+3736.
     Context offsets used below: 0 visible message number; 4 conference;
     8 MsgHeaderRec; 294 message text; 588 quick-scan cursor; 592 physical-record index;
     596 selected index; 600 physical message record number; 604 number of messages;
     608 display requested; 609 reload requested; 610 rebuild requested;
     611 reader entered by MsgNewScan; 612 request the next scan area;
     614 rebuild callback; 618 selected thread (low word620); 622 thread name;
     878 pointer to this instance's preferences handle. Raw field access keeps
     the archived shared ABI without importing a mismatched v0.9 structure.}
    MBState = record
        context: Handle;
        textFilter: ProcPtr;
        stage: Integer;
        previousFilter: ProcPtr;
        previousThread: LongInt;
        moduleNumber: LongInt;
        gap22: Integer;
        scanPosition: LongInt;
        scratch: Handle;
        gap32: packed array[32..37] of Byte;
    end;
    MBStatePtr = ^MBState;
    MBStateHandle = ^MBStatePtr;
var
    mbHost: MBHostPtr;
    mbPrefs: Handle;
    mbCommandCount,mbModuleID: Integer;
    mbPrefsOpen: Boolean;
    mbPrefsDialog: DialogPtr;

function MBAt(p: Ptr; offset: LongInt): Ptr;
begin MBAt := Ptr(LongInt(p)+offset) end;
function MBWord(p: Ptr; offset: LongInt): MBWordPtr;
begin MBWord := MBWordPtr(MBAt(p,offset)) end;
function MBLong(p: Ptr; offset: LongInt): MBLongPtr;
begin MBLong := MBLongPtr(MBAt(p,offset)) end;
function MBHandle(p: Ptr; offset: LongInt): MBHandlePtr;
begin MBHandle := MBHandlePtr(MBAt(p,offset)) end;
function MBPointer(p: Ptr; offset: LongInt): MBPointerPtr;
begin MBPointer := MBPointerPtr(MBAt(p,offset)) end;
function MBReadText(p: Ptr): Str255;
var s:Str255; n:Integer;
begin n:=p^; if n<0 then n:=n+256; BlockMove(p,@s,n+1); MBReadText:=s end;
procedure MBStoreText(p: Ptr; s:Str255);
begin BlockMove(@s,p,Length(s)+1) end;
function MBPrivate(user:Ptr; moduleID:Integer):MBHandlePtr;
begin MBPrivate:=MBHandle(MBHandle(user,856)^^,LongInt(moduleID-1)*4) end;
function MBUser(host:MBHostPtr; entry:Integer):Ptr;
begin MBUser:=MBHandle(host^.users^,LongInt(entry-1)*4)^^ end;
function MBStateFor(user:Ptr; moduleID:Integer):MBStateHandle;
begin MBStateFor:=MBStateHandle(MBPrivate(user,moduleID)^) end;

{Host CODE 1 $18BD2/$18C18 save and restore user+3736 on user+3740.
 The output callback at user+2718 is saved/restored separately below.}
procedure MBPushUserDirVars(p:ProcArray); inline $205F,$2068,$043C,$4E90;
procedure MBPopUserDirVars(p:ProcArray); inline $205F,$2068,$0440,$4E90;
procedure MBSubstitution(s:Str255;p:ProcArray); inline $205F,$2068,$0448,$4E90;
procedure MBSubstituteBytes(p:Ptr; count:LongInt; procs:ProcArray);
inline $205F,$2068,$044C,$4E90;
procedure MBForward(routine:ProcPtr); inline $205F,$4E90;
procedure MBPushCondition(value:Ptr;size:LongInt;stack:Handle;p:ProcArray);
inline $205F,$2068,$0450,$4E90;
function MBPopCondition(value:Ptr;size:LongInt;stack:Handle;p:ProcArray):Boolean;
inline $205F,$2068,$0454,$4E90;
function MBNumericCondition(s:Str255;value:LongInt;p:ProcArray):Boolean;
inline $205F,$2068,$0458,$4E90;
procedure MBInputNumber(prompt,allowed:Str255;low,high:LongInt;
                       filterIt,CRBefore:Boolean;p:ProcArray);
inline $205F,$2068,$00A4,$4E90;

{$I MessageBasePrefs.inc}

procedure MBDateString(seconds:LongInt;longForm:Boolean;var s:Str255);
inline $3F3C,$0000,$A9ED;

{Original $190C. The host calls this with no arguments, using its current
 caller. Nested modules may change host.moduleID, so use the saved parent ID.
 Preserve existing handle locks when invoked inside the active dispatcher.}
procedure MBFilterText;
label 1;
var user,context:Ptr; state:MBStatePtr; outer:MBStateHandle;
    lockOuter,lockContext,handled,dummy:Boolean; key,value:Str255;
    i:Integer; offset,number:LongInt;
    procedure Forward;
    begin MBForward(MBStateFor(user,mbModuleID)^^.previousFilter) end;
    function Contains(s:Str255):Boolean;
    begin
        offset:=0;
        Contains:=TextSearch(s,charsPtr(@key[1]),Length(key),offset,false,mbHost^.procs)
    end;
    procedure UnhandledCondition;
    begin
        dummy:=MBPopCondition(MBAt(user,2769),1,MBHandle(user,3044)^,mbHost^.procs);
        Forward
    end;
begin
    user:=MBUser(mbHost,mbHost^.entry); outer:=MBStateFor(user,mbModuleID);
    if outer=nil then exit(MBFilterText);
    if MBAt(user,2769)^<>0 then begin Forward; exit(MBFilterText) end;
    lockOuter:=BitAnd(HGetState(Handle(outer)),$80)=0;
    if lockOuter then HLock(Handle(outer));
    state:=outer^;
    lockContext:=BitAnd(HGetState(state^.context),$80)=0;
    if lockContext then HLock(state^.context);
    context:=state^.context^;
    key:=MBReadText(MBAt(user,2788));
    for i:=1 to Length(key) do
        if key[i] in ['a'..'z'] then key[i]:=Chr(Ord(key[i])-32);
    handled:=true;
    if key='MESSAGEBASE' then
        value:=MBReadText(MBHandle(MBHandle(context,4)^^,124)^^)
    else if key='THREAD' then value:=MBReadText(MBAt(context,622))
    else if key='NUMMESSAGES' then NumToString(MBLong(context,604)^,value)
    else if (key='#') or (key='NUMBER') then NumToString(MBLong(context,0)^,value)
    else if key='SUBJECT' then value:=MBReadText(MBAt(context,8))
    else if key='FROM' then value:=MBReadText(MBAt(context,64))
    else if key='FROMNUM' then NumToString(MBLong(context,60)^,value)
    else if key='TO' then value:=MBReadText(MBAt(context,136))
    else if key='TONUM' then NumToString(MBLong(context,132)^,value)
    else if key='DATE' then MBDateString(MBLong(context,210)^,true,value)
    else begin
        handled:=false;
        if key='MESSAGE' then begin
            HLock(MBHandle(context,294)^);
            MBSubstituteBytes(MBHandle(context,294)^^,
                GetHandleSize(MBHandle(context,294)^),mbHost^.procs);
            HUnlock(MBHandle(context,294)^)
        end else if (Length(key)>3) and (Copy(key,1,3)='IF ') then begin
            MBPushCondition(MBAt(user,2769),1,MBHandle(user,3044)^,mbHost^.procs);
            Delete(key,1,3);
            if (key='THREAD') or (key='THREADING') then begin
                if MBAt(MBHandle(context,4)^^,39)^<>1 then MBAt(user,2769)^:=1
            end else if (key='!THREAD') or (key='!THREADING') or
                        (key='NOT THREAD') or (key='NOT THREADING') then begin
                if MBAt(MBHandle(context,4)^^,39)^<>0 then MBAt(user,2769)^:=1
            end else begin
                if Contains('NUMMESSAGES') then number:=MBLong(context,604)^
                else if Contains('TONUM') then number:=MBLong(context,132)^
                else if Contains('FROMNUM') then number:=MBLong(context,60)^
                else if Contains('NUM') then number:=MBLong(context,0)^
                else if Contains('#') then number:=MBLong(context,0)^
                else begin UnhandledCondition; goto 1 end;
                {The original accepts exactly the Boolean byte 1 here.}
                if Ord(MBNumericCondition(key,number,mbHost^.procs))<>1 then UnhandledCondition
            end
        end else Forward
    end;
    if handled then MBSubstitution(value,mbHost^.procs);
1:  if lockContext then HUnlock(state^.context);
    if lockOuter then HUnlock(Handle(MBStateFor(user,mbModuleID)))
end;

{Original $2224: rebuild the visible-message index after a child edits the
 base. Preserve the selected physical message record number, not its visible position.}
procedure MBRebuild(host:MBHostPtr);
label 1;
var user,context:Ptr;
begin
    user:=MBUser(host,host^.entry); context:=MBHandle(user,3736)^^;
    if MBAt(context,610)^=0 then exit(MBRebuild);
    MBAt(context,610)^:=0;
    if MBHandle(context,592)^<>nil then DisposeHandle(MBHandle(context,592)^);
    MBHandle(context,592)^:=Handle(BuildMsgNumIndex(ConfHand(MBHandle(context,4)^),
        MBWord(context,620)^,MBLong(context,604)^,host^.procs));
    if MBLong(context,600)^>0 then begin
        MBLong(context,596)^:=1;
        while MBLong(context,596)^<=MBLong(context,604)^ do begin
            if MBLong(MBHandle(context,592)^^,(MBLong(context,596)^-1)*4)^=
               MBLong(context,600)^ then goto 1;
            MBLong(context,596)^:=MBLong(context,596)^+1
        end;
1:      if MBLong(context,596)^>MBLong(context,604)^ then begin
            MBLong(context,600)^:=0; MBLong(context,596)^:=0
        end
    end;
    MBLong(context,0)^:=MBLong(context,596)^
end;

procedure MBError(host:MBHostPtr;s:Str255);
begin SendANSIString(Concat(Chr(13),Chr(10),Chr(10),s,Chr(13),Chr(10)),true,host^.procs) end;

{The THINK executable indexes each command field with a signed 16-bit
 displacement. Preserve its wrap at large command counts, including fields
 crossing the boundary within a row; widening this would silently fix a
 legacy addressing defect. Normal release lists contain only 14/15 rows.}
function MBCommandField(index,fieldOffset:Integer):Ptr;
begin MBCommandField:=MBAt(mbPrefs^,Integer(280+LongInt(index-1)*518+fieldOffset)) end;
function MBCommandKeyword(index:Integer):Ptr;
begin MBCommandKeyword:=MBAt(mbPrefs^,20+LongInt(Integer(LongInt(index)*518))) end;

procedure MBActive(host:MBHostPtr);
var user,context,row:Ptr; state:MBStatePtr; folder:FolderInfoHand;
    n,i,selected:Integer; value,keyword:Str255; number:LongInt; dummy:Boolean;
begin
    user:=MBUser(host,host^.entry);
    if MBPrivate(user,host^.moduleID)^=nil then exit(MBActive);
    HLock(MBPrivate(user,host^.moduleID)^);
    state:=MBStateFor(user,host^.moduleID)^;
    HLock(state^.context); context:=state^.context^;
    case state^.stage of
    0: begin
        state^.scanPosition:=0; MBAt(context,610)^:=1;
        LockModule(host^.procs); MBPushUserDirVars(host^.procs);
        MBHandle(user,3736)^:=state^.context;
        state^.previousFilter:=ProcPtr(MBPointer(user,2718)^);
        MBPointer(user,2718)^:=Ptr(state^.textFilter);
        folder:=host^.rootFolder;
        if FindFolderInfo(MBWord(user,3748)^,MBLong(user,3744)^,folder,host^.procs) then begin
            if (MBLong(Ptr(folder^),326)^=$4D455347) or
               (MBLong(Ptr(folder^),326)^=$4D41494C) then begin
                MBHandle(context,4)^:=MBHandle(Ptr(folder^),346)^;
                state^.stage:=2
            end else begin MBError(host,'Invalid folder type.'); state^.stage:=100 end
        end else begin MBError(host,'Invalid folder.'); state^.stage:=100 end
    end;
    2: begin
        state^.previousThread:=0; MBLong(context,618)^:=0;
        if MBAt(MBHandle(context,4)^^,39)^<>0 then begin
            pushModule(host^.procs);
            if LinkByKeyword(MBReadText(mbPrefs^),host^.procs)<>0 then begin
                popModule(host^.procs); MBError(host,'Unable to link to module.'); state^.stage:=100
            end else state^.stage:=3
        end else begin
            MBLong(context,588)^:=LoadMsgQScan(ConfHand(MBHandle(context,4)^),MBLong(user,290)^,0,host^.procs);
            state^.stage:=4; MBLong(context,596)^:=0; MBLong(context,600)^:=0; MBLong(context,0)^:=0
        end
    end;
    3: begin
        if MBLong(context,618)^=0 then state^.stage:=100
        else begin
            state^.previousThread:=MBLong(context,618)^;
            MBLong(context,588)^:=LoadMsgQScan(ConfHand(MBHandle(context,4)^),MBLong(user,290)^,MBWord(context,620)^,host^.procs);
            state^.stage:=4; MBLong(context,596)^:=0; MBLong(context,600)^:=0; MBLong(context,0)^:=0
        end
    end;
    4: begin
        if MBLong(context,618)^=0 then MBLong(context,618)^:=state^.previousThread;
        MBRebuild(host);
        if MBAt(context,609)^<>0 then begin
            MBAt(context,609)^:=0;
            if MBLong(context,600)^>0 then begin
                if MBHandle(context,294)^<>nil then DisposeHandle(MBHandle(context,294)^);
                MBHandle(context,294)^:=Handle(ReadMessageByNum(ConfHand(MBHandle(context,4)^),
                    MBLong(context,600)^,MBLong(context,588)^,MsgHeaderPtr(MBAt(context,8))^,host^.procs))
            end
        end;
        if MBAt(context,608)^<>0 then begin
            MBAt(context,608)^:=0;
            if MBHandle(context,294)^<>nil then begin
                pushModule(host^.procs); keyword:=MBReadText(MBAt(mbPrefs^,12));
                if LinkByKeyword(keyword,host^.procs)<>0 then begin
                    popModule(host^.procs); MBError(host,'Unable to link to module.')
                end
            end
        end;
        state^.stage:=5
    end;
    5: begin
        MBRebuild(host); DoCR(1,host^.procs);
        MBInputNumber(MBReadText(MBAt(mbPrefs^,24)),'',1,MBLong(context,604)^,false,false,host^.procs);
        if mbCommandCount>0 then begin
            MBWord(user,1706)^:=mbCommandCount; n:=mbCommandCount;
            for i:=1 to n do begin
                row:=MBCommandField(i,0);
                if BitAnd(MBAt(MBHandle(context,4)^^,39)^-1,MBCommandField(i,515)^)<>0 then
                    MBHandle(user,1706+LongInt(i)*4)^:=nil
                else begin
                    keyword:=MBReadText(MBCommandKeyword(i));
                    if HasAccess(keyword,host^.procs) then begin
                        value:=Concat(MBReadText(MBAt(user,1166)),Chr(MBCommandField(i,1)^));
                        MBStoreText(MBAt(user,1166),value);
                        MBHandle(user,1706+LongInt(i)*4)^:=NewHandle(514);
                        {The original copies the complete AcceptRec, including
                         unused string tails and its leading alignment byte.}
                        BlockMove(row,MBHandle(user,1706+LongInt(i)*4)^^,514)
                    end else MBHandle(user,1706+LongInt(i)*4)^:=nil
                end
            end
        end;
        state^.stage:=6
    end;
    6: begin
        MBRebuild(host); selected:=MBWord(user,1708)^;
        if selected>0 then begin
            if MBCommandField(selected,514)^<>0 then pushModule(host^.procs);
            keyword:=MBReadText(MBCommandKeyword(MBWord(user,1708)^));
            if LinkByKeyword(keyword,host^.procs)<>0 then begin
                if MBCommandField(MBWord(user,1708)^,514)^<>0 then popModule(host^.procs);
                state^.stage:=4; MBError(host,'Unable to link to module.')
            end else begin
                if MBCommandField(MBWord(user,1708)^,514)^<>0 then begin
                    state^.stage:=4;
                    if MBCommandField(MBWord(user,1708)^,516)^<>0 then begin MBAt(context,610)^:=1; MBAt(context,609)^:=1 end
                end else begin
                    state^.stage:=0;
                    if MBHandle(context,294)^<>nil then begin DisposeHandle(MBHandle(context,294)^); MBHandle(context,294)^:=nil end;
                    dummy:=SaveMsgQScan(ConfHand(MBHandle(context,4)^),MBLong(user,290)^,
                        MBWord(context,620)^,MBLong(context,588)^,host^.procs);
                    MBPointer(user,2718)^:=Ptr(state^.previousFilter);
                    MBPopUserDirVars(host^.procs); UnlockModule(host^.procs)
                end
            end
        end else begin
            state^.stage:=4; value:=MBReadText(MBAt(user,2110)); StringToNum(value,number);
            if (number>0) and (number<=MBLong(context,604)^) then begin
                MBLong(context,596)^:=number; MBLong(context,0)^:=number;
                MBLong(context,600)^:=MBLong(MBHandle(context,592)^^,(number-1)*4)^;
                MBAt(context,608)^:=1; MBAt(context,609)^:=1
            end
        end
    end;
    100: begin
        if MBHandle(context,294)^<>nil then begin DisposeHandle(MBHandle(context,294)^); MBHandle(context,294)^:=nil end;
        MBPointer(user,2718)^:=Ptr(state^.previousFilter);
        MBPopUserDirVars(host^.procs); UnlockModule(host^.procs); state^.stage:=0; popModule(host^.procs)
    end
    end;
    HUnlock(state^.context); HUnlock(MBPrivate(user,host^.moduleID)^)
end;

procedure Main(globals:Ptr);
var host:MBHostPtr;user,context:Ptr;state:MBStateHandle;i:Integer;
begin
    host:=MBHostPtr(globals);
    if host^.signature<>$0100B002 then exit(Main);
    case host^.event of
    XInitialize: MBInitialize(host);
    XShutdown: begin
        if mbPrefs<>nil then ReleaseResource(mbPrefs);
        UnlockModule(host^.procs)
    end;
    XPref: MBOpenPreferences(host);
    XConnect: if mbPrefs<>nil then begin
        user:=MBUser(host,host^.entry);
        MBPrivate(user,host^.moduleID)^:=NewHandleClear(38);
        if MBPrivate(user,host^.moduleID)^<>nil then begin
            MBStateFor(user,host^.moduleID)^^.context:=NewHandleClear(882);
            if MBStateFor(user,host^.moduleID)^^.context=nil then begin
                DisposeHandle(MBPrivate(user,host^.moduleID)^); MBPrivate(user,host^.moduleID)^:=nil
            end else begin
                context:=MBStateFor(user,host^.moduleID)^^.context^;
                MBPointer(context,878)^:=@mbPrefs;
                MBPointer(context,614)^:=@MBRebuild;
                MBStateFor(user,host^.moduleID)^^.moduleNumber:=host^.moduleID;
                MBStateFor(user,host^.moduleID)^^.textFilter:=@MBFilterText
            end
        end
    end;
    XDisconnect: if mbPrefs<>nil then begin
        user:=MBUser(host,host^.entry);
        if MBPrivate(user,host^.moduleID)^<>nil then begin
            context:=MBStateFor(user,host^.moduleID)^^.context^;
            if MBHandle(context,592)^<>nil then DisposeHandle(MBHandle(context,592)^);
            if MBStateFor(user,host^.moduleID)^^.scratch<>nil then DisposeHandle(MBStateFor(user,host^.moduleID)^^.scratch);
            DisposeHandle(MBStateFor(user,host^.moduleID)^^.context);
            DisposeHandle(MBPrivate(user,host^.moduleID)^)
        end
    end;
    XUserActive: if mbPrefs<>nil then MBActive(host);
    XMaint: if mbPrefs<>nil then begin
        for i:=1 to host^.entryCount do begin
            user:=MBUser(host,i);
            if MBPrivate(user,host^.moduleID)^<>nil then
                MBAt(MBStateFor(user,host^.moduleID)^^.context^,610)^:=1
        end
    end
    end
end;
