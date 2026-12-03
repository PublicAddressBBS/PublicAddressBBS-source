unit PAChatRoomForget;
{PA filename: ChatRoom-Forget}
{PA keyword: FORGET}
{PA host: v1.0b4d6}
{PA code name: Forget}
interface
uses ClassicSDK, BBSHeaders;
procedure Main(globals: Ptr);
implementation
{$I ChatRoomAPI.inc}

{Toggle this caller's incoming-message filter by connection entry. The shared
 delivery routines consult these flags on the recipient's session.}
procedure ForgetCommand(host: RoomHostPtr; user: Ptr; room: RoomHandle);
var target: LongInt;
begin
    if room^^.argument = '' then
        Usage(host,user,room,'Forget','<userName or userNumber>')
    else if not FindEntry(room^^.argument,target,room^^.lookupProc) then
        MissingUser(host,user,room)
    else if target = host^.entry then LocalLine(host,user,'Sorry, you can''t forget yourself.')
    else begin
        if target>GetHandleSize(Handle(room^^.ignored)) then exit(ForgetCommand);
        room^^.ignored^^[target] := not room^^.ignored^^[target];
        if room^^.ignored^^[target] then LocalLine(host,user,'Forgotten.')
        else LocalLine(host,user,'Un-Forgotten.')
    end
end;

procedure Main(globals: Ptr);
begin
    DispatchRoomCommand(globals,@ForgetCommand)
end;
end.
