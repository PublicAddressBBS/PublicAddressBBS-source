unit PAHier;
{PA filename: Hier}
{PA host: v1.0b4d6}
interface
uses ClassicSDK, BBSHeaders;
procedure Main(globals:Ptr);
implementation
{$I ProdDisplayTypes.inc}
type
 HierState=record
  phase:Integer; row,count:LongInt; entries,history:Handle;
  folderName:Str31; oldFilter:Ptr; template:Handle;
 end;
 HierStatePtr=^HierState;
 HierStateHandle=^HierStatePtr;
 HierEntry=packed record
  name:Str31; folder:FolderInfoHand; fileType:OSType; typeName:Str31;
  aliasFlag,pad:Byte;
 end;
 HierEntryPtr=^HierEntry;
 HierHandlePtr=^Handle;
 HierByte=packed record value:Byte end;
 HierBytePtr=^HierByte;
 HierPB=packed array[0..127] of Byte;
{$I HierPrefsTypes.inc}
{$I ProdDisplayABI.inc}

function ByteAt(p:Ptr;o:LongInt):Integer;
begin ByteAt:=HierBytePtr(PDAt(p,o))^.value end;
procedure SetByte(p:Ptr;o:LongInt;n:Integer);
begin HierBytePtr(PDAt(p,o))^.value:=n end;
procedure CopyString(source,dest:Ptr);
begin BlockMove(source,dest,LongInt(ByteAt(source,0))+1) end;
function ReadString(p:Ptr):Str255;
var s:Str255;
begin CopyString(p,@s);ReadString:=s end;
procedure StoreString(p:Ptr;s:Str255);
begin CopyString(@s,p) end;
function NumberText(n:LongInt):Str255;
var s:Str255;
begin NumToString(n,s);NumberText:=s end;
function PrivateSlot(user:Ptr;id:Integer):HierHandlePtr;
begin PrivateSlot:=HierHandlePtr(PDAt(HierHandlePtr(PDAt(user,856))^^,LongInt(id-1)*4)) end;
function StateFor(user:Ptr;id:Integer):HierStateHandle;
begin StateFor:=HierStateHandle(PrivateSlot(user,id)^) end;
function Entry(state:HierStatePtr;n:LongInt):HierEntryPtr;
begin Entry:=HierEntryPtr(PDAt(state^.entries^,(n-1)*74)) end;
procedure HInputNumber(prompt,allowed:Str255;low,high:LongInt;filterIt,CRBefore:Boolean;p:ProcArray);
inline $205F,$2068,$00A4,$4E90;
function HFindModule(kind:OSType;var id:Integer;fileModule:Boolean;p:ProcArray):Boolean;
inline $205F,$2068,$0428,$4E90;
procedure HFileType(name:Str255;vol:Integer;dir:LongInt;var kind,creator:OSType;p:ProcArray);
inline $205F,$2068,$041C,$4E90;
function HOpenFile(name:Str255;vol:Integer;dir:LongInt;var ref:Integer;permission:Integer;p:ProcArray):OSErr;
inline $205F,$2068,$03E8,$4E90;
function HGetDirID(name:Str255;var vol:Integer;dir:LongInt;var found:LongInt;p:ProcArray):OSErr;
inline $205F,$2068,$036C,$4E90;
procedure Substitution(s:Str255;p:ProcArray);inline $205F,$2068,$0448,$4E90;
procedure ForwardFilter(routine:Ptr);inline $205F,$4E90;
procedure PushFilterState(value:Ptr;size:LongInt;stack:Handle;p:ProcArray);inline $205F,$2068,$0450,$4E90;
function PopFilterState(value:Ptr;size:LongInt;stack:Handle;p:ProcArray):Boolean;inline $205F,$2068,$0454,$4E90;
function NumericCondition(s:Str255;value:LongInt;p:ProcArray):Boolean;inline $205F,$2068,$0458,$4E90;
function StringCondition(s,value:Str255;p:ProcArray):Boolean;inline $205F,$2068,$0464,$4E90;
function HResolveAlias(var spec:FSSpec;chains:Boolean;var folder,aliased:Boolean):OSErr;
inline $700C,$A823;

