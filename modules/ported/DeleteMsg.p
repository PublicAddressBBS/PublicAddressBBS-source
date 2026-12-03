unit PADeleteMsg;
{PA filename: DeleteMsg}
{PA keyword: DELETEMSG}
{PA host: v1.0b4d6}
{PA code name: DeleteMsg}
interface
uses ClassicSDK,BBSHeaders;
procedure Main(globals:Ptr);
implementation
{$I ThreadDeleteABI.inc}
procedure Main(globals:Ptr);
var host:TDHostPtr;user,context:Ptr;ignored:Boolean;
begin
 host:=TDHostPtr(globals);
 if host^.signature<>$0100B002 then exit(Main);
 if host^.event<>XUserActive then exit(Main);
 user:=TDUser(host);
 {Original $0084 requires a Message Base context. The scalar private slot is
  host-initialized; this command allocates no per-caller handle.}
 HLock(TDHandle(user,3736)^);context:=TDHandle(user,3736)^^;
 case TDSlot(user,host^.moduleID)^ of
  0:begin
   TDRebuild(globals,TDProcPtr(TDAt(context,614))^);
   if TDLong(context,600)^=0 then begin
    SendANSIString(concat(chr(26),'P',chr(13),chr(10),chr(10),
     'Not currently positioned at a message.',chr(13),chr(10)),true,host^.procs);
    PopModule(host^.procs)
   end else if TDModerator(user,context) or
               (TDLong(context,60)^=TDLong(user,290)^) then begin
    DoCR(1,host^.procs);
    YesOrNo(concat(chr(26),'3Are you sure you want to delete this message ',
     chr(26),'P[',chr(26),'3',chr(26),'By',chr(26),'P/',chr(26),'3',
     chr(26),'BN',chr(26),'P]? '),false,host^.procs);
    TDSlot(user,host^.moduleID)^:=1
   end else begin
    SendANSIString(concat(chr(26),'P',chr(13),chr(10),
     'You did not post this mesage.',chr(13),chr(10),chr(10)),true,host^.procs);
    PopModule(host^.procs)
   end
  end;
  1:begin
   {Reentry can follow another caller's deletion. Refresh before checking Y;
    like the original, authorization is checked at the first prompt only.}
   TDRebuild(globals,TDProcPtr(TDAt(context,614))^);
   if (TDLong(context,600)^>0) and (TDWord(user,2110)^=$0159) then begin
    ignored:=ToggleDeleteMsg(TDConference(context),TDLong(context,600)^,host^.procs);
    {The original ignores failure and still reports deletion and backs up one
     visible row. This is retained, rather than silently correcting history.}
    SendANSIString(concat(chr(13),chr(10),chr(10),'Message deleted...',
     chr(13),chr(10)),true,host^.procs);
    TDLong(context,596)^:=TDLong(context,596)^-1;
    TDLong(context,0)^:=TDLong(context,596)^;
    if TDLong(context,596)^=0 then TDLong(context,600)^:=0
    else TDLong(context,600)^:=TDLong(TDHandle(context,592)^^,
      (TDLong(context,596)^-1)*4)^;
    TDAt(context,609)^:=1
   end;
   TDSlot(user,host^.moduleID)^:=0;PopModule(host^.procs)
  end
 end;
 {Resolve the handle after host reentry, exactly as original $0302.}
 HUnlock(TDHandle(user,3736)^)
end;
end.
