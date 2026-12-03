type PNWordPtr=^Integer; PNBytePtr=Ptr; PNHandlePtr=^Handle;
function PNPortPrefs(user:PNUserPtr):Ptr;
var h:Handle;
begin
  h:=PNHandlePtr(Ptr(LongInt(user)+3818))^;
  if h=nil then PNPortPrefs:=nil
  else PNPortPrefs:=PNHandlePtr(Ptr(LongInt(h^)+6))^^;
end;
function PNLoginAllowsNew(user:PNUserPtr):Boolean;
var prefs:Ptr;
begin
  prefs:=PNPortPrefs(user);
  if prefs=nil then PNLoginAllowsNew:=true
  else PNLoginAllowsNew:=PNBytePtr(Ptr(LongInt(prefs)+268))^=1;
end;
function PNLoginAdmits(user:PNUserPtr):Boolean;
var prefs:Ptr; flag,index:Integer; bits:LongInt; allowed:Boolean;
begin
  allowed:=true; prefs:=PNPortPrefs(user);
  if prefs<>nil then begin
    flag:=PNWordPtr(Ptr(LongInt(prefs)+266))^;
    if flag<>0 then begin
      {68K subtracts as a word then logically shifts, including malformed values.}
      index:=flag-1; bits:=BitAnd(LongInt(index),65535);
      if BitAnd(LongInt(PNBytePtr(Ptr(LongInt(user)+512+BitShift(bits,-3)))^),
      BitShift(1,BitAnd(bits,7)))=0 then allowed:=false;
    end;
    if user^.theUser.secLev<PNWordPtr(Ptr(LongInt(prefs)+264))^ then allowed:=false;
  end;
  PNLoginAdmits:=allowed;
end;
procedure PNLoginDenied(text:Str255;procs:ProcArray);
begin
  SendANSIString(concat(CR,LF,LF,ANSIToken,'P',ANSIToken,'2',ANSIToken,'B',text,ANSIToken,'P'),true,procs);
end;
procedure PNLoginReset(var user:UserRec;ansi:Boolean);
type Bytes=packed array[0..553] of Byte; BytesPtr=^Bytes;
var i:Integer; data:BytesPtr;
begin
  data:=@user;
  for i:=0 to 553 do data^[i]:=0;
  user.useANSI:=ansi; user.pauseScreens:=true;
  user.scrnHeight:=24; user.scrnWidth:=80;
  user.handle:='<UNKNOWN>';
  {Original copies three longs from its literal pool, including the following
  string's length and initial I beyond this Pascal string's logical end.}
  user.name:=user.handle;
  data^[14]:=$26; data^[15]:=$49;
end;
