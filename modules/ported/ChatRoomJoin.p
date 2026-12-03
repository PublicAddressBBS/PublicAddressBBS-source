unit PAChatRoomJoin;
{PA filename: ChatRoom-Join}
{PA keyword: JOIN}
{PA host: v1.0b4d6}
{PA code name: Join}
interface
uses ClassicSDK, BBSHeaders;
procedure Main(globals: Ptr);
implementation
{$I ChatRoomAPI.inc}

{The default channel has no moderator. For another existing channel, consult
 its moderator's invitation flags; creating a channel makes this caller its
 moderator. Do not confuse owner zero with no matching channel being found.}
procedure JoinCommand(host: RoomHostPtr; user: Ptr; room: RoomHandle);
var desired,key: Str255; i,oldFile: Integer; owner: LongInt;
    other: RoomHandle; channelResource: Handle; allowed,created,found: Boolean;
begin
    if room^^.defaultChannel='' then room^^.defaultChannel := room^^.prefs^^.text[14];
    desired := room^^.argument;
    if desired='' then begin
        if room^^.defaultChannel=room^^.channel then begin
            Usage(host,user,room,'Join','<ChannelName>'); exit(JoinCommand)
        end;
        desired := room^^.defaultChannel
    end;
    key := RoomUpper(desired);
    if key=RoomUpper(room^^.channel) then begin
        LocalLine(host,user,'You''re already in that channel.'); exit(JoinCommand)
    end;
    oldFile := CurResFile; UseResFile(room^^.resFile);
    channelResource := GetNamedResource('CHNL',desired);
    UseResFile(oldFile);
    {The release's IsAllowed stub returns false for named CHNL resources.}
    if channelResource<>nil then begin
        ReleaseResource(channelResource);
        LocalLine(host,user,'Sorry, you''re not invited to that channel.'); exit(JoinCommand)
    end;
    owner := 0; created := false; found := false; allowed := (room^^.prefs^^.options[4]<>0);
    if key=RoomUpper(room^^.prefs^^.text[14]) then allowed := true
    else begin
        for i := 1 to host^.entryCount do begin
            other := ModuleRoom(OnlineUser(host,i),room^^.parentModule);
            if other<>nil then if not found and (RoomUpper(other^^.channel)=key) then begin
                desired := other^^.channel; owner := other^^.moderatorNumber; found := true
            end
        end;
        if found then begin
            allowed := false;
            for i := 1 to host^.entryCount do
                if OnlineUser(host,i)<>nil then if RoomLong(OffsetPtr(OnlineUser(host,i),290))^=owner then begin
                    other := ModuleRoom(OnlineUser(host,i),room^^.parentModule);
                    if other<>nil then if host^.entry<=GetHandleSize(Handle(other^^.invitations)) then
                        allowed := other^^.invitations^^[host^.entry]
                end
        end else begin owner := RoomLong(OffsetPtr(user,290))^; created := true end
    end;
    if not allowed then begin
        LocalLine(host,user,'Sorry, you''re not invited to that channel.'); exit(JoinCommand)
    end;
    if room^^.leaveText='' then key := room^^.prefs^^.text[13] else key := room^^.leaveText;
    DeliverRoom(key,0,'','',room^^.broadcastProc);
    room^^.channel := desired; room^^.moderatorNumber := owner;
    room^^.phase := 1;
    {A new channel starts private. Joining an existing one must not silently
     rewrite this caller's saved invitation flags.}
    if created then begin
        room^^.openChannel := false;
        for i := 1 to GetHandleSize(Handle(room^^.invitations)) do room^^.invitations^^[i] := false
    end;
    if room^^.joinText='' then key := room^^.prefs^^.text[12] else key := room^^.joinText;
    DeliverRoom(key,0,'','',room^^.broadcastProc);
    {When a moderator leaves, their dependent callers return to the default
     channel instead of remaining in a channel with an absent owner.}
    for i := 1 to host^.entryCount do begin
        other := ModuleRoom(OnlineUser(host,i),room^^.parentModule);
        if other<>nil then if (i<>host^.entry) and
            (other^^.moderatorNumber=RoomLong(OffsetPtr(user,290))^) then RemoveRoomUser(i,room^^.kickProc)
    end
end;

procedure Main(globals: Ptr);
begin
    DispatchRoomCommand(globals,@JoinCommand)
end;
end.
