unit PAPrevMsg;
{PA filename: PrevMsg}
{PA keyword: PREVMSG}
{PA host: v1.0b4d6}
{PA code name: PrevMsg}
interface
uses ClassicSDK, BBSHeaders;
procedure Main(globals: Ptr);
implementation
{$I MessageNavigation.inc}

procedure Main(globals: Ptr);
var host: NavHostPtr; user: Ptr; context: NavContextPtr;
begin
    host := NavHostPtr(globals);
    if host^.signature<>$0100B002 then exit(Main);
    if host^.event<>XUserActive then exit(Main);
    user := NavHandlePtr(NavAt(host^.users^,LongInt(host^.entry-1)*4))^^;
    HLock(NavContextSlot(user)^);
    context := NavContextPtr(NavContextSlot(user)^^);
    NavRebuild(globals,context^.rebuild);
    if context^.messageCount=0 then
        NavNotice(host,'There are no messages here.')
    else if context^.selectedIndex=1 then
        NavNotice(host,'There are no previous messages.')
    else begin
        {Original $0142 deliberately has no lower-bound clamp. In particular,
         zero is not treated as one; adding such a guard would change behavior.}
        context^.selectedIndex := context^.selectedIndex-1;
        context^.visibleNumber := context^.selectedIndex;
        context^.physicalNumber := NavPhysicalAt(context,context^.selectedIndex);
        context^.reloadRequested := 1;
        context^.displayRequested := 1
    end;
    PopModule(host^.procs);
    HUnlock(NavContextSlot(user)^)
end;
end.
