unit PAChatRoom;
{PA filename: ChatRoom}
{PA keyword: CHATROOM}
{PA host: v1.0b4d6}
{PA code name: ChatRoom}
interface
uses ClassicSDK, BBSHeaders;
procedure Main(globals: Ptr);
implementation
{$I ChatRoomAPI.inc}
var
    host: RoomHostPtr;
    prefs: RoomPrefsHandle;
    numberOfLinks: Integer;
    chatModuleID: Integer;
    callbackOwners: LongInt;

{Both callers and preference windows keep pointers into this code. Keep one
 host lock until the last owner leaves; closing a window must not unload code
 still used by an active caller.}
procedure RetainCallbacks;
begin
    if callbackOwners=0 then LockModule(host^.procs);
    callbackOwners := callbackOwners+1
end;

procedure ReleaseCallbacks;
begin
    if callbackOwners>0 then begin
        callbackOwners := callbackOwners-1;
        if callbackOwners=0 then UnlockModule(host^.procs)
    end
end;

procedure StartFilter(p: ProcArray); inline $205F,$2068,$043C,$4E90;
procedure EndFilter(p: ProcArray); inline $205F,$2068,$0440,$4E90;
procedure Substitution(s: Str255; p: ProcArray); inline $205F,$2068,$0448,$4E90;
procedure ForwardFilter(routine: ProcPtr); inline $205F,$4E90;
procedure HandledMessage(p: ProcArray); inline $205F,$2068,$0460,$4E90;
procedure ReadUserDefaults(number,size: LongInt; dest: Ptr; p: ProcArray);
inline $205F,$2068,$0400,$4E90;
procedure PushFilterState(value: Ptr; size: LongInt; stack: Handle; p: ProcArray);
inline $205F,$2068,$0450,$4E90;
function PopFilterState(value: Ptr; size: LongInt; stack: Handle; p: ProcArray): Boolean;
inline $205F,$2068,$0454,$4E90;
function NumericCondition(s: Str255; value: LongInt; p: ProcArray): Boolean;
inline $205F,$2068,$0458,$4E90;
function ReadTargetUser(number: LongInt; dest: Ptr; p: ProcArray): Boolean;
inline $205F,$2068,$01FC,$4E90;

