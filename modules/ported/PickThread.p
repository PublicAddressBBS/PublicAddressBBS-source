unit PAPickThread;
{PA filename: PickThread}
{PA keyword: PICKTHREAD}
{PA host: v1.0b4d6}
{PA code name: PickThread}
interface
uses ClassicSDK,BBSHeaders;
procedure Main(globals:Ptr);
implementation
{$I ThreadDeleteABI.inc}
type
 PickerState=record
  stage:Integer;
  threads:ThreadIndexHand;
  count:Integer;
  deleteID:Integer;
 end;
 PickerPtr=^PickerState;
 PickerHandle=^PickerPtr;
procedure TDStartRepeating(procs:ProcArray);inline $205F,$2068,$0410,$4E90;
function NumberText(n:LongInt):Str255;
var s:Str255;
begin NumToString(n,s);NumberText:=s end;
function SpaceOut(s:Str255;width:Integer):Str255;
var i:Integer;
begin
 {Original $0132 always sets the requested length, truncating long names.}
 for i:=Length(s)+1 to width do s[i]:=' ';
 s[0]:=chr(width);SpaceOut:=s
end;
function CanCreate(user,context:Ptr):Boolean;
var conf:Ptr;flag:Integer;bitSet:Boolean;
begin
 conf:=TDHandle(context,4)^^;flag:=TDWord(conf,82)^;
 {The historical compiler evaluates the flag operand even for flag zero.
  Preserve the unsigned 16-bit index arithmetic (the zero case is then
  overridden by the no-required-flag condition).}
 bitSet:=BitAnd(TDAt(user,512+BitAnd(LongInt(flag-1),65535) div 8)^,
   BitShift(1,BitAnd(flag-1,7)))<>0;
 CanCreate:=(TDWord(conf,80)^<=TDWord(user,510)^) and ((flag=0) or bitSet)
end;
procedure Main(globals:Ptr);
var host:TDHostPtr;user,context:Ptr;state:PickerPtr;stateHandle:PickerHandle;
    contextHandle:Handle;input,prefix,suffix,prompt,allowed,line:Str255;
    n:LongInt;row:Integer;thread:ThreadInfoRec;ignored:Boolean;
