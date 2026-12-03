{Production preferences: changes in the two subordinate lists are tentative
 until their OK button writes the resource. Cancel reloads the disk resource.}
procedure SetItemProc(d:DialogPtr;n:Integer;p:Ptr);
var kind:Integer;h:Handle;r:Rect;
begin GetDItem(d,n,kind,h,r);SetDItem(d,n,kind,Handle(p),r) end;
procedure ToggleControl(d:DialogPtr;n:Integer);
var kind:Integer;h:Handle;r:Rect;
begin GetDItem(d,n,kind,h,r);SetCtlValue(ControlHandle(h),Abs(GetCtlValue(ControlHandle(h))-1)) end;
procedure FinishDrawing(d:DialogPtr);
begin ShowWindow(d);DrawDialog(d);ValidRect(d^.portRect) end;
procedure DisposePreferences(d:DialogPtr);
begin
 if d=prefDialog then begin prefVisible:=false;UnlockModule(savedHost^.procs) end;
 DisposeDialog(d)
end;
procedure ClosePreferences(d:DialogPtr);
var s:Str255;
begin
 if d=prefDialog then with savedHost^ do begin
  promptHandle^^.kind:=GetCtlVal(d,1,procs);
  GetEB(d,4,@promptHandle^^.promptText,procs);
  GetEB(d,6,@promptHandle^^.allowed,procs);GetEB(d,8,@promptHandle^^.disallowed,procs);
  promptHandle^^.promptLength:=GetEBVal(d,10,procs);GetEB(d,12,@s,procs);
  if s='' then promptHandle^^.replaceChar:=0 else promptHandle^^.replaceChar:=Ord(s[1]);
  promptHandle^^.minimum:=GetEBVal(d,15,procs);promptHandle^^.maximum:=GetEBVal(d,17,procs);
  promptHandle^^.backgroundColor:=GetEBVal(d,23,procs);
  promptHandle^^.capitalize:=Ord(GetCtl(d,18,procs));
  promptHandle^^.smartcaps:=Ord(GetCtl(d,19,procs));
  promptHandle^^.filter:=Ord(GetCtl(d,20,procs));
  promptHandle^^.background:=Ord(GetCtl(d,21,procs));
  promptHandle^^.numericOnly:=Ord(GetCtl(d,13,procs));
  ChangedResource(Handle(promptHandle));WriteResource(Handle(promptHandle))
 end;
 BBSRmveDlog(d,savedHost^.procs)
end;
function ChoiceText(n:Integer):Str255;
begin
 ChoiceText:=Concat('When "',Chr(Choice(n)^.trigger),'" is pressed, display "',
  Choice(n)^.displayText,'" and set the prompt to "',Choice(n)^.makePrompt,'"')
end;
function RuleText(n:Integer):Str255;
var s,t,op:Str255;r:MMRulePtr;
begin
 r:=Rule(n);
 case r^.operation of
  1,2,3,4,5,6:begin
   case r^.operation of
    1:op:='<';2:op:='<=';3:op:='=';4:op:='>=';5:op:='>';6:op:=Chr(173)
   end;
   s:=Concat('if # ',op,' ',NumberText(Number(r^.comparison)),', ')
  end;
  7,8,9,10,11,12:begin
   case r^.operation of
    7:op:='=';8:op:=Chr(173);9:op:='contains';10:op:='does not contain';
    11:op:='starts with';12:op:='ends with'
   end;
   if r^.matchCase<>0 then t:='case sensitive' else t:='case insensitive';
   s:=Concat('if str ',op,' (',t,') "',r^.comparison,'", ')
  end;
  13:s:='unconditionally '
 end;
 s:=Concat(s,'link to "',r^.keyword,'"');
 if r^.pushCaller<>0 then s:=Concat(s,' (return when done)');RuleText:=s
end;
procedure RefreshRow(n:Integer);
var c:Cell;s:Str255;
begin
 if editingRules then s:=RuleText(n) else s:=ChoiceText(n);
 SetPt(c,0,n-1);LSetCell(@s[1],Length(s),c,itemList)