{$I HierPrefs.inc}

{The user's directory is a 38-byte value, saved separately from the host's
 module stack. Returning from a folder-specific module restores this value.}
procedure PushDirectory;
var user:Ptr;
begin user:=PDUser(savedHost);PushFilterState(PDAt(user,3744),38,StateFor(user,savedHost^.ModuleID)^^.history,savedHost^.procs) end;
procedure PopDirectory;
var user:Ptr;ok:Boolean;
begin user:=PDUser(savedHost);ok:=PopFilterState(PDAt(user,3744),38,StateFor(user,savedHost^.ModuleID)^^.history,savedHost^.procs) end;

{Original $1EBA. Output can run under a child module. Always locate the
 parent state using the module number captured at initialization.}
procedure HierVarFilter;
var user:Ptr;h:HierStateHandle;state:HierStatePtr;s,condition,value:Str255;
    i:Integer;found:LongInt;wasLocked,handled,ok:Boolean;
begin
 user:=PDUser(savedHost);
 if ByteAt(user,2769)<>0 then begin
  ForwardFilter(StateFor(PDUser(savedHost),savedModuleID)^^.oldFilter);exit(HierVarFilter)
 end;
 h:=StateFor(user,savedModuleID);if h=nil then exit(HierVarFilter);
 wasLocked:=BitAnd(HGetState(Handle(h)),$80)<>0;HLock(Handle(h));state:=h^;
 s:=ReadString(PDAt(user,2788));
 for i:=Length(s) downto 1 do if s[i] in ['a'..'z'] then s[i]:=Chr(Ord(s[i])-32);
 handled:=true;
 if s='DIRECTORY' then Substitution(state^.folderName,savedHost^.procs)
 else if (s='#') or (s='NUMBER') or (s='NUM') then Substitution(NumberText(state^.row),savedHost^.procs)
 else if s='FILE' then Substitution(Entry(state,state^.row)^.name,savedHost^.procs)
 else if s='TYPE' then Substitution(Entry(state,state^.row)^.typeName,savedHost^.procs)
 else begin
  handled:=false;
  if Length(s)>3 then if Copy(s,1,3)='IF ' then begin
   PushFilterState(PDAt(user,2769),1,HierHandlePtr(PDAt(user,3044))^,savedHost^.procs);
   condition:=Copy(s,4,Length(s)-3);found:=0;
   if TextSearch('DIRECTORY',CharsPtr(@condition[1]),Length(condition),found,false,savedHost^.procs) then
    handled:=Ord(StringCondition(condition,state^.folderName,savedHost^.procs))=1
   else begin
    found:=0;
    if TextSearch('FILE',CharsPtr(@condition[1]),Length(condition),found,false,savedHost^.procs) then
     handled:=Ord(StringCondition(condition,Entry(state,state^.row)^.name,savedHost^.procs))=1
    else begin
     found:=0;
     if TextSearch('TYPE',CharsPtr(@condition[1]),Length(condition),found,false,savedHost^.procs) then
      handled:=Ord(StringCondition(condition,Entry(state,state^.row)^.typeName,savedHost^.procs))=1
     else begin
      found:=0;
      if TextSearch('#',CharsPtr(@condition[1]),Length(condition),found,false,savedHost^.procs) then
       handled:=Ord(NumericCondition(condition,state^.row,savedHost^.procs))=1
      else begin
       found:=0;
       if TextSearch('NUM',CharsPtr(@condition[1]),Length(condition),found,false,savedHost^.procs) then
        handled:=Ord(NumericCondition(condition,state^.row,savedHost^.procs))=1
      end
     end
    end
   end;
   if not handled then ok:=PopFilterState(PDAt(user,2769),1,HierHandlePtr(PDAt(user,3044))^,savedHost^.procs)
  end;
  if not handled then ForwardFilter(StateFor(PDUser(savedHost),savedModuleID)^^.oldFilter)
 end;
 if not wasLocked then HUnlock(Handle(StateFor(user,savedModuleID)))
