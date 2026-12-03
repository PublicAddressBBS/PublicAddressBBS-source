{Shared v1.0b4d6 ChatRoom interface. Byte offsets are part of the BBS ABI.
 Strings kept in a resource or caller record may be shorter than Str255.}
const
    RoomHostSignature = $0100B002;
type
    RoomHost = record
        signature: LongInt;
        prefix: packed array[4..27] of Byte;
        entryCount: Integer;
        entries: Handle;
        beforeEvent: packed array[34..151] of Byte;
        event: Integer;
        messageData, messageSize: LongInt;
        messageKind: OSType;
        moduleID: Integer;
        beforeEntry: packed array[168..171] of Byte;
        entry: Integer;
        beforeProcs: packed array[174..273] of Byte;
        procs: ProcArray;
    end;
    RoomHostPtr = ^RoomHost;
    RoomRow = packed record
        mode: Integer;
        sensitive, reserved3: Byte;
        trigger: string[80];
        keyword: string[11];
        returns, unavailable: Byte;
    end;
    RoomPrefs = record
        text: array[0..14] of Str255;
        options: packed array[0..7] of Byte;
        rows: array[1..280] of RoomRow;
    end;
    RoomPrefsPtr = ^RoomPrefs;
    RoomPrefsHandle = ^RoomPrefsPtr;
    RoomFlags = packed array[1..32767] of Boolean;
    RoomFlagsPtr = ^RoomFlags;
    RoomFlagsHandle = ^RoomFlagsPtr;
    {This layout is shared with every companion and mirrors the archived room
     record. Entry indices address flags; persistent user numbers identify the
     target and moderator. Those two kinds of identifier are not interchangeable.}
    RoomSession = record
        phase: Integer;
        active, reserved3: Boolean;
        channel: Str255;
        targetNumber: LongInt;
        argument: Str255;
        broadcastProc, lookupProc, interruptProc, kickProc: ProcPtr;
        pending: Handle;
        invitations, ignored: RoomFlagsHandle;
        savedFlags: array[1..3] of RoomFlagsHandle;
        hasDefaults, useDefault: Boolean;
        defaultChannel, joinText, leaveText: Str255;
        options: packed array[0..13] of Byte;
        oldFilter: ProcPtr;
        prefs: RoomPrefsHandle;
        resFile: Integer;
        parentModule: LongInt;
        reserved54E: Integer;
        linkIndex, moderatorNumber: LongInt;
        openChannel, restart, skipPrompt, forcePrompt: Boolean;
    end;
    RoomPtr = ^RoomSession;
    RoomHandle = ^RoomPtr;
    RoomPointer = ^Ptr;
    RoomWord = ^Integer;
    RoomLong = ^LongInt;
    RoomString = ^Str255;

function OffsetPtr(p: Ptr; offset: LongInt): Ptr;
begin
    OffsetPtr := Ptr(Ord4(p) + offset)
end;

function HandleAt(items: Handle; index: LongInt): Handle;
begin
    if (items = nil) or (index < 1) then HandleAt := nil
    else HandleAt := Handle(RoomPointer(OffsetPtr(items^, (index-1)*4))^)
end;

function OnlineUser(host: RoomHostPtr; pos: LongInt): Ptr;
var h: Handle;
begin
    OnlineUser := nil;
    if (pos < 1) or (pos > host^.entryCount) then exit(OnlineUser);
    h := HandleAt(host^.entries, pos);
    if h <> nil then OnlineUser := h^
end;

function ModuleRoom(user: Ptr; moduleID: LongInt): RoomHandle;
begin
    ModuleRoom := nil;
    if user <> nil then ModuleRoom := RoomHandle(HandleAt(
        Handle(RoomPointer(OffsetPtr(user,856))^),moduleID))
end;

{Copy the Pascal string's actual bytes. Assigning a full Str255 through a
 pointer to a shorter host field would read or overwrite adjacent fields.}
function ReadText(p: Ptr): Str255;
var s: Str255;
begin
    s := '';
    if p <> nil then BlockMove(p,@s,1+Byte(p^));
    ReadText := s
end;

procedure StoreText(p: Ptr; s: Str255);
begin
    BlockMove(@s,p,1+length(s))
end;

function RoomUpper(s: Str255): Str255;
var i: Integer;
begin
    for i := 1 to length(s) do
        if s[i] in ['a'..'z'] then s[i] := chr(ord(s[i])-32);
    RoomUpper := s
end;

procedure ExpandRoomText(s: Str255; resultText: StringPtr; procs: ProcArray);
inline $205F,$2068,$045C,$4E90;

function FindEntry(s: Str255; var pos: LongInt; routine: ProcPtr): Boolean;
inline $205F,$4E90;

procedure DeliverRoom(s: Str255; exceptEntry: LongInt; echo, emptyRoom: Str255; routine: ProcPtr);
inline $205F,$4E90;

procedure RemoveRoomUser(pos: LongInt; routine: ProcPtr);
inline $205F,$4E90;

procedure LocalLine(host: RoomHostPtr; user: Ptr; s: Str255);
var previous: Byte;
begin
    {Caller byte3735 is outputWordWrap: host DoFilter selects the ANSI/ASCII
     word-wrapping filters when nonzero. Borrow it for this line and restore
     its exact prior byte, independently of the caller's ANSI preference.
     Host consumers and executable evidence: docs/host-output-word-wrap-trace.md.}
    previous := Byte(OffsetPtr(user,3735)^);
    OffsetPtr(user,3735)^ := 1;
    SendANSIString(concat(s,chr(13),chr(10)),true,host^.procs);
    OffsetPtr(user,3735)^ := previous
