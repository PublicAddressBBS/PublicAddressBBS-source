{Native hierarchy preferences, recovered from XTRN $0866-$1E8A.
 Edits in the command list remain tentative until its OK button writes KEYS.}
function Command(n:Integer):HierCommandPtr;
begin Command:=HierCommandPtr(PDAt(keys^,Integer(n*516+508))) end;
procedure SetItemProc(d:DialogPtr;n:Integer;p:Ptr);
var kind:Integer;h:Handle;r:Rect;
begin GetDItem(d,n,kind,h,r);SetDItem(d,n,kind,Handle(p),r) end;
procedure FinishDrawing(d:DialogPtr);
begin ShowWindow(d);DrawDialog(d);ValidRect(d^.portRect) end;
procedure UpdateList(d:DialogPtr;n:Integer);
var kind:Integer;h:Handle;r:Rect;
begin
 GetDItem(d,n,kind,h,r);LUpdate(d^.visRgn,itemList);
 r.top:=r.top-1;r.bottom:=r.bottom+1;r.left:=r.left-1;FrameRect(r)
end;
function CommandText(n:Integer):Str255;
var s:Str255;
begin
 s:=Concat('When "',Chr(Command(n)^.trigger),'" is pressed, display "',
           Command(n)^.displayText,'" and link to "',Command(n)^.keyword,'"');
 if Command(n)^.pushCaller<>0 then s:=Concat(s,', and return when done');
 CommandText:=s
end;
procedure RefreshRow(n:Integer);
var s:Str255;c:Point;
begin s:=CommandText(n);SetPt(c,0,n-1);LSetCell(@s[1],Length(s),c,itemList) end;
procedure MoveAfter(source,after:Integer);
var held:HierCommand;i:Integer;
begin
 held:=Command(source)^;
 if source<after then begin
  for i:=source to after-1 do begin Command(i)^:=Command(i+1)^;RefreshRow(i) end;
  Command(after)^:=held;RefreshRow(after)
 end else begin
  for i:=source downto after+2 do begin Command(i)^:=Command(i-1)^;RefreshRow(i) end;
  Command(after+1)^:=held;RefreshRow(after+1)
 end
end;
{$I HierDrag.inc}
procedure DisposePreferences(d:DialogPtr);
begin
 if d=prefDialog then begin prefVisible:=false;UnlockModule(savedHost^.procs) end;
 DisposeDialog(d)
end;
procedure ClosePreferences(d:DialogPtr);
var s:Str255;
begin
 if d=prefDialog then with savedHost^ do begin
  GetEB(prefDialog,2,@s,procs);CopyString(@s,keys^);
  GetEB(prefDialog,6,@s,procs);CopyString(@s,PDAt(keys^,256));
  GetEB(prefDialog,10,@s,procs);CopyString(@s,PDAt(keys^,512));
  GetEB(prefDialog,15,@s,procs);CopyString(@s,PDAt(keys^,768));
  ChangedResource(keys);WriteResource(keys)
 end;
 BBSRmveDlog(d,savedHost^.procs)
end;
procedure ToggleControl(d:DialogPtr;n:Integer);
var kind:Integer;h:Handle;r:Rect;
begin GetDItem(d,n,kind,h,r);SetCtlValue(ControlHandle(h),Abs(GetCtlValue(ControlHandle(h))-1)) end;
procedure EditCommandEvent(item:Integer;event:EventRecord;d:DialogPtr);
var s:Str255;c:Point;commandPtr:HierCommandPtr;
begin
 case item of
  10:ToggleControl(d,item);
  1:begin
   GetEB(d,5,@s,savedHost^.procs);if s='' then s:=Chr(13);
   Command(editRow)^.trigger:=Ord(s[1]);
   commandPtr:=Command(editRow);
   GetEB(d,7,@s,savedHost^.procs);CopyString(@s,@commandPtr^.displayText);
   GetEB(d,9,@s,savedHost^.procs);CopyString(@s,@commandPtr^.keyword);
   Command(editRow)^.pushCaller:=Ord(GetCtl(d,10,savedHost^.procs));
   RefreshRow(editRow);SetPt(c,0,editRow-1);LDraw(c,itemList);
   addingRow:=false;BBSRmveDlog(d,savedHost^.procs)
  end;
  2:begin
   if addingRow then begin
    addingRow:=false;keyCount:=keyCount-1;
    SetHandleSize(keys,Integer(keyCount*516+1024));LDelRow(1,editRow-1,itemList)
   end;
   BBSRmveDlog(d,savedHost^.procs)
  end
 end
