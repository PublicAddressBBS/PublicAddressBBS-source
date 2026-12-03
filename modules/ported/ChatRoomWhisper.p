unit PAChatRoomWhisper;
{PA filename: ChatRoom-Whisper}
{PA keyword: WHISPER}
{PA host: v1.0b4d6}
{PA code name: Whisper}
interface
uses ClassicSDK, BBSHeaders;
procedure Main(globals: Ptr);
implementation
{$I ChatRoomAPI.inc}

{Whispers stay inside the current channel. Look up the recipient's parent
 ChatRoom state, not the currently executing WHISPER module's slot. Test nil
 separately: this Pascal compiler does not guarantee short-circuit evaluation.}
procedure WhisperCommand(host: RoomHostPtr; user: Ptr; room: RoomHandle);
var target: LongInt; otherUser: Ptr; other: RoomHandle;
    message, resultText, typed: Str255; template: Integer; available: Boolean;
begin
    room^^.targetNumber := 0;
    if room^^.argument='' then begin
        Usage(host,user,room,'whisper','<userName or userNumber> <message>'); exit(WhisperCommand)
    end;
    typed := room^^.argument;
    ResolveRecipient(host,room,target,message);
    if target=0 then begin
        SplitFirst(typed,room^^.argument,message);
        MissingUser(host,user,room); exit(WhisperCommand)
    end;
    if target=host^.entry then begin
        LocalLine(host,user,'Sorry, you can''t whisper to yourself.'); exit(WhisperCommand)
    end;
    otherUser := OnlineUser(host,target);
    other := ModuleRoom(otherUser,room^^.parentModule);
    available := false;
    if otherUser<>nil then if other<>nil then available :=
        (other^^.channel=room^^.channel) and other^^.active and (OffsetPtr(otherUser,2727)^<>1);
    if not available then begin
        LocalLine(host,user,Expanded(host,room^^.prefs^^.text[8])); exit(WhisperCommand)
    end;
    if HasForgotten(host,room,target) then begin
        LocalLine(host,user,'Sorry, that user has forgotten you.'); exit(WhisperCommand)
    end;
    if room^^.options[11]<>0 then LocalLine(host,user,Expanded(host,room^^.prefs^^.text[3]));
    room^^.argument := message;
    template := 4;
    resultText := Expanded(host,room^^.prefs^^.text[template]);
    PreserveRecipient(user,room,typed,message);
    SendStringToUser(resultText,target,host^.procs)
end;

procedure Main(globals: Ptr);
begin
    DispatchRoomCommand(globals,@WhisperCommand)
end;
end.