end;
procedure UpdateList(d:DialogPtr;n:Integer);
var kind:Integer;h:Handle;r:Rect;region:RgnHandle;
begin
 GetDItem(d,n,kind,h,r);region:=NewRgn;
 r.top:=r.top-1;r.bottom:=r.bottom+1;r.left:=r.left-1;
 RectRgn(region,r);LUpdate(region,itemList);DisposeRgn(region);FrameRect(r)
end;
procedure EditChoiceEvent(item:Integer;event:EventRecord;d:DialogPtr);
var s:Str255;c:Cell;
begin
 case item of
  1:begin
   GetEB(d,5,@s,savedHost^.procs);if s='' then s:=CR;
   Choice(editRow)^.trigger:=Ord(s[1]);
   GetEB(d,7,@s,savedHost^.procs);CopyString(@s,PDAt(Ptr(Choice(editRow)),2));
   GetEB(d,9,@s,savedHost^.procs);CopyString(@s,PDAt(Ptr(Choice(editRow)),258));
   RefreshRow(editRow);SetPt(c,0,editRow-1);LDraw(c,itemList);
   addingRow:=false;BBSRmveDlog(d,savedHost^.procs)
  end;
  2:begin
   if addingRow then begin
    addingRow:=false;promptHandle^^.numChoices:=promptHandle^^.numChoices-1;
    SetHandleSize(Handle(promptHandle),Integer(promptHandle^^.numChoices*514+794));
    LDelRow(1,editRow-1,itemList)
   end;
   BBSRmveDlog(d,savedHost^.procs)
  end
 end
end;
procedure EditRuleEvent(item:Integer;event:EventRecord;d:DialogPtr);
var s:Str255;c:Cell;
begin
 case item of
  6,11:ToggleControl(d,item);
  1:begin
   GetEB(d,7,@s,savedHost^.procs);if Length(s)>80 then s[0]:=Chr(80);
   CopyString(@s,PDAt(Ptr(Rule(editRow)),4));
   GetEB(d,10,@s,savedHost^.procs);if Length(s)>11 then s[0]:=Chr(11);
   CopyString(@s,PDAt(Ptr(Rule(editRow)),86));
   Rule(editRow)^.matchCase:=Ord(GetCtl(d,6,savedHost^.procs));
   Rule(editRow)^.pushCaller:=Ord(GetCtl(d,11,savedHost^.procs));
   Rule(editRow)^.operation:=GetCtlVal(d,5,savedHost^.procs);
   RefreshRow(editRow);SetPt(c,0,editRow-1);LDraw(c,itemList);
   addingRow:=false;BBSRmveDlog(d,savedHost^.procs)
  end;
  2:begin
   if addingRow then begin
    addingRow:=false;numRules:=numRules-1;SetHandleSize(links,Integer(numRules*100));
    LDelRow(1,editRow-1,itemList)
   end;
   BBSRmveDlog(d,savedHost^.procs)
  end
 end
end;
procedure OpenEditor(n:Integer);
var d:DialogPtr;dummy:Boolean;font:Integer;
begin
 editRow:=n;
 if editingRules then d:=GetNewDialog(131,nil,Pointer(-1)) else d:=GetNewDialog(132,nil,Pointer(-1));
 with savedHost^ do begin
  if editingRules then dummy:=BBSDialog(d,@EditRuleEvent,@ClosePreferences,@DisposePreferences,true,procs)
  else dummy:=BBSDialog(d,@EditChoiceEvent,@ClosePreferences,@DisposePreferences,true,procs);
  QuasiModal(d,true,procs);GetFNum('Geneva',font);SetDlgFont(font,9,procs);
  SetItemProc(d,3,Ptr(procs[DefaultUserItemProc]));
  if editingRules then begin
   SetEB(d,7,Rule(n)^.comparison,procs);SetEB(d,10,Rule(n)^.keyword,procs);
   SetCtl(d,6,Boolean(Rule(n)^.matchCase),procs);
   SetCtl(d,11,Boolean(Rule(n)^.pushCaller),procs);SetCtlVal(d,5,Rule(n)^.operation,procs)
  end else begin
   SetEB(d,5,Chr(Choice(n)^.trigger),procs);SetEB(d,7,Choice(n)^.displayText,procs);
   SetEB(d,9,Choice(n)^.makePrompt,procs)
  end
 end;
 FinishDrawing(d)