end;

{The original returns the allocated text handle even when FSRead fails.
 CloseFile runs whenever OpenFile succeeded, including GetEOF/allocation errors.}
function ReadTemplate(name:Str255;vol:Integer;dir:LongInt;host:PDHostPtr):Handle;
var ref:Integer;size:LongInt;status:OSErr;h:Handle;
begin
 h:=nil;status:=HOpenFile(name,vol,dir,ref,1,host^.procs);
 if status=0 then begin
  status:=GetEOF(ref,size);
  if status=0 then begin
   h:=NewHandle(size);
   if h<>nil then begin HLock(h);status:=FSRead(ref,size,h^);HUnlock(h) end
  end;
  CloseFile(ref,host^.procs)
 end;
 ReadTemplate:=h
end;

function FolderAllowed(user:Ptr;folder:FolderInfoHand):Boolean;
var flag,index:Integer;bits:LongInt;
begin
 FolderAllowed:=false;
 if PDWordPtr(PDAt(Ptr(folder^),336))^>PDWordPtr(PDAt(user,510))^ then exit(FolderAllowed);
 flag:=PDWordPtr(PDAt(Ptr(folder^),334))^;
 if flag=0 then FolderAllowed:=true else begin
  bits:=flag-1;if bits<0 then bits:=bits+65536;
  index:=Integer(BitShift(bits,-3));
  FolderAllowed:=BitAnd(ByteAt(user,512+index),BitShift(1,BitAnd(bits,7)))<>0
 end
end;

function FolderTypeName(folder:FolderInfoHand;fallback:Str31;host:PDHostPtr):Str31;
var id:Integer;s:Str255;result:Str31;
begin
 if folder<>nil then begin
  if HFindModule(OSType(PDLongPtr(PDAt(Ptr(folder^),326))^),id,false,host^.procs) then begin
   s:=ReadString(PDAt(Ptr(host^.Modules^^[id]^),4));result:=s
  end else result:=fallback
 end else result:=fallback;
 FolderTypeName:=result
end;

procedure AppendFolder(state:HierStatePtr;name:Str31;folder:FolderInfoHand;labelText:Str31;aliasFlag:Integer);
var item:HierEntryPtr;
begin
 state^.count:=state^.count+1;SetHandleSize(state^.entries,state^.count*74);
 item:=Entry(state,state^.count);CopyString(@name,@item^.name);
 item^.folder:=folder;item^.aliasFlag:=aliasFlag;CopyString(@labelText,@item^.typeName)
end;

{Original $25FE enumerates mounted volumes in File Manager order. Folder
 security belongs to the catalog entry; ordinary unconfigured volumes remain
 visible. Neither this routine nor the original sorts the resulting list.}
procedure BuildVolumes(user:Ptr;state:HierStatePtr;host:PDHostPtr);
var pb:HierPB;name:Str31;labelText:Str31;folder:FolderInfoHand;
    n:Integer;status:OSErr;
begin
 state^.count:=0;SetHandleSize(state^.entries,0);n:=1;
 PDPointerPtr(PDAt(@pb,18))^:=@name;
 repeat
  PDWordPtr(PDAt(@pb,28))^:=n;name:='';
  status:=PBHGetVInfo(HParmBlkPtr(@pb),false);
  if status=0 then begin
   folder:=FolderInfoHand(PDPointerPtr(PDAt(Ptr(host),138))^);
   if FindFolderInfo(PDWordPtr(PDAt(@pb,22))^,2,folder,host^.procs) then begin
    if FolderAllowed(user,folder) then begin
     labelText:=FolderTypeName(folder,'Volume',host);AppendFolder(state,name,folder,labelText,0)
    end
   end else AppendFolder(state,name,nil,'Volume',0)
  end;
  n:=n+1
 until status<>0
