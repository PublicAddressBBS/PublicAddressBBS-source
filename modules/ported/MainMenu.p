unit PAMainMenu;
{PA filename: Main Menu}
{PA host: v1.0b4d6}
{Production Main Menu and Prompt share this LNKS/PMPT engine.}
interface
uses ClassicSDK, BBSHeaders;
procedure MAIN(AllGlobals:AllGlobalsPtr);
implementation
{$I ProdDisplayTypes.inc}
type
 MMBytePtr=^MMByte;
 MMByte=packed record value:Byte end;
 MMRulePtr=^MMRule;
 MMRule=packed record
  operation:Integer;matchCase,pad3:Byte;
  comparison:string[81];keyword:string[11];pushCaller,pad99:Byte;
 end;
 MMChoicePtr=^MMChoice;
 MMChoice=record trigger:Integer;displayText,makePrompt:Str255 end;
 MMPromptPtr=^MMPrompt;
 MMPrompt=packed record
  kind:Integer;promptText,allowed,disallowed:Str255;
  promptLength,replaceChar:Integer;numericOnly,pad775:Byte;
  minimum,maximum:LongInt;background,pad785:Byte;
  backgroundColor:Integer;capitalize,smartcaps,filter,pad791:Byte;
  numChoices:Integer;
 end;
 MMPromptHandle=^MMPromptPtr;
var
 savedHost:PDHostPtr;promptHandle:MMPromptHandle;links:Handle;numRules:Integer;
 prefVisible,addingRow,editingRules:Boolean;
 prefDialog,listDialog:DialogPtr;itemList:ListHandle;
 lastClick:LongInt;lastRow,editRow:Integer;
{$I ProdDisplayABI.inc}
function Rule(n:Integer):MMRulePtr;
begin Rule:=MMRulePtr(PDAt(links^,LongInt(n-1)*100)) end;
function Choice(n:Integer):MMChoicePtr;
begin Choice:=MMChoicePtr(PDAt(Ptr(promptHandle^),Integer(n*514+280))) end;
procedure CopyString(source,dest:Ptr);
begin BlockMove(source,dest,LongInt(MMBytePtr(source)^.value)+1) end;
function Number(s:Str255):LongInt;
var n:LongInt;
begin StringToNum(s,n);Number:=n end;
function NumberText(n:LongInt):Str255;
var s:Str255;
begin NumToString(n,s);NumberText:=s end;
procedure UpperASCII(var s:Str255);
var i:Integer;
begin for i:=1 to Length(s) do if (s[i]>='a') and (s[i]<='z') then s[i]:=Chr(Ord(s[i])-32) end;
function Matches(r:MMRulePtr;input:PDStringPtr;host:PDHostPtr):Boolean;
var a,b:Str255;left,right,found:LongInt;ok:Boolean;
begin
 ok:=false;
 case r^.operation of
  1,2,3,4,5,6:begin
   left:=Number(input^);right:=Number(r^.comparison);
   case r^.operation of
    1:ok:=left<right;2:ok:=left<=right;3:ok:=left=right;
    4:ok:=left>=right;5:ok:=left>right;6:ok:=left<>right
   end
  end;
  7,8,11,12:begin
   if (r^.operation<=8) or (Length(input^)>=Length(r^.comparison)) then begin
    CopyString(Ptr(input),@a);CopyString(@r^.comparison,@b);
    if r^.operation=11 then a[0]:=b[0];
    if r^.operation=12 then begin
     {Original $34A0 starts one byte before the conventional suffix and
      copies the entire input length. Preserve that historical comparison.}
     if Length(a)>1 then BlockMove(@a[Length(a)-Length(b)],@a[1],Length(a));
     a[0]:=b[0]
    end;
    if r^.matchCase<>1 then begin UpperASCII(a);UpperASCII(b) end;
    ok:=a=b;if r^.operation=8 then ok:=not ok
   end
  end;
  9,10:begin
   if Length(input^)>=Length(r^.comparison) then begin
    CopyString(Ptr(input),@a);
    ok:=TextSearch(r^.comparison,CharsPtr(@a[1]),Length(input^),found,
                   Boolean(r^.matchCase),host^.procs);
    if r^.operation=10 then ok:=not ok
   end else ok:=r^.operation=10
  end;
  13:ok:=true
 end;
 Matches:=ok
