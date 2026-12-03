unit PAChatRoomPage;
{PA filename: ChatRoom-Page}
{PA keyword: PAGE}
{PA host: v1.0b4d6}
{PA code name: Page}
interface
uses ClassicSDK, BBSHeaders;
procedure Main(globals: Ptr);
implementation
{$I ChatRoomAPI.inc}

{Pages can reach an online user outside ChatRoom. An empty message selects the
 attention-only template; a message uses the separate text template. Resolve
 the recipient before replacing argument, since the filter reads both fields.}
procedure PageCommand(host: RoomHostPtr; user: Ptr; room: RoomHandle);
var target: LongInt; otherUser: Ptr;
    message, resultText, typed: Str255; template: Integer;
begin
    room^^.targetNumber := 0;
    if room^^.argument='' then begin
        Usage(host,user,room,'Page','<userName or userNumber> <message>'); exit(PageCommand)
    end;
    typed := room^^.argument;
    ResolveRecipient(host,room,target,message);
    if target=0 then begin
        SplitFirst(typed,room^^.argument,message);
        MissingUser(host,user,room); exit(PageCommand)
    end;
    if target=host^.entry then begin
        LocalLine(host,user,'Sorry, you can''t page yourself.'); exit(PageCommand)
    end;
    otherUser := OnlineUser(host,target);
    if otherUser=nil then exit(PageCommand);
    if Byte(OffsetPtr(otherUser,2728)^)=6 then begin
        LocalLine(host,user,Expanded(host,room^^.prefs^^.text[8])); exit(PageCommand)
    end;
    if HasForgotten(host,room,target) then begin
        LocalLine(host,user,'Sorry, that user has forgotten you.'); exit(PageCommand)
    end;
    if room^^.options[13]<>0 then LocalLine(host,user,Expanded(host,room^^.prefs^^.text[0]));
    room^^.argument := message;
    if message='' then template := 2 else template := 1;
    resultText := Expanded(host,room^^.prefs^^.text[template]);
    PreserveRecipient(user,room,typed,message);
    SendStringToUser(resultText,target,host^.procs)
end;

procedure Main(globals: Ptr);
begin
    DispatchRoomCommand(globals,@PageCommand)
end;
end.