end;

{Original $27DE resolves aliases only on System 7. Each enumeration iteration
 resets its alias marker and original volume/directory before the next probe;
 a resolved alias changes only the current item, never subsequent siblings.}
procedure BuildDirectory(user:Ptr;vol:Integer;dir:LongInt;state:HierStatePtr;host:PDHostPtr);
var pb:HierPB;name:Str31;folder:FolderInfoHand;labelText:Str31;
    n,id:Integer;status,ioStatus:OSErr;aliasFlag:Integer;spec:FSSpec;
    targetFolder,aliased:Boolean;creator:OSType;item:HierEntryPtr;isDir,accept:Boolean;
begin
 state^.count:=0;SetHandleSize(state^.entries,0);n:=1;
 PDPointerPtr(PDAt(@pb,18))^:=@name;SetByte(@pb,26,0);
 repeat
  aliasFlag:=0;PDWordPtr(PDAt(@pb,22))^:=vol;
  PDLongPtr(PDAt(@pb,48))^:=dir;PDWordPtr(PDAt(@pb,28))^:=n;name:='';
  ioStatus:=PBGetCatInfo(CInfoPBPtr(@pb),false);
  if (ioStatus=0) and (BitAnd(PDWordPtr(PDAt(@pb,40))^,$4000)=0) then begin
   isDir:=BitAnd(ByteAt(@pb,30),16)<>0;accept:=true;
   if not isDir then begin
    if system7 and (BitAnd(PDWordPtr(PDAt(@pb,40))^,$8000)<>0) then begin
     status:=FSMakeFSSpec(PDWordPtr(PDAt(@pb,22))^,dir,name,spec);
     if status=0 then status:=HResolveAlias(spec,true,targetFolder,aliased);
     if status<>0 then accept:=false
     else begin
      aliasFlag:=1;
      if targetFolder then begin
       status:=HGetDirID(spec.name,spec.vRefNum,spec.parID,PDLongPtr(PDAt(@pb,48))^,host^.procs);
       if status=0 then begin PDWordPtr(PDAt(@pb,22))^:=spec.vRefNum;isDir:=true end
      end else HFileType(spec.name,spec.vRefNum,spec.parID,OSType(PDLongPtr(PDAt(@pb,32))^),creator,host^.procs)
     end
    end
   end;
   if accept then if isDir then begin
    folder:=FolderInfoHand(PDPointerPtr(PDAt(Ptr(host),138))^);
    if FindFolderInfo(PDWordPtr(PDAt(@pb,22))^,PDLongPtr(PDAt(@pb,48))^,folder,host^.procs) then begin
     if not FolderAllowed(user,folder) then accept:=false
    end else folder:=nil;
    if accept then begin
     if PDLongPtr(PDAt(@pb,48))^=2 then labelText:='Volume' else labelText:='Folder';
     labelText:=FolderTypeName(folder,labelText,host);AppendFolder(state,name,folder,labelText,aliasFlag)
    end
   end else if HFindModule(OSType(PDLongPtr(PDAt(@pb,32))^),id,true,host^.procs) then begin
    state^.count:=state^.count+1;SetHandleSize(state^.entries,state^.count*74);
    item:=Entry(state,state^.count);item^.folder:=FolderInfoHand(-1);CopyString(@name,@item^.name);
    item^.fileType:=OSType(PDLongPtr(PDAt(@pb,32))^);item^.aliasFlag:=aliasFlag;
    labelText:=ReadString(PDAt(Ptr(host^.Modules^^[id]^),4));CopyString(@labelText,@item^.typeName)
   end
  end;
  n:=n+1
 until ioStatus<>0
end;

