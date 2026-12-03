unit PAChatRoomInvite;
{PA filename: ChatRoom-Invite}
{PA keyword: INVITE}
{PA host: v1.0b4d6}
{PA code name: Invite}
interface
uses ClassicSDK, BBSHeaders;
procedure Main(globals: Ptr);
implementation
{$I ChatRoomAPI.inc}

{Invitations live on the moderator's room record. Revoking one also removes
 callers who joined under that moderator, rather than just blocking re-entry.}
procedure InviteCommand(host: RoomHostPtr; user: Ptr; room: RoomHandle);
var target: LongInt; other: RoomHandle; question: Str255; i: Integer;
    procedure CheckRemoval(pos: LongInt);
    begin
        other := ModuleRoom(OnlineUser(host,pos),room^^.parentModule);
        if other <> nil then
            if other^^.moderatorNumber = room^^.moderatorNumber then
                RemoveRoomUser(pos,room^^.kickProc)
    end;
begin
    if room^^.argument = '' then begin
        Usage(host,user,room,'Invite','<userName or userNumber>'); exit(InviteCommand)
    end;
    if RoomLong(OffsetPtr(user,290))^ <> room^^.moderatorNumber then begin
        LocalLine(host,user,'You are not the moderator of this channel.'); exit(InviteCommand)
    end;
    question := RoomUpper(room^^.argument);
    if (question='ALL') or (question='EVERYBODY') or (question='EVERYONE') then begin
        {This flag supplies the default for future connections. Existing users
         still need individual flags, so a later explicit revoke can take effect.}
        room^^.openChannel := not room^^.openChannel;
        if room^^.openChannel then LocalLine(host,user,'Everyone is invited.')
        else begin
            LocalLine(host,user,'Everyone is uninvited.')
        end;
        for i := 1 to host^.entryCount do if i<>host^.entry then begin
            if i<=GetHandleSize(Handle(room^^.invitations)) then
                room^^.invitations^^[i] := room^^.openChannel;
            if not room^^.openChannel then CheckRemoval(i)
        end
    end else if not FindEntry(room^^.argument,target,room^^.lookupProc) then MissingUser(host,user,room)
    else if target=host^.entry then LocalLine(host,user,'There is no need to invite yourself.')
    else begin
        if target>GetHandleSize(Handle(room^^.invitations)) then exit(InviteCommand);
        room^^.invitations^^[target] := not room^^.invitations^^[target];
        if room^^.invitations^^[target] then begin
            SendStringToUser(concat(chr(7),ReadText(OffsetPtr(user,294)),
                ' has in invited you into the channel : ',room^^.channel),target,host^.procs);
            LocalLine(host,user,'Invited.')
        end else begin
            LocalLine(host,user,'Uninvited.'); CheckRemoval(target)
        end
    end
end;

procedure Main(globals: Ptr);
begin
    DispatchRoomCommand(globals,@InviteCommand)
end;
end.
