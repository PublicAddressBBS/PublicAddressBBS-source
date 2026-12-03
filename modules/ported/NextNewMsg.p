unit PANextNewMsg;
{PA filename: NextNewMsg}
{PA keyword: NEXTNEWMSG}
{PA host: v1.0b4d6}
{PA code name: NextNewMsg}
interface
uses ClassicSDK, BBSHeaders;
procedure Main(globals: Ptr);
implementation
{$I MessageNavigation.inc}

procedure Main(globals: Ptr);
var host: NavHostPtr; user: Ptr; context: NavContextPtr; found: Boolean;
begin
    host := NavHostPtr(globals);
    if host^.signature<>$0100B002 then exit(Main);
    if host^.event<>XUserActive then exit(Main);
    user := NavHandlePtr(NavAt(host^.users^,LongInt(host^.entry-1)*4))^^;
    HLock(NavContextSlot(user)^);
    context := NavContextPtr(NavContextSlot(user)^^);
    NavRebuild(globals,context^.rebuild);
    if context^.selectedIndex<context^.messageCount then begin
        {Host $23FC8 advances the physical ordinal by reference while scanning
         the 26-byte index records. Even an unsuccessful search can change it.
         The scan cursor is a serial threshold, not an ordinal to increment.}
        found := HasNextNewMsg(context^.conference,NavThread(context),
                              context^.physicalNumber,context^.quickScanCursor,
                              host^.procs);
        if found then begin
            {Original $00EA-$012E searches from visible entry one, retaining
             the first match. Missing physical records reset both selections.}
            context^.selectedIndex := 1;
            while context^.selectedIndex<=context^.messageCount do begin
                if context^.physicalNumber=NavPhysicalAt(context,context^.selectedIndex)
                    then leave;
                context^.selectedIndex := context^.selectedIndex+1
            end;
            if context^.selectedIndex>context^.messageCount then begin
                context^.physicalNumber := 0;
                context^.selectedIndex := 0
            end;
            context^.visibleNumber := context^.selectedIndex;
            context^.displayRequested := 1;
            context^.reloadRequested := 1
        end else if context^.scanOwnedReader<>0 then
            NavFinishScan(host,user,context)
        else NavNotice(host,'There are no more new messages.')
    end else if context^.scanOwnedReader<>0 then
        NavFinishScan(host,user,context)
    else if context^.messageCount=0 then
        NavNotice(host,'There are no messages here.')
    else
        {Unlike a failed search, an already-last selection omits "new".}
        NavNotice(host,'There are no more messages.');
    PopModule(host^.procs);
    HUnlock(NavContextSlot(user)^)
end;
end.