procedure Initialize(host:PDHostPtr);
var env:SysEnvRec;status:OSErr;s:Str255;
begin
 prefVisible:=false;system7:=false;
 status:=SysEnvirons(1,env);if status=0 then system7:=env.systemVersion>=$0700;
 savedHost:=host;savedModuleID:=host^.ModuleID;keys:=Get1Resource('KEYS',0);
 if keys=nil then begin
  keys:=NewHandleClear(1540);
  if keys<>nil then begin
   AddResource(keys,'KEYS',0,'');
   {These fixed literal copies include the original compiler's trailing bytes.
    They are observable in the newly created resource, beyond string lengths.}
   s:=Concat(':Files:HierFooter',Chr(0),Chr(22));BlockMove(@s,PDAt(keys^,512),20);
   s:=Concat(':Files:HierHeader',Chr(17),':');BlockMove(@s,keys^,20);
   s:=':Files:HierTemplate';BlockMove(@s,PDAt(keys^,256),20);
   s:=Concat('[{directory}] : ',Chr(8),Chr(19),':');BlockMove(@s,PDAt(keys^,768),20);
   {Reset the Pascal lengths after copying tails from the literal pool.}
   SetByte(keys^,0,17);SetByte(keys^,512,17);SetByte(keys^,768,16);
   PDWordPtr(PDAt(keys^,1024))^:=Ord('L');
   s:=Concat('List',Chr(8),Chr(16),'[');BlockMove(@s,PDAt(keys^,1026),8);SetByte(keys^,1026,4);
   s:=Concat('QUIT',Chr($98),Chr(4),'L');BlockMove(@s,PDAt(keys^,1282),8);SetByte(keys^,1282,4);
   SetByte(keys^,1538,1)
  end
 end;
 if keys<>nil then begin HNoPurge(keys);HLock(keys);keyCount:=(GetHandleSize(keys)-1024) div 516 end
end;

procedure ErrorText(s:Str255;host:PDHostPtr);
begin SendANSIString(Concat(Chr(13),Chr(10),Chr(10),s,Chr(13),Chr(10)),true,host^.procs) end;

