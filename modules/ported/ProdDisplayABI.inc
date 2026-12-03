function PDAt(p:Ptr;offset:LongInt):Ptr;
begin PDAt:=Ptr(LongInt(p)+offset) end;
function PDUser(host:PDHostPtr):Ptr;
begin PDUser:=Ptr(host^.OnlineUsers^^[host^.ActiveEntry]^) end;
function PDInput(host:PDHostPtr):PDStringPtr;
begin PDInput:=PDStringPtr(PDAt(PDUser(host),2110)) end;
procedure PDStartRepeating(procs:ProcArray);inline $205F,$2068,$0410,$4E90;
procedure PDDefaultANSI(terminal:Ptr;procs:ProcArray);inline $205F,$2068,$0368,$4E90;
procedure PDExitSysOpChat(procs:ProcArray);inline $205F,$2068,$0408,$4E90;
procedure PDEditTextFile(path:Str255;vol:Integer;dir:LongInt;procs:ProcArray);
inline $205F,$2068,$040C,$4E90;
{HEY! is passed to the module beneath this one, preserving the current stack
 and restoring this module's identity before invoking the destination.}
procedure PDForwardMessage(host:PDHostPtr);
var caller:UserInfoPtr;savedModule,parentModule:Integer;
begin
 if host^.IncomingType<>'HEY!' then exit(PDForwardMessage);
 caller:=host^.OnlineUsers^^[host^.ActiveEntry]^;
 savedModule:=caller^.curModule;
 PopModule(host^.procs);parentModule:=caller^.curModule;
 PushModule(host^.procs);caller^.curModule:=savedModule;
 SendToModuleByID(host^.IncomingType,host^.Incoming,host^.IncomingSize,
                  parentModule,host^.procs)
end;

{Production Age returns a full signed word; v0.9 declared Byte.}
function PDAge(born:LongInt;procs:ProcArray):Integer;inline $205F,$2068,$0270,$4E90;