end;
procedure OpenCommand(n:Integer);
var d:DialogPtr;dummy:Boolean;font:Integer;
begin
 editRow:=n;d:=GetNewDialog(132,nil,Pointer(-1));
 dummy:=BBSDialog(d,@EditCommandEvent,@ClosePreferences,@DisposePreferences,false,savedHost^.procs);
 QuasiModal(d,true,savedHost^.procs);GetFNum('Geneva',font);SetDlgFont(font,9,savedHost^.procs);
 SetItemProc(d,3,Ptr(savedHost^.procs[DefaultUserItemProc]));
 SetEB(d,5,Chr(Command(n)^.trigger),savedHost^.procs);
 SetEB(d,7,Command(n)^.displayText,savedHost^.procs);
 SetEB(d,9,Command(n)^.keyword,savedHost^.procs);
 SetCtl(d,10,Boolean(Command(n)^.pushCaller),savedHost^.procs);FinishDrawing(d)
end;
procedure CommandListEvent(item:Integer;event:EventRecord;d:DialogPtr);
var p,c:Point;dummy:Boolean;now:LongInt;n,added:Integer;commandPtr:HierCommandPtr;
begin
 case item of
  1:begin ChangedResource(keys);WriteResource(keys);BBSRmveDlog(d,savedHost^.procs) end;
  2:begin
   HUnlock(keys);ReleaseResource(keys);keys:=Get1Resource('KEYS',0);
   if keys<>nil then begin HNoPurge(keys);HLock(keys);keyCount:=(GetHandleSize(keys)-1024) div 516 end;
   BBSRmveDlog(d,savedHost^.procs)
  end;
  4:begin
   p:=event.where;GlobalToLocal(p);itemList^^.mouseLoc:=p;
   dummy:=LClick(p,0,itemList);SetPt(c,0,0);
   if LGetSelect(true,c,itemList) then begin
    now:=TickCount;
    if lastRow=c.v then begin
     if lastClick+GetDblTime>=now then OpenCommand(lastRow+1) else lastClick:=now
    end else begin lastRow:=c.v;lastClick:=now end
   end else begin lastClick:=0;lastRow:=-1 end
  end;
  5:begin
   keyCount:=keyCount+1;n:=keyCount;added:=LAddRow(1,n,itemList);
   HUnlock(keys);SetHandleSize(keys,Integer(n*516+1024));HNoPurge(keys);HLock(keys);
   Command(n)^.trigger:=Ord('?');
   {The original copies eight bytes of each literal, including its unused tail.}
   Command(n)^.displayText:='????';Command(n)^.keyword:='????';
   commandPtr:=Command(n);
   HierBytePtr(PDAt(@commandPtr^.displayText,5))^.value:=$98;
   HierBytePtr(PDAt(@commandPtr^.displayText,6))^.value:=$4E;
   HierBytePtr(PDAt(@commandPtr^.displayText,7))^.value:=$56;
   HierBytePtr(PDAt(@commandPtr^.keyword,5))^.value:=$08;
   HierBytePtr(PDAt(@commandPtr^.keyword,6))^.value:=$04;
   HierBytePtr(PDAt(@commandPtr^.keyword,7))^.value:=$3F;
   Command(n)^.pushCaller:=1;addingRow:=true;OpenCommand(n)
  end;
  6:if lastRow=-1 then SysBeep(5) else OpenCommand(lastRow+1);
  7:if lastRow=-1 then SysBeep(5) else begin
   n:=lastRow+1;
   if n<keyCount then BlockMove(Ptr(Command(n+1)),Ptr(Command(n)),LongInt(keyCount-n)*516);
   LDelRow(1,lastRow,itemList);lastRow:=-1;keyCount:=keyCount-1
   {Original deletion does not shrink KEYS. Preserve its trailing record.}
  end
 end
end;
procedure OpenCommands;
var d:DialogPtr;dummy:Boolean;font,kind,i,added:Integer;h:Handle;r,bounds:Rect;size:Point;
begin
 d:=GetNewDialog(133,nil,Pointer(-1));
 dummy:=BBSDialog(d,@CommandListEvent,@ClosePreferences,@DisposePreferences,true,savedHost^.procs);
 GetFNum('Geneva',font);SetDlgFont(font,9,savedHost^.procs);
 SetItemProc(d,3,Ptr(savedHost^.procs[DefaultUserItemProc]));
 lastRow:=-1;lastClick:=TickCount-GetDblTime;
 SetItemProc(d,4,@UpdateList);GetDItem(d,4,kind,h,r);r.right:=r.right-16;
 SetRect(bounds,0,0,1,0);SetPt(size,0,0);
 itemList:=LNew(r,bounds,size,0,d,false,false,false,true);itemList^^.lClickLoop:=@DragItem;
 if keyCount>0 then begin added:=LAddRow(keyCount,0,itemList);for i:=1 to keyCount do RefreshRow(i) end;
 LDoDraw(true,itemList);FinishDrawing(d)