procedure SelectEntry(user:Ptr;state:HierStatePtr;number:LongInt;host:PDHostPtr);
var item:HierEntryPtr;id:Integer;spec:FSSpec;status:OSErr;ok,isFolder,wasAlias:Boolean;found:LongInt;
begin
 item:=Entry(state,number);
 if item^.folder=FolderInfoHand(-1) then begin
  if HFindModule(item^.fileType,id,true,host^.procs) then begin
   CopyString(@item^.name,PDAt(user,3786));state^.phase:=1;
   PushModule(host^.procs);PDWordPtr(PDAt(user,902))^:=id
  end else begin ErrorText('Can''t find right module.',host);state^.phase:=1 end
 end else if item^.folder=nil then begin
  ok:=true;spec.vRefNum:=PDWordPtr(PDAt(user,3748))^;spec.parID:=PDLongPtr(PDAt(user,3744))^;
  CopyString(@item^.name,@spec.name);
  if (item^.aliasFlag<>0) and system7 then begin
   status:=FSMakeFSSpec(PDWordPtr(PDAt(user,3748))^,PDLongPtr(PDAt(user,3744))^,item^.name,spec);
   if status=0 then begin
    status:=HResolveAlias(spec,true,isFolder,wasAlias);
    if (status=0) and not isFolder then begin
     ErrorText('Error resolving alias.',host);state^.phase:=1;ok:=false
    end
   end
  end;
  if ok then begin
   if item^.typeName='Volume' then begin
    PushDirectory;CopyString(@spec.name,PDAt(user,3750));PDLongPtr(PDAt(user,3744))^:=2;
    status:=GetDrive(StringPtr(PDAt(user,3750)),PDWordPtr(PDAt(user,3748))^,false,host^.procs);
    if status<>0 then begin PopDirectory;ErrorText('Unable to enter volume.',host) end
   end else begin
    status:=HGetDirID(spec.name,spec.vRefNum,spec.parID,found,host^.procs);
    if status=0 then begin
     PushDirectory;PDWordPtr(PDAt(user,3748))^:=spec.vRefNum;PDLongPtr(PDAt(user,3744))^:=found;
     status:=GetDrive(StringPtr(PDAt(user,3750)),PDWordPtr(PDAt(user,3748))^,true,host^.procs);
     if status<>0 then begin PopDirectory;ErrorText('Unable to enter directory.',host) end
    end else ErrorText('Can''t find directory.',host)
   end;
   state^.phase:=1
  end
 end else begin
  state^.phase:=1;PushDirectory;
  {FolderInfo's directory value contains its ID, vRef and volume name.}
  BlockMove(PDAt(Ptr(item^.folder^),288),PDAt(user,3744),38);
  if HFindModule(OSType(PDLongPtr(PDAt(Ptr(item^.folder^),326))^),id,false,host^.procs) then begin
   PushModule(host^.procs);PDWordPtr(PDAt(user,902))^:=id;state^.phase:=8
  end
 end
end;

procedure Active(host:PDHostPtr);
var user:Ptr;state:HierStatePtr;h:HierStateHandle;keyData,command:Ptr;
    s:Str255;n:LongInt;i,index:Integer;status:OSErr;ok:Boolean;choice:Handle;
begin
 if keys=nil then exit(Active);
 user:=PDUser(host);h:=StateFor(user,host^.ModuleID);if h=nil then exit(Active);
 HLock(keys);HLock(Handle(h));state:=h^;keyData:=keys^;
 case state^.phase of
  0:begin
   LockModule(host^.procs);state^.oldFilter:=PDPointerPtr(PDAt(user,2718))^;
   PDPointerPtr(PDAt(user,2718))^:=@HierVarFilter;state^.phase:=1
  end;
  1:begin
   if (PDWordPtr(PDAt(user,3748))^=0) and (PDLongPtr(PDAt(user,3744))^=0) then begin
    BuildVolumes(user,state,host);state^.folderName:='Desktop'
   end else begin
    status:=GetFolderName(PDWordPtr(PDAt(user,3748))^,PDLongPtr(PDAt(user,3744))^,@state^.folderName,host^.procs);
    BuildDirectory(user,PDWordPtr(PDAt(user,3748))^,PDLongPtr(PDAt(user,3744))^,state,host)
   end;
   state^.phase:=2
  end;
  2:begin
   ListTextFile(FixPath(ReadString(keyData)),0,0,false,host^.procs);SetByte(user,3610,0);state^.phase:=3
  end;
  3:begin
   if ByteAt(user,2773)<>0 then state^.phase:=6
   else if state^.count>0 then begin
    state^.phase:=4;state^.row:=0;PDStartRepeating(host^.procs);
    SetByte(user,3678,ByteAt(user,2771));
    state^.template:=ReadTemplate(FixPath(ReadString(PDAt(keyData,256))),0,0,host)
   end else begin
    SendANSIString(Concat('<Empty>',Chr(13),Chr(10)),true,host^.procs);state^.phase:=5
   end
  end;
  4:begin
   if ByteAt(user,3680)<>0 then state^.phase:=6
   else if ByteAt(user,2773)<>0 then begin PopAction(host^.procs);state^.phase:=6 end
   else begin
    state^.row:=state^.row+1;
    if state^.row>state^.count then begin PopAction(host^.procs);state^.phase:=5 end
    else begin
     if ByteAt(user,3678)<>0 then SetByte(user,3678,ByteAt(user,2771));
     ListTextHandle(state^.template,false,false,host^.procs);SetByte(user,3610,0);SetByte(user,2771,ByteAt(user,3678))
    end
   end
  end;
  5:begin
   if ByteAt(user,3678)<>0 then SetByte(user,3678,ByteAt(user,2771));
   ListTextFile(FixPath(ReadString(PDAt(keyData,512))),0,0,false,host^.procs);
   SetByte(user,3610,0);SetByte(user,2771,ByteAt(user,3678));state^.phase:=6
  end;
  6:begin
   if state^.template<>nil then begin DisposeHandle(state^.template);state^.template:=nil end;
   DoCR(1,host^.procs);HInputNumber(ReadString(PDAt(keyData,768)),'<-',1,state^.count,true,false,host^.procs);
   if keyCount>0 then begin
    PDWordPtr(PDAt(user,1706))^:=keyCount;
    for i:=1 to keyCount do begin
     command:=PDAt(keyData,Integer(LongInt(i)*516+508));s:=ReadString(PDAt(command,258));
     if HasAccess(s,host^.procs) then begin
      s:=Concat(ReadString(PDAt(user,1166)),Chr(ByteAt(command,1)));StoreString(PDAt(user,1166),s);
      choice:=NewHandle(514);HierHandlePtr(PDAt(user,Integer(i*4+1706)))^:=choice;
      BlockMove(command,choice^,514)
     end else HierHandlePtr(PDAt(user,Integer(i*4+1706)))^:=nil
    end
   end;
   state^.phase:=7
  end;
  7:begin
   index:=PDWordPtr(PDAt(user,1708))^;
   if index>0 then begin
    state^.phase:=1;command:=PDAt(keyData,Integer(LongInt(index)*516+508));
    if ByteAt(command,514)<>0 then PushModule(host^.procs);
    s:=ReadString(PDAt(keyData,Integer(LongInt(PDWordPtr(PDAt(user,1708))^)*516+766)));
    status:=LinkByKeyword(s,host^.procs);
    command:=PDAt(keyData,Integer(LongInt(PDWordPtr(PDAt(user,1708))^)*516+508));
    if status<>0 then begin
     if ByteAt(command,514)<>0 then PopModule(host^.procs);
     ErrorText('Unable to link to module.',host)
    end else if ByteAt(command,514)<>1 then begin
     state^.phase:=0;PDPointerPtr(PDAt(user,2718))^:=state^.oldFilter;UnlockModule(host^.procs)
    end
   end else begin
    s:=ReadString(PDAt(user,2110));
    if (s='-') or (s='<') then begin
     if GetHandleSize(state^.history)=0 then begin ErrorText('Already in the root directory.',host);state^.phase:=6 end
     else begin PopDirectory;state^.phase:=1 end
    end else if s='' then state^.phase:=6
    else begin
     StringToNum(s,n);
     if (n<1) or (n>state^.count) then state^.phase:=1 else SelectEntry(user,state,n,host)
    end
   end
  end;
  8:begin PopDirectory;state^.phase:=1 end
 end;
 HUnlock(keys);HUnlock(PrivateSlot(user,host^.ModuleID)^)
end;

procedure Main(globals:Ptr);
var host:PDHostPtr;user:Ptr;h:HierStateHandle;
begin
 host:=PDHostPtr(globals);
 if host^.CompatRef<>$0100B002 then exit(Main);
 case host^.Message of
  1:Initialize(host);
  2:if keys<>nil then ReleaseResource(keys);
  5:ShowPreferences(host);
  6:Active(host);
  8:if keys<>nil then begin
   user:=PDUser(host);PrivateSlot(user,host^.ModuleID)^:=NewHandleClear(58);
   h:=StateFor(user,host^.ModuleID);
   if h<>nil then begin HNoPurge(Handle(h));h^^.entries:=NewHandle(0);h^^.history:=NewHandle(0) end
  end;
  10:if keys<>nil then begin
   user:=PDUser(host);h:=StateFor(user,host^.ModuleID);
   if h<>nil then begin DisposeHandle(h^^.entries);DisposeHandle(h^^.history);DisposeHandle(Handle(h)) end
  end
 end
end;
end.
