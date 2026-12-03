unit PANotices;
{PA host: v1.0b4d6}

{Copyright ©1992-1994, Colen Garoutte-Carson}
{All Rights Reserved.}

{This source code may be modified and distributed freely, but only for use with}
{Public Address BBS Software}

interface
uses
	ClassicSDK, BBSHeaders;

{$I ProdDisplayTypes.inc}

procedure MAIN (AllGlobals: PDHostPtr);

implementation
{$I ProdDisplayABI.inc}

type
	UserVarsHand = ^UserVarsPtr;
	UserVarsPtr = ^UserVars;
	UserVars = record
			stage: integer;
			index: longint;
		end;

procedure MAIN (AllGlobals: PDHostPtr);
var caller:UserInfoPtr;state:UserVarsHand;myStr:Str255;
begin
 with AllGlobals^ do begin
  if CompatRef<>$0100B002 then exit(Main);
  if (Message<>XConnect) and (Message<>XDisconnect) and
     (Message<>XUserActive) then exit(Main);
  caller:=OnlineUsers^^[ActiveEntry]^;
  case Message of
   XConnect: begin
    caller^.ModulePrivates^^[ModuleID]:=NewHandleClear(6);
    if caller^.ModulePrivates^^[ModuleID]=nil then
     LogErrorString('memory allocation failed','Notices',procs)
   end;
   XDisconnect:
    if caller^.ModulePrivates^^[ModuleID]<>nil then
     DisposeHandle(caller^.ModulePrivates^^[ModuleID]);
   XUserActive: begin
    state:=UserVarsHand(caller^.ModulePrivates^^[ModuleID]);
    if state=nil then begin PopModule(procs);exit(Main) end;
    HLock(Handle(state));
    case state^^.stage of
     0: begin DoCR(1,procs);PDStartRepeating(procs);state^^.stage:=1 end;
     1: begin
      if PDAt(Ptr(caller),3680)^<>0 then begin
       state^^.stage:=0;state^^.index:=0;PopModule(procs)
      end else if ReadNextNotice(caller^.theUser.UserNumber,state^^.index,@myStr,procs) then begin
       SendANSIString(concat(myStr,CR,LF),true,procs);
       PDDefaultANSI(PDPointerPtr(PDAt(Ptr(caller),3694))^,procs)
      end else begin
       {Normal exhaustion restores the action suspended by StartRepeating.
        Abort has its own host-managed unwind and does not call PopAction.}
       PopAction(procs);state^^.index:=0;state^^.stage:=0;PopModule(procs)
      end
     end
    end;
    {ModuleID may change across host callbacks; the original re-reads it.}
    HUnlock(caller^.ModulePrivates^^[ModuleID])
   end
  end
 end
end;
end.