end;
procedure MoveAfter(source,after:Integer);
var heldChoice:MMChoice;heldRule:MMRule;i:Integer;
begin
 if editingRules then begin
  heldRule:=Rule(source)^;
  if source<after then begin
   for i:=source to after-1 do begin Rule(i)^:=Rule(i+1)^;RefreshRow(i) end;
   Rule(after)^:=heldRule;RefreshRow(after)
  end else begin
   for i:=source downto after+2 do begin Rule(i)^:=Rule(i-1)^;RefreshRow(i) end;
   Rule(after+1)^:=heldRule;RefreshRow(after+1)
  end
 end else begin
  heldChoice:=Choice(source)^;
  if source<after then begin
   for i:=source to after-1 do begin Choice(i)^:=Choice(i+1)^;RefreshRow(i) end;
   Choice(after)^:=heldChoice;RefreshRow(after)
  end else begin
   for i:=source downto after+2 do begin Choice(i)^:=Choice(i-1)^;RefreshRow(i) end;
   Choice(after+1)^:=heldChoice;RefreshRow(after+1)
  end
 end
end;
{$I MainMenuDrag.inc}
procedure ListEvent(item:Integer;event:EventRecord;d:DialogPtr);
var c,p:Point;dummy:Boolean;n,added:Integer;now:LongInt;h:Handle;
begin
 case item of
  1:begin
   if editingRules then h:=links else h:=Handle(promptHandle);
   ChangedResource(h);WriteResource(h);BBSRmveDlog(d,savedHost^.procs)
  end;
  2:begin
   if editingRules then begin
    HUnlock(links);ReleaseResource(links);links:=GetResource('LNKS',0);
    if links=nil then begin ReleaseResource(Handle(promptHandle));promptHandle:=nil end
    else begin HNoPurge(links);HLock(links);numRules:=GetHandleSize(links) div 100 end
   end else begin
    HUnlock(Handle(promptHandle));ReleaseResource(Handle(promptHandle));
    promptHandle:=MMPromptHandle(GetResource('PMPT',0));
    if promptHandle=nil then begin ReleaseResource(links);links:=nil end
    else begin HNoPurge(Handle(promptHandle));HLock(Handle(promptHandle)) end
   end;
   BBSRmveDlog(d,savedHost^.procs)
  end;
  4:begin
   p:=event.where;GlobalToLocal(p);itemList^^.mouseLoc:=p;
   dummy:=LClick(p,0,itemList);SetPt(c,0,0);
   if LGetSelect(true,c,itemList) then begin
    now:=TickCount;
    if lastRow=c.v then begin
     if lastClick+GetDblTime>=now then OpenEditor(lastRow+1) else lastClick:=now
    end else begin lastRow:=c.v;lastClick:=now end
   end else begin lastClick:=0;lastRow:=-1 end
  end;
  5:begin
   if editingRules then begin
    numRules:=numRules+1;n:=numRules;added:=LAddRow(1,n,itemList);
    SetHandleSize(links,Integer(n*100));
    Rule(n)^.comparison[0]:=Chr(0);Rule(n)^.keyword[0]:=Chr(0);
    Rule(n)^.operation:=7;Rule(n)^.pushCaller:=0;Rule(n)^.matchCase:=0
   end else begin
    promptHandle^^.numChoices:=promptHandle^^.numChoices+1;n:=promptHandle^^.numChoices;
    added:=LAddRow(1,n,itemList);SetHandleSize(Handle(promptHandle),Integer(n*514+794));
    Choice(n)^.trigger:=Ord('?');Choice(n)^.displayText[0]:=Chr(0);Choice(n)^.makePrompt[0]:=Chr(0)
   end;
   addingRow:=true;OpenEditor(n)
  end;
  6:if lastRow=-1 then SysBeep(5) else OpenEditor(lastRow+1);
  7:if lastRow=-1 then SysBeep(5) else begin
   n:=lastRow+1;
   if editingRules then begin
    if n<numRules then BlockMove(Ptr(Rule(n+1)),Ptr(Rule(n)),Integer((numRules-n)*100));
    LDelRow(1,lastRow,itemList);lastRow:=-1;numRules:=numRules-1;
    SetHandleSize(links,Integer(numRules*100))
   end else begin
    if n<promptHandle^^.numChoices then BlockMove(Ptr(Choice(n+1)),Ptr(Choice(n)),Integer((promptHandle^^.numChoices-n)*514));
    LDelRow(1,lastRow,itemList);lastRow:=-1;promptHandle^^.numChoices:=promptHandle^^.numChoices-1;
    SetHandleSize(Handle(promptHandle),Integer(promptHandle^^.numChoices*514+794))
   end
  end
 end
