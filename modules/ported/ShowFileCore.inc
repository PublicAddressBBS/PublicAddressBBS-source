{Copyright ©1992-1994, Colen Garoutte-Carson}
{All Rights Reserved.}

{This source code may be modified and distributed freely, but only for use with}
{Public Address BBS Software}

interface
uses
	ClassicSDK, BBSHeaders;

{$I ProdDisplayTypes.inc}
var
	visDlg: boolean;
	prefsDialog: dialogPtr;
	tempAllGlobals: PDHostPtr;


procedure MAIN (AllGlobals: PDHostPtr);

implementation
{$I ProdDisplayABI.inc}

{STR resources are owned by Resource Manager. This follows the archived
 production read/write sequence, including its lack of allocation recovery.}
function getStr(theID:Integer):Str255;
var h:Handle;
begin
 h:=GetResource('STR ',theID);
 if h=nil then getStr:='' else getStr:=StringHandle(h)^^
end;
procedure setStr(theID:Integer;s:Str255);
var h:Handle;
begin
 h:=GetResource('STR ',theID);
 if h=nil then begin h:=NewHandle(Length(s)+1);AddResource(h,'STR ',theID,'') end
 else SetHandleSize(h,Length(s)+1);
 BlockMove(@s,h^,Length(s)+1);
 ChangedResource(h);WriteResource(h);ReleaseResource(h)
end;
{Names beginning with colon are rooted at the BBS directory, not Files.
 GetPath includes a trailing colon; removing that one byte avoids doubling it.}
function FullPath(s:Str255):Str255;
var root:Str255;
begin
 if (Length(s)>0) and (s[1]=':') then begin
  PathNameFromDirID(tempAllGlobals^.AppDir,tempAllGlobals^.AppVRefNum,@root,tempAllGlobals^.procs);
  root[0]:=Chr(Length(root)-1);FullPath:=concat(root,s)
 end else FullPath:=s
end;
function RelativePath(s:Str255):Str255;
var root,prefix:Str255;i:Integer;
begin
 PathNameFromDirID(tempAllGlobals^.AppDir,tempAllGlobals^.AppVRefNum,@root,tempAllGlobals^.procs);
 if Length(s)>=Length(root) then begin
  prefix:=s;prefix[0]:=root[0];
  {Original compiler comparator compares raw bytes, without case folding.}
  if prefix=root then Delete(s,1,Length(root)-1)
 end;
 RelativePath:=s
end;
{$IFC RotateWelcomeFiles}
{$I WelcomeRotation.inc}
{$ENDC}
procedure clobber(theDialog:DialogPtr);
begin
 if theDialog=prefsDialog then begin
  visDlg:=false;UnlockModule(tempAllGlobals^.procs)
 end;
 DisposeDialog(theDialog)
end;
procedure close(theDialog:DialogPtr);
var s:Str255;
begin
 GetEB(prefsDialog,2,@s,tempAllGlobals^.procs);setStr(0,RelativePath(s));
 GetEB(prefsDialog,6,@s,tempAllGlobals^.procs);setStr(1,RelativePath(s));
 BBSRmveDlog(theDialog,tempAllGlobals^.procs)
end;
procedure event(item:Integer;theEvent:EventRecord;theDialog:DialogPtr);
var field:Integer;s,path:Str255;err:OSErr;where:Point;
 types:SFTypeList;reply:SFReply;
begin
 if (item<>3) and (item<>4) and (item<>7) and (item<>8) then exit(event);
 if item<5 then field:=2 else field:=6;
 if (item=4) or (item=8) then begin
  GetEB(prefsDialog,field,@s,tempAllGlobals^.procs);
  if s='' then SysBeep(5)
  else begin
   path:=FullPath(s);err:=noErr;
   if Ord(FileExists(path,0,0,tempAllGlobals^.procs))<>1 then
    {HCreate executes create/get-info/set-info. A later metadata error leaves
     the newly created file in place, exactly as the original helper does.}
    err:=HCreate(0,0,path,'PBAD','TEXT');
   if err<>noErr then SysBeep(5)
   else PDEditTextFile(path,0,0,tempAllGlobals^.procs)
  end
 end else begin
  SetPt(where,80,55);types[0]:='TEXT';
  SFGetFile(where,'',nil,1,@types,nil,reply);
  if reply.good then begin
   PathNameFromDirID(PDLongPtr($398)^,-PDWordPtr($214)^,@path,tempAllGlobals^.procs);
   s:=concat(path,reply.fName);
   SetEB(prefsDialog,field,RelativePath(s),tempAllGlobals^.procs)
  end
 end
end;
procedure MAIN(AllGlobals:PDHostPtr);
var x:Integer;dummy:Boolean;s:Str255;
begin
 with AllGlobals^ do if CompatRef=$0100B002 then case Message of
  XInitialize:tempAllGlobals:=AllGlobals;
  XReceive:PDForwardMessage(AllGlobals);
  XPref:
   if visDlg then SelectWindow(prefsDialog)
   else begin
    visDlg:=true;prefsDialog:=GetNewDialog(128,nil,Pointer(-1));
    SetWTitle(prefsDialog,Modules^^[ModuleID]^^.name);
    LockModule(procs);
    dummy:=BBSDialog(prefsDialog,@event,@close,@clobber,false,procs);
    GetFNum('Geneva',x);SetDlgFont(x,9,procs);
    SetEB(prefsDialog,2,GetStr(0),procs);SetEB(prefsDialog,6,GetStr(1),procs);
    ShowWindow(prefsDialog);DrawDialog(prefsDialog);
    ValidRect(prefsDialog^.portRect)
   end;
  XUserActive:begin
   if OnlineUsers^^[ActiveEntry]^^.theUser.useANSI then begin
    s:=GetStr(1);if s='' then s:=GetStr(0)
   end else s:=GetStr(0);
   if s<>'' then
{$IFC RotateWelcomeFiles}
    ListWelcomeFile(FullPath(s),OnlineUsers^^[ActiveEntry],procs);
{$ELSEC}
    ListTextFile(FullPath(s),0,0,false,procs);
{$ENDC}
   {Prod lists and pops in one invocation; no extra CR or private phase.}
   PopModule(procs)
  end
 end
end;
end.
