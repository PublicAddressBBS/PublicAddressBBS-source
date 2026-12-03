{Prod SendMail $0674 and $237E-$2A46. The terminal's private handle points
 back to the initiating caller's mail context. ActiveEntry is a terminal
 index during these callbacks; it must never index callers here.}
function SMTPAt(p:Ptr;offset:LongInt):Ptr;
begin SMTPAt:=Ptr(LongInt(p)+offset) end;
function SMTPTerminal(host:PMHostPtr;index:Integer):Handle;
var item:PMHandlePtr;
begin item:=PMHandlePtr(SMTPAt(host^.Terms^,LongInt(index-1)*4));SMTPTerminal:=item^ end;
function SMTPOpen(address:Str255;port:Integer;telnet,window,onTop,userTerm:Boolean;
                  procs:ProcArray):Boolean;
inline $205F,$2068,$03D0,$4E90;
procedure SMTPHostAddress(var address:Str255;procs:ProcArray);
inline $205F,$2068,$02BC,$4E90;

function ParseSMTPText(source:Handle):Handle;
var result:Handle;size,i,n:LongInt;
begin
 result:=nil;size:=GetHandleSize(source);
 if size>1 then begin
  result:=NewHandle(size*2);
  if result<>nil then begin
   result^^:=source^^;n:=1;
   for i:=1 to size-1 do begin
    {Historical routine duplicates a period BEFORE CR/LF, not the usual
     SMTP dot at the start of a line. Preserve this observed defect.}
    if (SMTPAt(source^,i-1)^=Ord('.')) and
       ((SMTPAt(source^,i)^=10) or (SMTPAt(source^,i)^=13)) then begin
     SMTPAt(result^,n)^:=Ord('.');n:=n+1
    end;
    SMTPAt(result^,n)^:=SMTPAt(source^,i)^;n:=n+1
   end;
   SetHandleSize(result,n);
   if (SMTPAt(result^,n-1)^=10) and (SMTPAt(result^,n-2)^=13) then begin
    {The original writes these three bytes before its final resize.}
    SMTPAt(result^,n)^:=Ord('.');n:=n+1;
    SMTPAt(result^,n)^:=13;n:=n+1;
    SMTPAt(result^,n)^:=10;n:=n+1
   end;
   SetHandleSize(result,n)
  end
 end;
 ParseSMTPText:=result
end;

procedure SMTPTerminalEvent(host:PMHostPtr);
var terminal:Handle;terminalData:Ptr;privatePtr:PMHandlePtr;
 state:UserVarsPtr;cursor,total:PtrToLong;buffer:PMHandlePtr;
 text,address,number:Str255;body:Handle;expected1,expected2:Char;
begin
 terminal:=SMTPTerminal(host,host^.ActiveEntry);terminalData:=terminal^;
 privatePtr:=PMHandlePtr(SMTPAt(terminalData,98));
 if host^.Message=15 then begin
  UserVarsHand(privatePtr^)^^.smtp.active:=Chr(0)
 end else begin
  HLock(privatePtr^);state:=UserVarsPtr(privatePtr^^);
  with state^.smtp do begin
   cursor:=PtrToLong(SMTPAt(terminalData,12));total:=PtrToLong(SMTPAt(terminalData,4));
   buffer:=PMHandlePtr(SMTPAt(terminalData,8));
   if total^>0 then begin
    while (lineReady=Chr(0)) and (Length(response)<254) and (cursor^<total^) do begin
     response[0]:=Chr(Length(response)+1);
     response[Length(response)]:=Chr(SMTPAt(buffer^^,cursor^)^);cursor^:=cursor^+1;
     if response[Length(response)]=LF then lineReady:=Chr(1);
     lastActivity:=TickCount
    end
   end else if lastActivity+7200<TickCount then EndTerminal(TerminalHand(terminal),false,host^.procs);
   case phase of
    0,2,4,6,8,10,12: if lineReady<>Chr(0) then begin
     lineReady:=Chr(0);expected1:='2';expected2:='5';
     if (phase=0) or (phase=12) then expected2:='2';
     if phase=8 then expected1:='3';
     if (Length(response)>=3) and (response[1]=expected1) and (response[2]=expected2) then begin
      if phase=12 then delivered:=Chr(1) else phase:=phase+1;
      response:=''
     end else EndTerminal(TerminalHand(SMTPTerminal(host,host^.ActiveEntry)),false,host^.procs)
    end;
    1: begin
     SMTPHostAddress(address,host^.procs);
     SendString(Concat('HELO ',address,' is me.  I''m a Public Address host.',CR,LF),'TEXT',host^.procs);
     lastActivity:=TickCount;phase:=2
    end;
    3: begin
     SMTPHostAddress(address,host^.procs);
     NumToString(host^.OnlineUsers^^[savedCaller]^^.theUser.UserNumber,number);
     SendString(Concat('MAIL FROM: <',number,'@',address,'>',CR,LF),'TEXT',host^.procs);
     lastActivity:=TickCount;phase:=4
    end;
    5: begin SendString(Concat('RCPT TO: <',state^.MsgHead.toUserName,'>',CR,LF),'TEXT',host^.procs);phase:=6 end;
    7: begin SendString(Concat('DATA',CR,LF),'TEXT',host^.procs);phase:=8 end;
    9: begin
     body:=ParseSMTPText(Handle(host^.OnlineUsers^^[savedCaller]^^.editorText));
     SendDataHandle(body,LoWord(GetHandleSize(body)),'TEXT',host^.procs);
     DisposHandle(body);phase:=10
    end;
    11: begin SendString(Concat('QUIT',CR,LF),'TEXT',host^.procs);phase:=12 end
   end
  end;
  {Resolve the terminal's private handle again: EndTerminal may reenter.}
  HUnlock(PMHandlePtr(SMTPAt(terminalData,98))^)
 end
end;