end;
procedure OpenList;
var d:DialogPtr;dummy:Boolean;font,kind,i,n,added:Integer;h:Handle;r,bounds:Rect;size:Point;
begin
 d:=GetNewDialog(133,nil,Pointer(-1));
 dummy:=BBSDialog(d,@ListEvent,@ClosePreferences,@DisposePreferences,true,savedHost^.procs);
 QuasiModal(d,true,savedHost^.procs);GetFNum('Geneva',font);SetDlgFont(font,9,savedHost^.procs);
 SetItemProc(d,3,Ptr(savedHost^.procs[DefaultUserItemProc]));
 lastRow:=-1;lastClick:=TickCount-GetDblTime;
 SetItemProc(d,4,@UpdateList);GetDItem(d,4,kind,h,r);r.right:=r.right-16;
 SetRect(bounds,0,0,1,0);SetPt(size,0,0);
 itemList:=LNew(r,bounds,size,0,d,false,false,false,true);itemList^^.lClickLoop:=@DragItem;
 if editingRules then n:=numRules else n:=promptHandle^^.numChoices;
 if n>0 then begin added:=LAddRow(n,0,itemList);for i:=1 to n do RefreshRow(i) end;
 LDoDraw(true,itemList);FinishDrawing(d)
end;
procedure PreferencesEvent(item:Integer;event:EventRecord;d:DialogPtr);
begin
 case item of
  2:begin editingRules:=false;OpenList end;
  25:begin editingRules:=true;OpenList end;
  13,18,19,20,21:ToggleControl(d,item)
 end
end;
procedure OpenPreferences;
var dummy:Boolean;font:Integer;
begin
 if promptHandle=nil then begin SysBeep(5);exit(OpenPreferences) end;
 if prefVisible then begin SelectWindow(prefDialog);exit(OpenPreferences) end;
 prefVisible:=true;prefDialog:=GetNewDialog(130,nil,Pointer(-1));
 with savedHost^ do begin
  SetWTitle(prefDialog,Modules^^[ModuleID]^^.name);LockModule(procs);
  dummy:=BBSDialog(prefDialog,@PreferencesEvent,@ClosePreferences,@DisposePreferences,false,procs);
  GetFNum('Geneva',font);SetDlgFont(font,9,procs);
  SetCtlVal(prefDialog,1,promptHandle^^.kind,procs);
  SetEB(prefDialog,4,promptHandle^^.promptText,procs);
  SetEB(prefDialog,6,promptHandle^^.allowed,procs);SetEB(prefDialog,8,promptHandle^^.disallowed,procs);
  SetEBVal(prefDialog,10,promptHandle^^.promptLength,procs);
  if promptHandle^^.replaceChar<>0 then SetEB(prefDialog,12,Chr(promptHandle^^.replaceChar),procs);
  SetEBVal(prefDialog,15,promptHandle^^.minimum,procs);SetEBVal(prefDialog,17,promptHandle^^.maximum,procs);
  SetEBVal(prefDialog,23,promptHandle^^.backgroundColor,procs);
  SetCtl(prefDialog,18,Boolean(promptHandle^^.capitalize),procs);
  SetCtl(prefDialog,19,Boolean(promptHandle^^.smartcaps),procs);
  SetCtl(prefDialog,20,Boolean(promptHandle^^.filter),procs);
  SetCtl(prefDialog,21,Boolean(promptHandle^^.background),procs);
  SetCtl(prefDialog,13,Boolean(promptHandle^^.numericOnly),procs)
 end;
 FinishDrawing(prefDialog)
end;
