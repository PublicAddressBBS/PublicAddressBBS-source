unit PANextMsg;
{PA filename: NextMsg}
{PA keyword: NEXTMSG}
{PA host: v1.0b4d6}
{PA code name: NextMsg}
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
    {Original $00BC: compare signed visible positions only after rebuilding.}
    if context^.selectedIndex<context^.messageCount then begin
        context^.selectedIndex := context^.selectedIndex+1;
        context^.visibleNumber := context^.selectedIndex;
        context^.physicalNumber := NavPhysicalAt(context,context^.selectedIndex);
        context^.displayRequested := 1;
        context^.reloadRequested := 1
    end else if context^.scanOwnedReader<>0 then
        NavFinishScan(host,user,context)
    else if context^.messageCount=0 then
        NavNotice(host,'There are no messages here.')
    else NavNotice(host,'There are no more messages.');
    PopModule(host^.procs);
    {Original $01BE reloads the shared handle from the saved user after pop.
     Do not cache the handle or resolve a possibly changed current entry.}
    HUnlock(NavContextSlot(user)^)
end;
end.
