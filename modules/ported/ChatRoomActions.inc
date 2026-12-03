{ACTS uses STR# storage: a count followed by length-prefixed strings, without
 fixed-width padding. Validate each span before walking to the next template.}
function ActionText(resource: Handle; index: Integer): Str255;
var offset,limit: LongInt; i,n: Integer; p: Ptr;
begin
    ActionText := ''; limit := GetHandleSize(resource);
    if limit < 2 then exit(ActionText);
    if RoomWord(resource^)^ < index then exit(ActionText);
    offset := 2;
    for i := 1 to index do begin
        if offset >= limit then exit(ActionText);
        p := OffsetPtr(resource^,offset); n := Byte(p^);
        if offset+n >= limit then exit(ActionText);
        if i=index then ActionText := ReadText(p);
        offset := offset+n+1
    end
end;

{Shared by the ACTION companion and bare-action handling in ChatRoom. Keeping
 the same routine in both paths avoids a module-stack change for bare actions.
 Templates 1/2 are sender/target text; 3..7 cover named, bare, all, self and text.}
procedure ActionCommand(host: RoomHostPtr; user: Ptr; room: RoomHandle);
var act,argument,key,echo,direct: Str255; oldFile: Integer; res: Handle;
    target: LongInt; variant: Integer; other: RoomHandle; found,available: Boolean;
begin
    if room^^.argument='' then begin
        Usage(host,user,room,'Action','<Action> <optional; target user or message>'); exit(ActionCommand)
    end;
    SplitFirst(room^^.argument,act,argument);
    oldFile := CurResFile; UseResFile(room^^.resFile);
    res := Get1NamedResource('ACTS',act); UseResFile(oldFile);
    if res=nil then begin LocalLine(host,user,'Invalid Action.'); exit(ActionCommand) end;
    key := RoomUpper(argument); target := 0; variant := 4;
    room^^.targetNumber := 0; room^^.argument := '';
    if argument<>'' then begin
        if (key='EVERYBODY') or (key='EVERYONE') or (key='ALL') then variant := 5
        else begin
            if (key='SELF') or (key='MYSELF') or (key='ME') then target := host^.entry
            else target := 0;
            {A real matching name may override the SELF fallback. On failure,
             LookupUser intentionally leaves the seeded target unchanged.}
            found := FindEntry(argument,target,room^^.lookupProc);
            if target>0 then begin
                room^^.targetNumber := RoomLong(OffsetPtr(OnlineUser(host,target),290))^;
                if target=host^.entry then variant := 6 else variant := 3
            end else begin room^^.argument := argument; variant := 7 end
        end
    end;
    echo := ActionText(res,1);
    if (variant=3) or (variant=6) then begin
        other := ModuleRoom(OnlineUser(host,target),room^^.parentModule);
        available := false;
        if other<>nil then available := other^^.active and (other^^.channel=room^^.channel)
            and (OffsetPtr(OnlineUser(host,target),2727)^<>1);
        if not available then
            LocalLine(host,user,Expanded(host,room^^.prefs^^.text[8]))
        else if HasForgotten(host,room,target) then
            LocalLine(host,user,'Sorry, that user has forgotten you.')
        else begin
            {Targeted actions acknowledge locally and deliver directly even if
             nobody else is listening. The broadcast must not repeat either.}
            LocalLine(host,user,Expanded(host,echo));
            direct := Expanded(host,ActionText(res,2));
            if target=host^.entry then begin
                LocalLine(host,user,direct);
                DeliverRoom(ActionText(res,6),0,'','',room^^.broadcastProc)
            end else begin
                SendStringToUser(direct,target,host^.procs);
                DeliverRoom(ActionText(res,3),target,'','',room^^.broadcastProc)
            end
        end
    end else DeliverRoom(ActionText(res,variant),0,echo,room^^.prefs^^.text[7],room^^.broadcastProc);
    ReleaseResource(res)
end;
