interface
uses ClassicSDK,BBSHeaders;
{$I ProdDisplayTypes.inc}
procedure Main(host:PDHostPtr);
implementation
{$I ProdDisplayABI.inc}
type SetterName=string[31];SetterNamePtr=^SetterName;
var prefsVisible:Boolean;prefsDialog:DialogPtr;savedHost:PDHostPtr;

{The production callback changed VRefNum to a VAR argument. It resolves an
 absolute path's volume when this value is zero and returns the chosen volume.
 The older SDK's by-value declaration must not be used against Prod.}
function ResolveDirectory(path:Str255;var volume:Integer;parent:LongInt;
                          var directory:LongInt;procs:ProcArray):OSErr;
inline $205F,$2068,$036C,$4E90;
procedure LoadPathPreference(var path:Str255);
var h:Handle;
begin
 h:=GetResource('STR ',0);
 {Copy only the Pascal string. MPW's whole-Str255 assignment would read
  beyond this small resource and turn its unused heap tail into path input.}
 if h=nil then path[0]:=Chr(0)
 else BlockMove(h^,@path,Length(StringHandle(h)^^)+1)
end;
procedure SavePathPreference(path:Str255);
var h:Handle;
begin
 h:=GetResource('STR ',0);
 if h=nil then begin h:=NewHandle(Length(path)+1);AddResource(h,'STR ',0,'') end
 else SetHandleSize(h,Length(path)+1);
 BlockMove(@path,h^,Length(path)+1);
 ChangedResource(h);WriteResource(h);ReleaseResource(h)
end;
function FullPath(path:Str255):Str255;
var root:Str255;
begin
 {This deliberately keeps the original direct first-character test. The
  original tests byte1 even for an empty Pascal string.}
 if path[1]=':' then begin
  PathNameFromDirID(savedHost^.AppDir,savedHost^.AppVRefNum,@root,savedHost^.procs);
  root[0]:=Chr(Length(root)-1);FullPath:=concat(root,path)
 end else FullPath:=path
end;
function RelativePath(path:Str255):Str255;
var root,prefix:Str255;
begin
 PathNameFromDirID(savedHost^.AppDir,savedHost^.AppVRefNum,@root,savedHost^.procs);
 if Length(path)>=Length(root) then begin
  prefix:=path;prefix[0]:=root[0];
  if prefix=root then begin
   {Use the original overlapping byte move, including its malformed result
    when the host returns an empty root after a path lookup failure.}
   path[0]:=Chr((Length(path)-Length(root)+1) mod 256);
   BlockMove(PDAt(@path,Length(root)),@path[1],Length(path))
  end
 end;
 RelativePath:=path
end;
procedure DisposePreferences(dialog:DialogPtr);
begin
 if dialog=prefsDialog then begin
  prefsVisible:=false;UnlockModule(savedHost^.procs)
 end;
 DisposeDialog(dialog)
end;
procedure ClosePreferences(dialog:DialogPtr);
var path:Str255;
begin
 GetEB(prefsDialog,2,@path,savedHost^.procs);
 SavePathPreference(RelativePath(path));BBSRmveDlog(dialog,savedHost^.procs)
end;
procedure PreferenceEvent(item:Integer;event:EventRecord;dialog:DialogPtr);
var path:Str255;volume:Integer;directory:LongInt;location:DirLocInfoRec;
    reposition:Boolean;where:Point;types:SFTypeList;reply:SFReply;
begin
 if item<>3 then exit(PreferenceEvent);
 {$IFC SetAFile}
 SetPt(where,80,55);
 SFGetFile(where,'',nil,-1,@types,nil,reply);
 if reply.good then begin
  PathNameFromDirID(PDLongPtr($398)^,-PDWordPtr($214)^,@path,savedHost^.procs);
  path:=concat(path,reply.fName);
  SetEB(prefsDialog,2,RelativePath(path),savedHost^.procs)
 end
 {$ELSEC}
 GetEB(prefsDialog,2,@path,savedHost^.procs);path:=FullPath(path);
 location.DirID:=0;location.VRefNum:=0;reposition:=false;
 {Like the archived callback, volume is not initialized before resolution.
  This original defect is retained and explicitly covered in the trace.}
 if ResolveDirectory(path,volume,0,directory,savedHost^.procs)=noErr then begin
  reposition:=true;location.DirID:=directory;location.VRefNum:=volume
 end;
 if SelectDirectory('Select Directory',location,reposition,false,false,savedHost^.procs) then begin
  PathNameFromDirID(location.DirID,location.VRefNum,@path,savedHost^.procs);
  SetEB(prefsDialog,2,RelativePath(path),savedHost^.procs)
 end
 {$ENDC}
end;
procedure Main(host:PDHostPtr);
var path:Str255;volume:Integer;directory:LongInt;user:Ptr;
    font:Integer;registered:Boolean;err:OSErr;i:LongInt;name:Str255;
begin
 if host^.CompatRef<>$0100B002 then exit(Main);
 case host^.Message of
  XInitialize:savedHost:=host;
  XPref:if prefsVisible then SelectWindow(prefsDialog) else begin
   prefsVisible:=true;prefsDialog:=GetNewDialog(128,nil,Pointer(-1));
   SetWTitle(prefsDialog,host^.Modules^^[host^.ModuleID]^^.name);
   LockModule(host^.procs);
   registered:=BBSDialog(prefsDialog,@PreferenceEvent,@ClosePreferences,
                         @DisposePreferences,false,host^.procs);
   GetFNum('Geneva',font);SetDlgFont(font,9,host^.procs);
   LoadPathPreference(path);SetEB(prefsDialog,2,path,host^.procs);
   ShowWindow(prefsDialog);DrawDialog(prefsDialog);ValidRect(prefsDialog^.portRect)
  end;
  XUserActive:begin
   {$IFC SetAFile}
   user:=PDUser(host);LoadPathPreference(path);path:=FullPath(path);
   i:=Length(path);SetterNamePtr(PDAt(user,3786))^[0]:=Chr(0);
   {Walk backward to the last colon, prepending with the original Str31
    truncation at each iteration; this keeps the FIRST31 basename bytes.}
   while (path[i]<>':') and (Length(path)>0) do begin
    name:=concat(path[i],SetterNamePtr(PDAt(user,3786))^);
    if Length(name)>31 then name[0]:=Chr(31);
    BlockMove(@name,PDAt(user,3786),Length(name)+1);
    path[0]:=Chr(Length(path)-1);i:=i-1
   end;
   {The original leaves volume uninitialized here. Do not silently replace
    it with the current directory's volume or force zero.}
   {$ELSEC}
   volume:=0;
   {Original Main $7DE checks path before loading STR0. Its uninitialized
    stack read is an original defect, not a reliable relative-path rule.}
   if (Length(path)>0) and (path[1]=':') then volume:=host^.AppVRefNum;
   LoadPathPreference(path);path:=FullPath(path);
   {$ENDC}
   if ResolveDirectory(path,volume,0,directory,savedHost^.procs)=noErr then begin
    {$IFC SetAFile}
    PDLongPtr(PDAt(user,3744))^:=directory;PDWordPtr(PDAt(user,3748))^:=volume;
    err:=GetDrive(StringPtr(PDAt(user,3750)),volume,true,host^.procs)
    {$ELSEC}
    PDLongPtr(PDAt(PDUser(host),3744))^:=directory;
    PDWordPtr(PDAt(PDUser(host),3748))^:=volume;
    err:=GetDrive(StringPtr(PDAt(PDUser(host),3750)),volume,true,host^.procs)
    {$ENDC}
   end;
   PopModule(host^.procs)
  end
 end
end;
end.