end;
function FixPath(s:Str255):Str255;
var base:Str255;
begin
 if s[1]=':' then begin
  PathNameFromDirID(savedHost^.AppDir,savedHost^.AppVRefNum,@base,savedHost^.procs);
  base[0]:=Chr(Length(base)-1);FixPath:=Concat(base,s)
 end else FixPath:=s
end;
function SimplifyPath(s:Str255):Str255;
var base,t:Str255;n:Integer;
begin
 PathNameFromDirID(savedHost^.AppDir,savedHost^.AppVRefNum,@base,savedHost^.procs);
 SimplifyPath:=s;
 if Length(base)<=Length(s) then begin
  t:=s;t[0]:=base[0];
  if t=base then begin
   n:=Length(base);t:=s;t[0]:=Chr(Length(s)-n+1);
   BlockMove(@t[n],@t[1],Length(t));SimplifyPath:=t
  end
 end
end;
function HierCreateFile(vRef:Integer;dir:LongInt;name:Str255;creator,kind:OSType):OSErr;
var pb:HParamBlockRec;err:OSErr;
begin
 pb.ioNamePtr:=@name;pb.ioVRefNum:=vRef;pb.ioDirID:=dir;pb.ioFVersNum:=0;
 err:=PBHCreate(@pb,false);
 if err=noErr then begin
  pb.ioFDirIndex:=0;err:=PBHGetFInfo(@pb,false);
  if err=noErr then begin
   pb.ioFlFndrInfo.fdType:=kind;pb.ioFlFndrInfo.fdCreator:=creator;
   pb.ioDirID:=dir;err:=PBHSetFInfo(@pb,false)
  end
 end;
 HierCreateFile:=err
end;
procedure HierEditFile(name:Str255;vRef:Integer;dir:LongInt;p:ProcArray);
inline $205F,$2068,$040C,$4E90;
procedure PreferencesEvent(item:Integer;event:EventRecord;d:DialogPtr);
var s:Str255;err:OSErr;where:Point;reply:SFReply;types:SFTypeList;
begin
 case item of
  14:OpenCommands;
  4,8,12:begin
   GetEB(prefDialog,item-2,@s,savedHost^.procs);
   if s='' then SysBeep(5) else begin
    s:=FixPath(s);err:=noErr;
    if Ord(FileExists(s,0,0,savedHost^.procs))<>1 then err:=HierCreateFile(0,0,s,'PBAD','TEXT');
    if err<>noErr then SysBeep(5) else HierEditFile(s,0,0,savedHost^.procs)
   end
  end;
  3,7,11:begin
   types[0]:='TEXT';SetPt(where,80,55);
   SFGetFile(where,'',nil,1,@types,nil,reply);
   if reply.good then begin
    PathNameFromDirID(PDLongPtr(Ptr($398))^,-PDWordPtr(Ptr($214))^,@s,savedHost^.procs);
    s:=Concat(s,reply.fName);s:=SimplifyPath(s);
    SetEB(prefDialog,item-1,s,savedHost^.procs)
   end
  end
 end
end;
procedure ShowPreferences(host:PDHostPtr);
var dummy:Boolean;font:Integer;
begin
 if keys=nil then begin SysBeep(5);exit(ShowPreferences) end;
 if prefVisible then begin SelectWindow(prefDialog);exit(ShowPreferences) end;
 prefVisible:=true;prefDialog:=GetNewDialog(128,nil,Pointer(-1));
 SetWTitle(prefDialog,host^.Modules^^[host^.ModuleID]^^.name);LockModule(host^.procs);
 dummy:=BBSDialog(prefDialog,@PreferencesEvent,@ClosePreferences,@DisposePreferences,true,host^.procs);
 GetFNum('Geneva',font);SetDlgFont(font,9,host^.procs);
 SetEB(prefDialog,2,PDStringPtr(keys^)^,host^.procs);
 SetEB(prefDialog,6,PDStringPtr(PDAt(keys^,256))^,host^.procs);
 SetEB(prefDialog,10,PDStringPtr(PDAt(keys^,512))^,host^.procs);
 SetEB(prefDialog,15,PDStringPtr(PDAt(keys^,768))^,host^.procs);FinishDrawing(prefDialog)
end;