end;

function Expanded(host: RoomHostPtr; s: Str255): Str255;
var value: Str255;
begin
    value := '';
    ExpandRoomText(s,@value,host^.procs);
    Expanded := value
end;

procedure Usage(host: RoomHostPtr; user: Ptr; room: RoomHandle; command, arguments: Str255);
var row: RoomRow; example: Str255;
begin
    row := room^^.prefs^^.rows[room^^.linkIndex];
    case row.mode of
        1: example := concat(row.trigger,' ',arguments);
        2: example := concat(row.trigger,arguments);
        3: example := concat(arguments,row.trigger);
        4: example := arguments;
        otherwise example := arguments
    end;
    LocalLine(host,user,concat('Format of ',command,' command:',chr(13),chr(10),example))
end;

procedure MissingUser(host: RoomHostPtr; user: Ptr; room: RoomHandle);
begin
    LocalLine(host,user,Expanded(host,room^^.prefs^^.text[5]))
end;

{Ignore belongs to the recipient: ask whether they have forgotten the sender,
 not whether the sender has forgotten them. A failed connection allocation can
 leave a shorter flag array, so check its real size before indexing it.}
function HasForgotten(host: RoomHostPtr; room: RoomHandle; pos: LongInt): Boolean;
var target: RoomHandle;
begin
    HasForgotten := false;
    target := ModuleRoom(OnlineUser(host,pos),room^^.parentModule);
    if target <> nil then
        if target^^.ignored <> nil then
            if host^.entry<=GetHandleSize(Handle(target^^.ignored)) then HasForgotten := target^^.ignored^^[host^.entry]
end;

procedure SplitFirst(s: Str255; var first,rest: Str255);
var i: Integer; inRest: Boolean;
begin
    first := ''; rest := ''; inRest := false;
    for i := 1 to length(s) do
        if inRest then rest := concat(rest,s[i])
        else if (first<>'') and (s[i]=' ') then inRest := true
        else first := concat(first,s[i])
end;

procedure ResolveRecipient(host: RoomHostPtr; room: RoomHandle; var recipient: LongInt; var msg: Str255);
var candidate, tail: Str255; i: Integer;
begin
    candidate := room^^.argument; msg := ''; recipient := 0;
    {Prefer a whole multiword user name. Then peel words from the right.}
    while candidate <> '' do begin
        if FindEntry(candidate,recipient,room^^.lookupProc) then begin
            room^^.targetNumber := RoomLong(OffsetPtr(OnlineUser(host,recipient),290))^;
            exit(ResolveRecipient)
        end;
        i := length(candidate);
        while (i>0) and (candidate[i]<>' ') do i := i-1;
        if i=0 then begin recipient := 0; exit(ResolveRecipient) end;
        tail := copy(candidate,i+1,length(candidate)-i);
        if msg='' then msg := tail else msg := concat(tail,' ',msg);
        candidate := copy(candidate,1,i-1)
    end
end;

{A companion temporarily occupies the module stack. Discover its parent with
 a balanced pop/push and forward the original message there, while preserving
 the companion as the caller's current module.}
procedure ForwardChatMessage(host: RoomHostPtr);
var user: Ptr; current,parent: Integer;
begin
    if host^.messageKind <> 'HEY!' then exit(ForwardChatMessage);
    user := OnlineUser(host,host^.entry);
    if user=nil then exit(ForwardChatMessage);
    current := RoomWord(OffsetPtr(user,902))^;
    PopModule(host^.procs);
    parent := RoomWord(OffsetPtr(user,902))^;
    PushModule(host^.procs);
    RoomWord(OffsetPtr(user,902))^ := current;
    SendToModuleByID(host^.messageKind,host^.messageData,host^.messageSize,parent,host^.procs)
end;

{The host keeps wrapped input separately. Prefix its continuation with the
 command and recipient so the next submitted line remains a page or whisper.}
procedure PreserveRecipient(user: Ptr; room: RoomHandle; typed,message: Str255);
var saved,name: Str255; row: RoomRow;
begin
    saved := ReadText(OffsetPtr(user,2366));
    if (saved='') or (message='') then exit(PreserveRecipient);
    name := copy(typed,1,length(typed)-length(message)-1);
    row := room^^.prefs^^.rows[room^^.linkIndex];
    if row.mode=2 then StoreText(OffsetPtr(user,2366),concat(row.trigger,name,' ',saved))
    else if row.mode=4 then StoreText(OffsetPtr(user,2366),concat(name,' ',saved))
end;

procedure CallRoomCommand(host: RoomHostPtr; user: Ptr; room: RoomHandle; routine: ProcPtr);
inline $205F,$4E90;

{Helpers borrow the parent's room through the host's saved context pointer.
 They execute one command, then return to the suspended ChatRoom prompt flow.}
procedure DispatchRoomCommand(globals: Ptr; routine: ProcPtr);
var host: RoomHostPtr; user: Ptr; room: RoomHandle;
begin
    host := RoomHostPtr(globals);
    if host^.signature <> RoomHostSignature then exit(DispatchRoomCommand);
    case host^.event of
        XReceive: ForwardChatMessage(host);
        XUserActive: begin
            user := OnlineUser(host,host^.entry);
            if user=nil then exit(DispatchRoomCommand);
            room := RoomHandle(RoomPointer(OffsetPtr(user,3736))^);
            if room=nil then exit(DispatchRoomCommand);
            CallRoomCommand(host,user,room,routine);
            PopModule(host^.procs)
        end;
        otherwise
    end
end;
