{Shared production layout for the restored thread picker and deletion command.
 These offsets are the v1.0b4d6 ABI, not the older archived UserGlobals record.}
type
 TDLongPtr=^LongInt; TDWordPtr=^Integer; TDHandlePtr=^Handle;
 TDProcPtr=^ProcPtr;
 TDHost=record
  signature:LongInt;
  gap4:packed array[4..29] of Byte;
  users:Handle;
  gap34:packed array[34..151] of Byte;
  event:Integer;
  gap154:packed array[154..165] of Byte;
  moduleID:Integer;
  gap168:packed array[168..171] of Byte;
  entry:Integer;
  gap174:packed array[174..273] of Byte;
  procs:ProcArray;
 end;
 TDHostPtr=^TDHost;
function TDAt(p:Ptr;n:LongInt):Ptr;
begin TDAt:=Ptr(LongInt(p)+n) end;
function TDLong(p:Ptr;n:LongInt):TDLongPtr;
begin TDLong:=TDLongPtr(TDAt(p,n)) end;
function TDWord(p:Ptr;n:LongInt):TDWordPtr;
begin TDWord:=TDWordPtr(TDAt(p,n)) end;
function TDHandle(p:Ptr;n:LongInt):TDHandlePtr;
begin TDHandle:=TDHandlePtr(TDAt(p,n)) end;
function TDSlot(user:Ptr;id:Integer):TDLongPtr;
begin TDSlot:=TDLong(TDHandle(user,856)^^,LongInt(id-1)*4) end;
function TDUser(host:TDHostPtr):Ptr;
begin TDUser:=TDHandle(host^.users^,LongInt(host^.entry-1)*4)^^ end;
function TDText(p:Ptr):Str255;
var s:Str255;n:Integer;
begin n:=p^;if n<0 then n:=n+256;BlockMove(p,@s,n+1);TDText:=s end;
procedure TDStore(p:Ptr;s:Str255);
begin BlockMove(@s,p,Length(s)+1) end;
function TDConference(context:Ptr):ConfHand;
begin TDConference:=ConfHand(TDHandle(context,4)^) end;
function TDModerator(user,context:Ptr):Boolean;
begin TDModerator:=(TDLong(TDHandle(context,4)^^,66)^=TDLong(user,290)^)
                    or (TDAt(user,522)^<>0) end;
{The container installs a Pascal callback taking the host globals. It rebuilds
 stale indexes and refreshes the header before a command uses the selection.}
procedure TDRebuild(globals:Ptr;callback:ProcPtr);inline $205F,$4E90;
procedure TDInputNumber(prompt,allowed:Str255;low,high:LongInt;
 filterIt,CRBefore:Boolean;procs:ProcArray);inline $205F,$2068,$00A4,$4E90;
function TDModeratorBits(user,context:Ptr):Integer;
var b:Integer;
begin
 b:=TDAt(user,522)^;
 if TDLong(TDHandle(context,4)^^,66)^=TDLong(user,290)^ then b:=BitOr(b,1);
 TDModeratorBits:=b
end;