begin
 host:=TDHostPtr(globals);
 if host^.signature<>$0100B002 then exit(Main);
 if (host^.event<>XConnect) and (host^.event<>XDisconnect) and
    (host^.event<>XUserActive) then exit(Main);
 user:=TDUser(host);
 case host^.event of
  XConnect:TDSlot(user,host^.moduleID)^:=LongInt(NewHandleClear(10));
  XDisconnect:begin
   stateHandle:=PickerHandle(TDSlot(user,host^.moduleID)^);
   if stateHandle<>nil then begin
    if stateHandle^^.threads<>nil then DisposeHandle(Handle(stateHandle^^.threads));
    DisposeHandle(Handle(stateHandle))
   end
  end;
  XUserActive:begin
   stateHandle:=PickerHandle(TDSlot(user,host^.moduleID)^);
   if stateHandle=nil then exit(Main);
   HLock(Handle(stateHandle));state:=stateHandle^;
   contextHandle:=TDHandle(user,3736)^;
   if contextHandle<>nil then begin
    HLock(contextHandle);context:=contextHandle^;
    case state^.stage of
     0:begin
      if TDAt(context,611)^<>0 then begin
       SendANSIString(concat(chr(13),chr(10),chr(10),
        'Can''t change threads in multi-base new-scan.',chr(13),chr(10)),true,host^.procs);
       PopModule(host^.procs)
      end else begin
       TDAt(context,610)^:=1;
       if state^.threads<>nil then DisposeHandle(Handle(state^.threads));
       state^.threads:=IndexThreadInfo(TDConference(context),state^.count,host^.procs);
       state^.stage:=1
      end
     end;
     1:begin
      DoCR(2,host^.procs);
      if state^.threads=nil then begin
       SendANSIString(concat('No threads available.',chr(13),chr(10)),true,host^.procs);
       if CanCreate(user,context) then begin
        YesOrNo(concat(chr(26),'3Add one now ',chr(26),'P[',chr(26),'3',
         chr(26),'By',chr(26),'P/',chr(26),'3',chr(26),'BN',chr(26),'P]? '),false,host^.procs);
        state^.stage:=5
       end else state^.stage:=6666
      end else begin
       TDLong(context,0)^:=0;TDStartRepeating(host^.procs);state^.stage:=2
      end
     end;
     2:begin
      if TDAt(user,3680)^<>0 then state^.stage:=3
      else begin
       TDLong(context,0)^:=TDLong(context,0)^+1;n:=TDLong(context,0)^;
       line:=concat(chr(13),chr(10),SpaceOut(concat(NumberText(n),'.'),4));
       {Do not copy or lock the thread index across output calls; it belongs
        to this caller and remains allocated until stage 0 or 6666.}
       if BitAnd(TDModeratorBits(user,context),Ord(state^.threads^^[n].noPurge))<>0 then
        line:=concat(line,SpaceOut(state^.threads^^[n].ThreadName,59),' ',
          chr(26),'2nonPurge',chr(26),'P')
       else line:=concat(line,state^.threads^^[n].ThreadName);
       SendANSIString(line,true,host^.procs);
       if state^.count=TDLong(context,0)^ then begin
        PopAction(host^.procs);state^.stage:=3
       end
      end
     end;
     3:begin
      DoCR(2,host^.procs);
      prefix:=concat('Select Message Thread [',chr(26),'3',chr(26),'B');
      suffix:=concat('L',chr(26),'P)',chr(26),'3ist',chr(26),'P/',
       chr(26),'3',chr(26),'BQ',chr(26),'P)',chr(26),'3uit',chr(26),'P]: ');
      if TDModerator(user,context) then begin
       prompt:=concat(prefix,'A',chr(26),'P)',chr(26),'3dd',chr(26),'P/',
        chr(26),'3',chr(26),'BD',chr(26),'P)',chr(26),'3elete',chr(26),'P/',
        chr(26),'3',chr(26),'BN',chr(26),'P)',chr(26),'3onPuragable',
        chr(26),'P/',chr(26),'3',chr(26),'B',suffix);allowed:=' LNQAD '
      end else if CanCreate(user,context) then begin
       prompt:=concat(prefix,'A',chr(26),'P)',chr(26),'3dd',chr(26),'P/',
        chr(26),'3',chr(26),'B',suffix);allowed:='QLA'
      end else begin prompt:=concat(prefix,suffix);allowed:='LQ' end;
      TDInputNumber(prompt,allowed,1,state^.count,false,false,host^.procs);state^.stage:=4
     end;
     4:begin
      input:=TDText(TDAt(user,2110));
      if (input='') or (input='Q') then state^.stage:=6666
      else if input='L' then state^.stage:=1
      else if input='A' then state^.stage:=6
      else if input='D' then state^.stage:=8
      else if input='N' then state^.stage:=11
      else begin
       StringToNum(input,n);row:=LoWord(n);
       TDLong(context,618)^:=state^.threads^^[row].ThreadID;
       TDStore(TDAt(context,622),state^.threads^^[row].ThreadName);state^.stage:=6666
      end
     end;
     5:if TDWord(user,2110)^=$014E then state^.stage:=6666 else state^.stage:=6;
     6:begin
      DoCR(1,host^.procs);
      InputBGColorString(concat('Thread Name: ',chr(26),'B'),'',60,dontWrap,
       false,false,false,false,true,chr(0),5,host^.procs);state^.stage:=7
     end;
     7:begin
      input:=TDText(TDAt(user,2110));
      if input='' then state^.stage:=6666
      else begin
       {The original initializes only name and noPurge. NewThread supplies
        the ID and counters; clearing the whole record would hide that ABI.}
       thread.ThreadName:=input;thread.noPurge:=false;
       if NewThread(TDConference(context),thread,host^.procs)<>true then begin
        SendANSIString(concat(chr(13),chr(10),chr(10),'Unable to add thread.',
         chr(13),chr(10),chr(10)),true,host^.procs);state^.stage:=6666
       end else begin
        TDLong(context,618)^:=thread.ThreadID;
        TDStore(TDAt(context,622),thread.ThreadName);state^.stage:=6666
       end
      end
     end;
     8:begin
      DoCR(2,host^.procs);TDInputNumber('Delete which Thread? ','Q',1,state^.count,
       false,false,host^.procs);state^.stage:=9
     end;
     9:begin
      input:=TDText(TDAt(user,2110));
      if (input='') or (input='Q') then state^.stage:=1
      else begin
       StringToNum(input,n);row:=LoWord(n);state^.deleteID:=state^.threads^^[row].ThreadID;
       YesOrNo(concat(chr(26),'3Are you sure you want to delete Thread #',
        NumberText(n),' and all messages within it ',chr(26),'P[',chr(26),'3',
        chr(26),'By',chr(26),'P/',chr(26),'3',chr(26),'BN',chr(26),'P]? '),false,host^.procs);
       state^.stage:=10
      end
     end;
     10:if TDWord(user,2110)^=$0159 then begin
       DeleteThread(TDConference(context),state^.deleteID,host^.procs);state^.stage:=0
      end else state^.stage:=1;
     11:begin
      DoCR(2,host^.procs);TDInputNumber('Toggle purgability of what thread? ','Q',1,
       state^.count,false,false,host^.procs);state^.stage:=12
     end;
     12:begin
      input:=TDText(TDAt(user,2110));
      if (input='') or (input='Q') then state^.stage:=1
      else begin
       {Unlike selection/deletion, original $0C86 uses the full long index.}
       StringToNum(input,n);ignored:=ToggleNoPurgeThread(TDConference(context),
        state^.threads^^[n].ThreadID,host^.procs);state^.stage:=0
      end
     end;
     6666:begin
      if state^.threads<>nil then begin DisposeHandle(Handle(state^.threads));state^.threads:=nil end;
      PopModule(host^.procs);state^.stage:=0
     end
    end;
    HUnlock(contextHandle)
   end;
   {PopModule may reenter the host. Original $0D46 re-resolves moduleID.}
   HUnlock(Handle(TDSlot(user,host^.moduleID)^))
  end
 end
end;
end.