{A helper can be the host's current module while it calls back into ChatRoom.
 The saved parent ID is the only reliable index into the caller's room slots.}
function EntryRoom(entry: Integer): RoomHandle;
begin EntryRoom := ModuleRoom(OnlineUser(host,entry),chatModuleID) end;

function InChannel(entry: Integer; room: RoomHandle): Boolean;
var u: Ptr; other: RoomHandle;
begin
    InChannel := false; u := OnlineUser(host,entry);
    if u=nil then exit(InChannel);
    other := ModuleRoom(u,chatModuleID);
    if other<>nil then InChannel := other^^.active and
        (other^^.channel=room^^.channel) and (OffsetPtr(u,2727)^<>1)
end;

{Resolve numbers before names, then prefer exact names over prefixes. Leave
 entry untouched on failure: actions seed it with the caller for SELF aliases.}
function LookupUser(query: Str255; var entry: LongInt): Boolean;
var i,pass: Integer; name: Str255; u: Ptr; matched,numeric: Boolean; number: LongInt;
begin
    LookupUser := false; query := RoomUpper(query);
    if query='' then exit(LookupUser);
    numeric := true;
    for i := 1 to length(query) do if not (query[i] in ['0'..'9']) then numeric := false;
    number := 0; if numeric then StringToNum(query,number);
    for pass := 0 to 2 do for i := 1 to host^.entryCount do begin
        u := OnlineUser(host,i);
        if u<>nil then begin
            matched := false;
            name := RoomUpper(ReadText(OffsetPtr(u,294)));
            if pass=0 then matched := numeric and (RoomLong(OffsetPtr(u,290))^=number)
            else if pass=1 then matched := name=query
            else if (length(query)<length(name)) and
                (copy(name,1,length(query))=query) then matched := true;
            if matched then begin entry := i; LookupUser := true; exit(LookupUser) end
        end
    end
end;

procedure FilterText;
var room: RoomHandle; user: Ptr; key,value: Str255; number: LongInt;
    stack: Handle; ignored,notEqual,sexCondition: Boolean; sex: Byte;
    target: packed array[0..1099] of Byte;
    function Contains(s: Str255): Boolean;
    var offset: LongInt;
    begin
        offset := 0;
        Contains := TextSearch(s,charsPtr(OffsetPtr(@key,1)),length(key),offset,false,host^.procs)
    end;
    procedure Forward;
    begin if room^^.oldFilter<>nil then ForwardFilter(room^^.oldFilter) end;
    {Only retain our pushed condition when we actually recognize it. Otherwise
     the previous filter must see the same nesting state it would have seen alone.}
    procedure UnrecognizedCondition;
    begin
        ignored := PopFilterState(OffsetPtr(user,2769),1,stack,host^.procs);
        Forward
    end;
begin
    user := OnlineUser(host,host^.entry); room := EntryRoom(host^.entry);
    if room=nil then exit(FilterText);
    { $0DCE: an outer false conditional belongs to the previous filter. }
    if OffsetPtr(user,2769)^<>0 then begin Forward; exit(FilterText) end;
    key := RoomUpper(ReadText(OffsetPtr(user,2788)));
    if key='MESSAGE' then value := room^^.argument
    else if key='I' then value := ReadText(OffsetPtr(user,294))
    else if key='CHANNEL' then value := room^^.channel
    else if (key='YOU') or (key='TARGET') or (key='MODERATOR') then begin
        number := room^^.targetNumber; value := 'everyone';
        if key='MODERATOR' then number := room^^.moderatorNumber;
        { $0F22/$0F8C: names are from the 104-byte user index, including offline users. }
        if (number>0) and (number<=RoomLong(OffsetPtr(Ptr(host),20))^) then
            value := ReadText(OffsetPtr(Handle(RoomPointer(OffsetPtr(Ptr(host),24))^)^,
                (number-1)*104+4))
        else if key='MODERATOR' then
            value := ReadText(OffsetPtr(Handle(RoomPointer(OffsetPtr(Ptr(host),24))^)^,4))
    end else if (length(key)>3) and (copy(key,1,3)='IF ') then begin
        stack := Handle(RoomPointer(OffsetPtr(user,3044))^);
        PushFilterState(OffsetPtr(user,2769),1,stack,host^.procs);
        delete(key,1,3);
        sexCondition := Contains('TARGETSEX');
        if not sexCondition then sexCondition := Contains('TARGETGENDER');
        if sexCondition then begin
            notEqual := Contains('!='); if not notEqual then notEqual := Contains('<>');
            if not notEqual then if not Contains('=') then begin
                UnrecognizedCondition; exit(FilterText)
            end;
            if Contains('MALE') then sex := 0
            else if Contains('FEMALE') then sex := 1
            else begin UnrecognizedCondition; exit(FilterText) end;
            if not ReadTargetUser(room^^.targetNumber,@target,host^.procs) then begin
                UnrecognizedCondition; exit(FilterText)
            end;
            if notEqual then OffsetPtr(user,2769)^ := ord(target[218]=sex)
            else OffsetPtr(user,2769)^ := ord(target[218]<>sex)
        end else if Contains('TARGETNUM') then begin
            if not NumericCondition(key,room^^.targetNumber,host^.procs) then UnrecognizedCondition
        end else if Contains('#') then begin
            if not NumericCondition(key,RoomLong(OffsetPtr(user,290))^,host^.procs) then UnrecognizedCondition
        end else if Contains('MODERATOR') then begin
            if not NumericCondition(key,room^^.moderatorNumber,host^.procs) then
                OffsetPtr(user,2769)^ := ord(room^^.moderatorNumber<>RoomLong(OffsetPtr(user,290))^)
        end else UnrecognizedCondition;
        exit(FilterText)
    end else begin
        Forward;
        exit(FilterText)
    end;
    Substitution(value,host^.procs)
end;

{Expand templates in the sender's context, before synchronous delivery switches
 to another caller. Presence and delivery are deliberately separate: a caller
 who ignores us still counts as someone in the room, as in the original.}
procedure Broadcast(s: Str255; exceptEntry: LongInt; echo,alone: Str255);
var i: Integer; sent: Boolean; room,other: RoomHandle; user: Ptr; outText: Str255;
begin
    sent := false; room := EntryRoom(host^.entry); user := OnlineUser(host,host^.entry);
    for i := 1 to host^.entryCount do if (i<>host^.entry) and (i<>exceptEntry) then
        if InChannel(i,room) then begin
            if not sent then begin
                if echo<>'' then LocalLine(host,user,Expanded(host,echo));
                outText := Expanded(host,s);
                while (length(outText)>0) and (outText[length(outText)]=' ') do
                    delete(outText,length(outText),1);
                sent := true
            end;
            other := EntryRoom(i);
            if host^.entry<=GetHandleSize(Handle(other^^.ignored)) then
                if not other^^.ignored^^[host^.entry] then SendStringToUser(outText,i,host^.procs)
        end;
    if not sent and (alone<>'') then LocalLine(host,user,Expanded(host,alone))
end;

function Announcement(room: RoomHandle; entering: Boolean): Str255;
var s: Str255;
begin
    if entering then begin s := room^^.joinText; if s='' then s := prefs^^.text[12] end
    else begin s := room^^.leaveText; if s='' then s := prefs^^.text[13] end;
    Announcement := s
end;

{A true result means incoming text may interrupt the current input line. The
 caller remains responsible for printing that text and restoring the prompt.
 Allowing interruption and erasing the old prompt are separate preferences.}
function InterruptPrompt: Boolean;
var user: Ptr; room: RoomHandle; count,width,i: Integer; line,spaces: Str255;
    hasNewline: Boolean;
begin
    user := OnlineUser(host,host^.entry); room := EntryRoom(host^.entry);
    InterruptPrompt := false;
    if (room=nil) or (user=nil) then exit(InterruptPrompt);
    if OffsetPtr(user,2726)^=0 then exit(InterruptPrompt);
    count := CountChars(OffsetPtr(user,2111),0,Byte(OffsetPtr(user,2110)^),hasNewline,host^.procs);
    if (RoomWord(OffsetPtr(user,1682))^=3) or
        ((count<>0) and (room^^.options[3]=0)) then exit(InterruptPrompt);
    { $4D52: erase the prompt only when the caller selected that option. }
    if room^^.options[5]=0 then DoCR(1,host^.procs)
    else begin
        line := Expanded(host,prefs^^.text[10]); count := count+length(line);
        width := RoomWord(OffsetPtr(user,524))^;
        if OffsetPtr(user,523)^<>0 then begin
            SendANSIString(concat(chr(13),chr(27),'[K'),true,host^.procs);
            if (width>0) and (count>width) then for i := 1 to count div width do
                SendANSIString(concat(chr(27),'A',chr(27),'[K'),true,host^.procs)
        end else if count>width then BackSpace(count,host^.procs)
        else begin
            spaces := ''; for i := 1 to count do spaces := concat(spaces,' ');
            SendANSIString(concat(chr(13),spaces,chr(13)),true,host^.procs)
        end
    end;
    InterruptPrompt := true
end;

procedure Kick(entry: LongInt);
var previous: Integer; room: RoomHandle; user: Ptr; interrupted: Boolean;
begin
    room := EntryRoom(entry); if room=nil then exit(Kick);
    user := OnlineUser(host,entry);
    if not room^^.active or (OffsetPtr(user,2727)^=1) then begin
        room^^.channel := prefs^^.text[14]; room^^.moderatorNumber := 0; exit(Kick)
    end;
    previous := host^.entry; SwitchToEntry(entry,host^.procs);
    SendStringToUser('You have been kicked out of the channel!',entry,host^.procs);
    interrupted := InterruptPrompt;
    if interrupted then begin
        room^^.forcePrompt := true; OffsetPtr(user,2726)^ := 0; popAction(host^.procs);
        StoreText(OffsetPtr(user,2366),ReadText(OffsetPtr(user,2110))); OffsetPtr(user,2110)^ := 0
    end;
    Broadcast(Announcement(room,false),0,'','');
    room^^.channel := prefs^^.text[14]; room^^.moderatorNumber := 0;
    room^^.restart := true;
    Broadcast(Announcement(room,true),0,'',''); SwitchToEntry(previous,host^.procs)
end;

procedure WhosHere(room: RoomHandle);
var i,count: Integer; names,name,last: Str255;
    function Colored(s: Str255): Str255;
    begin Colored := concat(chr(26),'7',chr(26),'B',s,chr(26),'P') end;
begin
    names := ''; last := ''; count := 0;
    for i := 1 to host^.entryCount do if (i<>host^.entry) and InChannel(i,room) then begin
        name := ReadText(OffsetPtr(OnlineUser(host,i),294));
        if count>0 then begin
            if count>1 then names := concat(names,', ');
            names := concat(names,Colored(last))
        end;
        last := name;
        count := count+1
    end;
    if count=0 then names := prefs^^.text[7]
    else if count=1 then names := concat(Colored(last),' is here with you.')
    else names := concat(names,' and ',Colored(last),' are here with you.');
    LocalLine(host,OnlineUser(host,host^.entry),names)
end;

procedure FlushPending(room: RoomHandle; user: Ptr);
var n: LongInt; previous: Byte;
begin
    n := GetHandleSize(room^^.pending);
    if n<=0 then exit(FlushPending);
    {Temporarily enable the host's outputWordWrap byte for buffered room text;
     restore the caller's previous setting after the output filter consumes it.
     See docs/host-output-word-wrap-trace.md for the original host consumers.}
    previous := Byte(OffsetPtr(user,3735)^); OffsetPtr(user,3735)^ := 1;
    SendANSIPtr(charsPtr(room^^.pending^),0,n,true,host^.procs);
    OffsetPtr(user,3735)^ := previous; SetHandleSize(room^^.pending,0)
end;

{HEY! may arrive while input cannot safely be disturbed. Queue complete lines
 in that case, but acknowledge now so the host does not route the message again.}
procedure Receive(room: RoomHandle; user: Ptr);
var e: OSErr; newline: packed array[1..2] of char; prev: Byte;
begin
    if host^.messageKind<>'HEY!' then exit(Receive);
    if InterruptPrompt then begin
        {Immediate room messages use the same scoped outputWordWrap setting as
         queued messages. Restore it before redrawing the input prompt.}
        prev := Byte(OffsetPtr(user,3735)^); OffsetPtr(user,3735)^ := 1;
        SendANSIPtr(charsPtr(host^.messageData),0,host^.messageSize,true,host^.procs);
        OffsetPtr(user,3735)^ := prev; DoCR(1,host^.procs); ReprintPrompt(host^.procs)
    end else begin
        e := PtrAndHand(Ptr(host^.messageData),room^^.pending,host^.messageSize);
        newline[1] := chr(13); newline[2] := chr(10);
        if e=noErr then e := PtrAndHand(@newline,room^^.pending,2)
    end;
    HandledMessage(host^.procs)
end;

procedure ReleaseSession(room: RoomHandle);
var i: Integer;
begin
    if room^^.pending<>nil then DisposeHandle(room^^.pending);
    if room^^.ignored<>nil then DisposeHandle(Handle(room^^.ignored));
    if room^^.invitations<>nil then DisposeHandle(Handle(room^^.invitations));
    for i := 1 to 3 do if room^^.savedFlags[i]<>nil then DisposeHandle(Handle(room^^.savedFlags[i]));
    DisposeHandle(Handle(room))
end;

function SessionSlot(user: Ptr): RoomPointer;
var slots: Handle;
begin
    slots := Handle(RoomPointer(OffsetPtr(user,856))^);
    SessionSlot := RoomPointer(OffsetPtr(slots^,(host^.moduleID-1)*4))
end;

{Publish a session only after its own storage and every existing caller's flag
 arrays can address the new entry. A failed resize must never expose a caller
 whose entry would index beyond someone else's invitation or ignore array.}
procedure Connect(user: Ptr);
var i,j: Integer; room,other: RoomHandle; ok: Boolean; h: Handle;
    procedure ResizeFlags(flags: RoomFlagsHandle; defaultValue: Boolean);
    begin
        h := Handle(flags); SetHandleSize(h,host^.entryCount);
        if MemError=noErr then flags^^[host^.entry] := defaultValue else ok := false
    end;
begin
    if SessionSlot(user)^<>nil then exit(Connect);
    room := RoomHandle(NewHandleClear(SizeOf(RoomSession))); if room=nil then exit(Connect);
    HLock(Handle(room));
    room^^.pending := NewHandleClear(0);
    room^^.ignored := RoomFlagsHandle(NewHandleClear(host^.entryCount));
    room^^.invitations := RoomFlagsHandle(NewHandleClear(host^.entryCount));
    ok := (room^^.pending<>nil) and (room^^.ignored<>nil) and (room^^.invitations<>nil);
    for i := 1 to 3 do begin
        room^^.savedFlags[i] := RoomFlagsHandle(NewHandleClear(host^.entryCount));
        ok := ok and (room^^.savedFlags[i]<>nil)
    end;
    if not ok then begin ReleaseSession(room); exit(Connect) end;
    room^^.prefs := prefs; room^^.resFile := HomeResFile(Handle(prefs));
    room^^.parentModule := host^.moduleID; room^^.channel := prefs^^.text[14];
    for i := 1 to host^.entryCount do if i<>host^.entry then begin
        other := EntryRoom(i);
        if other<>nil then begin
            ResizeFlags(other^^.ignored,false); ResizeFlags(other^^.invitations,other^^.openChannel);
            for j := 1 to 3 do ResizeFlags(other^^.savedFlags[j],j>1);
            room^^.savedFlags[2]^^[i] := true; room^^.savedFlags[3]^^[i] := true
        end
    end;
    if ok then SessionSlot(user)^ := Ptr(room) else ReleaseSession(room)
end;

procedure Logon(room: RoomHandle; user: Ptr);
begin
    ReadUserDefaults(RoomLong(OffsetPtr(user,290))^,784,@room^^.hasDefaults,host^.procs);
    if not room^^.hasDefaults then begin
        room^^.hasDefaults := true; room^^.useDefault := true; room^^.defaultChannel := '';
        room^^.joinText := ''; room^^.leaveText := '';
        room^^.options[1] := prefs^^.options[0]; room^^.options[3] := prefs^^.options[1];
        room^^.options[7] := prefs^^.options[2]; room^^.options[5] := prefs^^.options[3];
        room^^.options[9] := prefs^^.options[5]; room^^.options[11] := prefs^^.options[6]
    end;
    if room^^.useDefault or (room^^.defaultChannel='') then room^^.channel := prefs^^.text[14]
    else room^^.channel := room^^.defaultChannel
end;

procedure LeaveRoom(room: RoomHandle; user: Ptr);
begin
    Broadcast(Announcement(room,false),0,'','');
    EndFilter(host^.procs);
    RoomPointer(OffsetPtr(user,2718))^ := Ptr(room^^.oldFilter);
    room^^.phase := 0; room^^.active := false; ReleaseCallbacks
end;

procedure ShowHelp;
    procedure Line(s: Str255);
    begin SendANSIString(concat(s,chr(13),chr(10)),false,host^.procs) end;
begin
    Line('ChatRoom commands (standard bindings)');
    Line('/help                     Show these commands.');
    Line('@action [user or text]    Perform GRIN, KICK, LAUGH, or SCREAM.');
    Line('                          Try @grin, @laugh self, or @scream all.');
    Line('/forget user              Toggle ignoring a user. Also /f or /ignore.');
    Line('/invite user              Toggle an invitation (moderator only).');
    Line('                          Also /i or /uninvite. Use ALL for everyone.');
    Line('/join channel             Enter a channel. Also /j.');
    Line('/page user [message]      Page an online user. Also /p.');
    Line('!user [message]           Page shortcut. Try !Alex or !Alex Hi.');
    Line('/whisper user message     Speak privately in the channel. Also /w.');
    Line('/user message             Whisper shortcut. Try /Alex Hi.');
    Line('Use a user name or number. Type ordinary text to speak to the channel.');
    Line('/quit or /exit            Leave chat. Also q, x, /q, or /x.')
end;

{$I ChatRoomActions.inc}

{Command rows are ordered: the first accessible match wins. Keep /help local
 and exact so it cannot swallow a longer command or become a public message.}
procedure ProcessLine(room: RoomHandle; user: Ptr);
var line,key,trigger,arg,word,rest,echo: Str255; i,n: Integer; row: RoomRow;
    match: Boolean; err: OSErr; action: Handle;
begin
    if room^^.restart then begin
        room^^.phase := 1; room^^.skipPrompt := true; room^^.restart := false
    end;
    line := ReadText(OffsetPtr(user,2110)); n := length(line);
    while (n>0) and (line[n]=' ') do n := n-1;
    line[0] := chr(n); StoreText(OffsetPtr(user,2110),line);
    if n=0 then begin room^^.phase := 1; exit(ProcessLine) end;
    room^^.phase := 3;
    if RoomUpper(line)='/HELP' then begin ShowHelp; exit(ProcessLine) end;
    for i := 1 to numberOfLinks do begin
        row := prefs^^.rows[i]; match := false; arg := '';
        if HasAccess(row.keyword,host^.procs) then begin
            key := line; trigger := row.trigger;
            if row.sensitive=0 then begin key := RoomUpper(key); trigger := RoomUpper(trigger) end;
            case row.mode of
                1: match := key=trigger;
                2: begin match := copy(key,1,length(trigger))=trigger;
                    if match then arg := copy(line,length(trigger)+1,n-length(trigger)) end;
                3: if n>=length(trigger) then begin
                    match := copy(key,n-length(trigger)+1,length(trigger))=trigger;
                    if match then arg := copy(line,1,n-length(trigger)) end;
                4: begin match := true; arg := line end;
                otherwise
            end
        end;
        if match then begin
            room^^.linkIndex := i; room^^.argument := arg;
            if row.returns<>0 then PushModule(host^.procs) else LeaveRoom(room,user);
            err := LinkByKeyword(row.keyword,host^.procs);
            if err<>noErr then begin
                if row.returns<>0 then PopModule(host^.procs);
                LocalLine(host,user,'There was an error linking!')
            end;
            exit(ProcessLine)
        end
    end;
    if room^^.options[1]<>0 then begin
        SplitFirst(line,word,rest); action := Get1NamedResource('ACTS',word);
        if action<>nil then begin
            ReleaseResource(action); room^^.argument := line;
            { $73D0 onward performs actions inline, without a module-stack change. }
            ActionCommand(host,user,room); exit(ProcessLine)
        end
    end;
    room^^.argument := line; room^^.targetNumber := 0;
    echo := ''; if room^^.options[9]<>0 then echo := prefs^^.text[6];
    Broadcast(prefs^^.text[9],0,echo,prefs^^.text[7])
end;

procedure Idle(room: RoomHandle; user: Ptr);
begin
    { $559A-$5854: suspend membership during sysop chat, preserving typed input. }
    if room^^.active then begin
        if OffsetPtr(@room^^.reserved54E,0)^=0 then begin
            if OffsetPtr(user,2727)^<>0 then begin
                OffsetPtr(@room^^.reserved54E,0)^ := 1;
                Broadcast(Announcement(room,false),0,'','')
            end
        end else if OffsetPtr(user,2727)^<>1 then begin
            if InterruptPrompt then begin
                room^^.forcePrompt := true; OffsetPtr(user,2726)^ := 0; popAction(host^.procs);
                StoreText(OffsetPtr(user,2366),ReadText(OffsetPtr(user,2110))); OffsetPtr(user,2110)^ := 0
            end;
            room^^.restart := true; OffsetPtr(@room^^.reserved54E,0)^ := 0;
            Broadcast(Announcement(room,true),0,'','')
        end
    end;
    if GetHandleSize(room^^.pending)>0 then
        if InterruptPrompt then begin FlushPending(room,user); ReprintPrompt(host^.procs) end
end;

{The host returns here between asynchronous actions. Separate entry, file
 listing, roster, prompt and completed input; a single call must not run the
 entire conversation or print a second prompt while input is still pending.}
procedure Active(room: RoomHandle; user: Ptr);
var prompt,path,base,saved: Str255; width: Integer; wrap: WrapType;
begin
    case room^^.phase of
        0: begin
            DoCR(2,host^.procs); RetainCallbacks;
            room^^.broadcastProc := @Broadcast; room^^.lookupProc := @LookupUser;
            room^^.interruptProc := @InterruptPrompt; room^^.kickProc := @Kick;
            StartFilter(host^.procs); RoomPointer(OffsetPtr(user,3736))^ := Ptr(room);
            room^^.oldFilter := ProcPtr(RoomPointer(OffsetPtr(user,2718))^);
            RoomPointer(OffsetPtr(user,2718))^ := @FilterText;
            room^^.active := true; room^^.phase := 1;
            Broadcast(Announcement(room,true),0,'','')
        end;
        1: begin
            path := prefs^^.text[11];
            if (length(path)>0) and (path[1]=':') then begin
                PathNameFromDirID(RoomLong(OffsetPtr(Ptr(host),100))^,
                    RoomWord(OffsetPtr(Ptr(host),76))^,@base,host^.procs);
                if (length(base)>0) and (base[length(base)]=':') then delete(base,length(base),1);
                path := concat(base,path)
            end;
            if FileExists(path,0,0,host^.procs) then begin
                ListTextFile(path,0,0,false,host^.procs); OffsetPtr(user,2772)^ := 0
            end;
            room^^.phase := 2
        end;
        2: begin WhosHere(room); room^^.phase := 3 end;
        3: begin
            FlushPending(room,user);
            if room^^.forcePrompt or not room^^.skipPrompt then begin
                saved := ReadText(OffsetPtr(user,2366)); prompt := Expanded(host,prefs^^.text[10]);
                width := RoomWord(OffsetPtr(user,524))^-length(prompt)-1; wrap := AtWord;
                if room^^.options[7]=0 then begin
                    width := width+RoomWord(OffsetPtr(user,524))^; wrap := DontWrap
                end;
                if width<1 then width := 1;
                InputString(prompt,'',width,wrap,false,false,false,true,false,chr(0),host^.procs);
                RoomWord(OffsetPtr(user,1422))^ := 268;
                SendANSIString(saved,true,host^.procs); StoreText(OffsetPtr(user,2110),saved);
                OffsetPtr(user,2654)^ := 1
            end;
            room^^.skipPrompt := false; room^^.forcePrompt := false; room^^.phase := 4
        end;
        4: ProcessLine(room,user);
        otherwise room^^.phase := 0
    end
end;

{$I ChatRoomPrefs.inc}

procedure Main(globals: Ptr);
var user: Ptr; room,other: RoomHandle; i: Integer;
begin
    host := RoomHostPtr(globals);
    if host^.signature<>RoomHostSignature then exit(Main);
    case host^.event of
        XInitialize: begin
            { $538A: callbacks retain this ID while a companion is current. }
            chatModuleID := host^.moduleID;
            prefs := RoomPrefsHandle(Get1Resource('PRFS',0));
            if prefs<>nil then begin
                HLock(Handle(prefs)); numberOfLinks := (GetHandleSize(Handle(prefs))-3848) div 100
            end
        end;
        XShutdown: if prefs<>nil then begin HUnlock(Handle(prefs)); ReleaseResource(Handle(prefs)); prefs := nil end;
        XPref: if prefs<>nil then ShowPreferences;
        otherwise if prefs<>nil then begin
            user := OnlineUser(host,host^.entry); if user=nil then exit(Main);
            room := EntryRoom(host^.entry);
            if host^.event=XConnect then Connect(user)
            else if room<>nil then case host^.event of
                XLogon: Logon(room,user);
                XUserActive: Active(room,user);
                XReceive: Receive(room,user);
                XUserIdle: Idle(room,user);
                XDisconnect: begin
                    if room^^.active then LeaveRoom(room,user);
                    for i := 1 to host^.entryCount do if i<>host^.entry then begin
                        other := EntryRoom(i);
                        if other<>nil then if other^^.moderatorNumber=RoomLong(OffsetPtr(user,290))^ then Kick(i)
                    end;
                    SessionSlot(user)^ := nil; RoomPointer(OffsetPtr(user,3736))^ := nil; ReleaseSession(room)
                end;
                otherwise
            end
        end
    end
end;
end.