end;
procedure Initialize(host:PDHostPtr);
var s:Str255;
begin
 addingRow:=false;savedHost:=host;
 links:=GetResource('LNKS',0);
 if links=nil then begin
  links:=NewHandleClear(100);
  if links<>nil then begin
   AddResource(links,'LNKS',0,'');Rule(1)^.operation:=7;
   Rule(1)^.comparison:='Q';Rule(1)^.keyword:='QUIT';
   {The archived compiler copied eight literal bytes at $2ABC. These three
    bytes sit beyond the Pascal string length, but are part of the resource.}
   MMBytePtr(PDAt(links^,91))^.value:=8;
   MMBytePtr(PDAt(links^,92))^.value:=0;MMBytePtr(PDAt(links^,93))^.value:=22
  end
 end;
 if links=nil then promptHandle:=nil else begin
  numRules:=GetHandleSize(links) div 100;HNoPurge(links);HLock(links);
  promptHandle:=MMPromptHandle(GetResource('PMPT',0));
  if promptHandle=nil then begin
   promptHandle:=MMPromptHandle(NewHandleClear(1308));
   if promptHandle<>nil then begin
    AddResource(Handle(promptHandle),'PMPT',0,'');promptHandle^^.kind:=1;
    s:=Concat(Chr(26),'P',Chr(26),'B[{module}] : ',Chr(26),'P');
    CopyString(@s,@promptHandle^^.promptText);
    promptHandle^^.promptLength:=1;promptHandle^^.capitalize:=1;
    promptHandle^^.filter:=1;promptHandle^^.numChoices:=1;
    Choice(1)^.trigger:=Ord('Q');Choice(1)^.displayText:='Quit';Choice(1)^.makePrompt:='Q';
    {Likewise the eight-byte Quit literal copy at $2BB6 includes its tail.}
    MMBytePtr(PDAt(Ptr(promptHandle^),801))^.value:=8;
    MMBytePtr(PDAt(Ptr(promptHandle^),802))^.value:=2;
    MMBytePtr(PDAt(Ptr(promptHandle^),803))^.value:=26
   end
  end;
  if promptHandle<>nil then begin HNoPurge(Handle(promptHandle));HLock(Handle(promptHandle)) end
  else begin ReleaseResource(links);links:=nil end
 end
end;
procedure Active(host:PDHostPtr);
var user:Ptr;i:Integer;r:MMRulePtr;found:Boolean;phase:LongInt;
begin
 if promptHandle=nil then begin PopModule(host^.procs);exit(Active) end;
 user:=PDUser(host);phase:=LongInt(UserInfoPtr(user)^.ModulePrivates^^[host^.ModuleID]);
 case phase of
  0:begin
   DoCR(1,host^.procs);ClearPrompt(host^.procs);SetPromptType(promptHandle^^.kind,host^.procs);
   CopyString(@promptHandle^^.promptText,PDAt(user,908));
   PDWordPtr(PDAt(user,1164))^:=promptHandle^^.promptLength;
   CopyString(@promptHandle^^.allowed,PDAt(user,1166));CopyString(@promptHandle^^.disallowed,PDAt(user,1422));
   PDWordPtr(PDAt(user,1696))^:=promptHandle^^.replaceChar;
   MMBytePtr(PDAt(user,1686))^.value:=promptHandle^^.numericOnly;
   PDLongPtr(PDAt(user,1692))^:=promptHandle^^.minimum;PDLongPtr(PDAt(user,1688))^:=promptHandle^^.maximum;
   MMBytePtr(PDAt(user,1701))^.value:=promptHandle^^.background;
   PDWordPtr(PDAt(user,1702))^:=promptHandle^^.backgroundColor;
   MMBytePtr(PDAt(user,1684))^.value:=promptHandle^^.capitalize;MMBytePtr(PDAt(user,1685))^.value:=promptHandle^^.smartcaps;
   MMBytePtr(PDAt(user,1679))^.value:=promptHandle^^.filter;
   PDWordPtr(PDAt(user,1706))^:=promptHandle^^.numChoices;
   {Host DoAutoAccept $31622 interprets these entries as direct pointers,
    rather than handles. ClearPrompt $3049C skips their disposal when locked:
    the choice records belong to our locked PMPT resource, not the caller.}
   MMBytePtr(PDAt(user,2653))^.value:=1;MMBytePtr(PDAt(user,1704))^.value:=1;
   for i:=1 to promptHandle^^.numChoices do PDPointerPtr(PDAt(user,1706+LongInt(i)*4))^:=Ptr(Choice(i));
   PromptUser(host^.procs);
   {Retain this caller, but re-read its private handle and current ModuleID.}
   LongInt(UserInfoPtr(user)^.ModulePrivates^^[host^.ModuleID]):=1
  end;
  1:begin
   LongInt(UserInfoPtr(user)^.ModulePrivates^^[host^.ModuleID]):=0;i:=1;found:=false;
   while (i<=numRules) and not found do begin
    r:=Rule(i);if HasAccess(r^.keyword,host^.procs) then found:=Matches(r,PDStringPtr(PDAt(user,2110)),host);
    i:=i+1
   end;
   if found then begin
    i:=i-1;LongInt(UserInfoPtr(user)^.ModulePrivates^^[host^.ModuleID]):=0;
    if Rule(i)^.pushCaller<>0 then PushModule(host^.procs);
    if LinkByKeyword(Rule(i)^.keyword,host^.procs)<>noErr then begin
     PopModule(host^.procs);
     SendANSIString(Concat(LF,Chr(26),'P',Chr(26),'2',Chr(26),'B',
                     'There was an error linking!',CR,LF,LF),true,host^.procs)
    end
   end
  end
 end
end;
{$I MainMenuPrefs.inc}
procedure MAIN(AllGlobals:AllGlobalsPtr);
var host:PDHostPtr;
begin
 host:=PDHostPtr(AllGlobals);
 if host^.CompatRef=$0100B002 then case host^.Message of
  XInitialize:Initialize(host);
  XShutdown:if promptHandle<>nil then begin ReleaseResource(Handle(promptHandle));ReleaseResource(links) end;
  XPref:OpenPreferences;
  XUserActive:Active(host)
 end
end;
end.
