unit PAChatRoomAction;
{PA filename: ChatRoom-Action}
{PA keyword: ACTION}
{PA host: v1.0b4d6}
{PA code name: Action}
interface
uses ClassicSDK, BBSHeaders;
procedure Main(globals: Ptr);
implementation
{$I ChatRoomAPI.inc}

{The main ChatRoom unit includes this same implementation for bare actions.}
{$I ChatRoomActions.inc}

procedure Main(globals: Ptr);
begin
    DispatchRoomCommand(globals,@ActionCommand)
end;
end.
