unit PALogInChain;
{PA host: v1.0b4d6}
{PA filename: LoginChain}

{Copyright ©1992-1994, Colen Garoutte-Carson}
{All Rights Reserved.}

{This source code may be modified and distributed freely, but only for use with}
{Public Address BBS Software}

interface
uses
ClassicSDK, BBSHeaders;

{$I ProdNavigationTypes.inc}

procedure MAIN (AllGlobals: PNGlobalsPtr);

implementation

type
UserVars = packed record
  stage: integer;
  moduleIndex: integer;
end;

const
ChainList = 3;
Add = 4;
Edit = 5;
Delete = 6;
FinalModule = 8;

var
theList: ListHandle;
TheNum: integer;
LastClickItem: integer;
tempAllGlobals: PNGlobalsPtr;
visDlg: boolean;
prefsDialog: dialogPtr;

procedure clobber (theDialog: DialogPtr);
begin

  if theDialog = prefsDialog then
  begin
    visDlg := false;
    LDispose(theList);
    UnlockModule(tempAllGlobals^.procs);
  end;
  disposeDialog(theDialog);

end;

procedure close (theDialog: DialogPtr);
var
err: OSErr;
s: str255;
begin

  GetEB(theDialog, FinalModule, @s, tempAllGlobals^.procs);
  err := SetKeyRes(1, 0, s, tempAllGlobals^.procs);
  BBSRmveDlog(theDialog, tempAllGlobals^.procs);

end;

function MyDragListItem (r: rect; startPoint: point; TheList: ListHandle): point;
var
curPos, whereIsIt: point;
lastScroll: longint;
curR: rect;
IsDrawn: boolean;
modi, half: integer;
myPat,scrollPat: Pattern;
begin
  modi := 0;
  lastScroll := tickCount;
  curPos := startPoint;
  GetIndPattern(myPat, 128, 1);
  GetIndPattern(scrollPat,128,2);
  PenPat(myPat);
  PenMode(srcXOr);
  FrameRect(r);
  IsDrawn := true;
  curR := r;
  while WaitMouseUp do
  begin
    GetMouse(whereIsIt);
    whereIsIt.h := startPoint.h;
    if longint(WhereIsIT) <> longint(curPos) then
    begin
      if IsDrawn then
      FrameRect(curR);
      OffsetRect(curR, 0, -(curPos.v - WhereIsIt.v));
      curPos := whereIsIt;
      IsDrawn := (curPos.v >= theList^^.rView.top) and (curPos.v <= theList^^.rView.bottom);
      if IsDrawn then
      FrameRect(curR);
    end;
    if IsDrawn then
    if lastScroll + 4 < tickCount then
    begin
      half := (r.bottom - r.top) div 2;
      if (curPos.v >= theList^^.rView.top) and (curPos.v <= theList^^.rView.top + half) then
      begin
        if GetCtlValue(theList^^.vScroll) > 0 then
        begin
          FrameRect(curR);
          PenMode(srcCopy);
          PenPat(scrollPat);
          lScroll(0, -1, theList);
          PenMode(srcXOr);

          PenPat(myPat);
          FrameRect(curR);
          modi := modi - (r.bottom - r.top);
          lastScroll := tickCount;
        end;
      end
      else if (curPos.v <= theList^^.rView.bottom) and (curPos.v >= theList^^.rView.bottom - half) then
      begin
        if GetCtlValue(theList^^.vScroll) < GetCtlMax(theList^^.vScroll) then
        begin
          FrameRect(curR);
          PenMode(srcCopy);
          PenPat(scrollPat);
          lScroll(0, 1, theList);
          PenMode(srcXOr);

          PenPat(myPat);
          FrameRect(curR);
          modi := modi + (r.bottom - r.top);
          lastScroll := tickCount;
        end;
      end;
    end;
  end;
  if IsDrawn then
  FrameRect(curR);

  PenPat(scrollPat);
  PenMode(srcCopy);
  if IsDrawn = false then
  MyDragListItem := point($80008000)
  else
  begin
    MyDragListItem.v := (curPos.v - startPoint.v) + modi;
    MyDragListItem.h := startPoint.h;
  end;
end;

procedure MoveAfter (MoveThis, AfterThis: integer);
var
temp, temp2: string;
tempCell, tempCell2: string;
myPt: point;
a, x: integer;
err: OSErr;
begin
  myPt.h := 0;
  with tempAllGlobals^ do
  begin
    if MoveThis < AfterThis then
    begin
      err := GetKeyRes(0, MoveThis, @temp, procs);
      for a := MoveThis to AfterThis - 1 do
      begin
        err := GetKeyRes(0, a + 1, @temp2, procs);
        err := SetKeyRes(0, a, temp2, procs);
        myPt.v := a - 1;
        LSetCell(@temp2[1], length(temp2), myPt, theList);
      end;
      err := SetKeyRes(0, AfterThis, temp, procs);
      myPt.v := AfterThis - 1;
      LSetCell(@temp[1], length(temp), myPt, theList);
    end
    else	{if MoveThis > AfterThis then}
    begin
      err := GetKeyRes(0, MoveThis, @temp, procs);
      for a := MoveThis downto AfterThis + 2 do
      begin
        err := GetKeyRes(0, a - 1, @temp2, procs);
        err := SetKeyRes(0, a, temp2, procs);
        myPt.v := a - 1;
        LSetCell(@temp2[1], length(temp2), myPt, theList);
      end;
      err := SetKeyRes(0, AfterThis + 1, temp, procs);
      myPt.v := AfterThis;
      LSetCell(@temp[1], length(temp), myPt, theList);
    end;
  end;
end;

procedure updateList (theDialog: dialogPtr; itemNo: integer);
var itemType:Integer; item:Handle; box:Rect;
begin
  GetDItem(theDialog,itemNo,itemType,item,box);
  {Prod borrows the window visible region instead of allocating a rectangle.}
  LUpdate(GrafPtr(theDialog)^.visRgn,TheList);
  box.top:=box.top-1; box.bottom:=box.bottom+1; box.left:=box.left-1;
  FrameRect(box);
end;

function DragRoutine: boolean;
var
theCell, where, theLoc: point;
a: integer;
suc, moveBack: boolean;
r, rView: rect;
Item: handle;
itemType: integer;
dragRgn: RgnHandle;
begin

  if theList^^.dataBounds.bottom > 0 then
  begin
    theLoc := theList^^.mouseLoc;
    longint(where) := 0;
    while LGetSelect(true, where, theList) do	{Make sure nothing is selected}
    LSetSelect(false, where, theList);
    theCell.h := 0;
    suc := false;
    for a := 0 to theList^^.dataBounds.bottom - 1 do	{Find cell that was clicked on}
    begin
      theCell.v := a;
      LRect(r, theCell, theList);
      if PtInRect(theLoc, r) then
      begin
        LSetSelect(true, theCell, theList);
        suc := true;
        leave;
      end;
    end;
    if suc then
    begin
      if stilldown then
      begin
        {GetDItem(MEdit, MsgLst, itemType, Item, rView);}
        {Get rect of the list}
        DragRgn := NewRgn;
        RectRgn(dragRgn, r);		{Drag around the outline of current cell}
        where := MyDragListItem(r, theLoc, theList);
        {longint(where) := DragGrayRgn(dragRgn, theLoc, rView, MEdit^.portRect, vAxisOnly, nil);}
        if (longint(where) <> $80008000) then
        if where.v <> 0 then
        begin					{Outline was moved, and is within the list}
          moveBack := where.v < 0;
          if moveBack then
          where.v := theCell.v + (((where.v + 1) div (r.bottom - r.top)) - 1)
          else
          where.v := theCell.v + (where.v div (r.bottom - r.top));
          if where.v > TheNum - 1 then
          where.v := TheNum - 1;
          if where.v < -1 then
          where.v := -1;
          if (where.v <> theCell.v) and (where.v <> theCell.v - 1) then	{Can't move after self or after previous}
          begin
            LastClickItem := -1;
            LDoDraw(false, theList);
            if where.v = -1 then
            MoveAfter(theCell.v + 1, 0)
            else
            MoveAfter(theCell.v + 1, where.v + 1);
            LDoDraw(true, theList);
            updateList(prefsDialog, ChainList);
            if MoveBack then
            theCell.v := where.v + 1
            else
            theCell.v := where.v;
          end;
        end;
        disposeRgn(dragRgn);
      end;
      longint(where) := 0;
      while LGetSelect(true, where, theList) do	{Make sure nothing is selected}
      LSetSelect(false, where, theList);
      LSetSelect(true, theCell, theList);
    end;
  end;
  DragRoutine := false;

end;

procedure event (item: integer; theEvent: EventRecord; theDialog: DialogPtr);
var
myPt, thePt: point;
s: str255;
err: OSErr;
dummy: boolean;
x: integer;
begin

  with tempAllGlobals^ do
  case item of
    Add:
    begin
      SetPt(myPt, 0, 0);
      if LGetSelect(true, myPt, TheList) then
      begin
        LSetSelect(false, myPt, TheList);
        GetEB(theDialog, Edit, @s, procs);
        err := SetKeyRes(0, myPt.v + 1, s, procs);
        LSetCell(@s[1], length(s), myPt, TheList);
        s := '<undefined>';
      end else begin
        GetEB(theDialog,Edit,@s,procs);
        if s='' then s:='<undefined>';
      end;

      SetEB(theDialog,Edit,s,procs);
      TheNum := TheNum + 1;
      err := SetKeyRes(0, TheNum, s, procs);
      SetPt(myPt, 0, TheNum - 1);
      x := LAddRow(1, TheNum - 1, TheList);
      LSetCell(@s[1], length(s), myPt, TheList);
      LSetSelect(true, myPt, TheList);
      LastClickItem := myPt.v;
    end;
    Delete:
    begin
      SetPt(myPt, 0, 0);
      if LGetSelect(true, myPt, TheList) then
      begin
        DeleteResIndexEntry('KEY#', 0, myPt.v + 1, procs);
        lDelRow(1, myPt.v, TheList);
        SetEB(theDialog, Edit, '', procs);
        LastClickItem := -1;
        TheNum := TheNum - 1;
      end
      else
      SysBeep(1);
    end;
    ChainList:
    begin
      thePt := theEvent.where;
      GlobalToLocal(thePt);
      TheList^^.mouseLoc := thePt;
      dummy := LClick(thePt, 0, TheList);
      SetPt(myPt, 0, 0);
      if LGetSelect(true, myPt, TheList) then
      begin
        if LastClickItem <> myPt.v then
        begin
          if LastClickItem <> -1 then
          begin
            SetPt(thePt, 0, LastClickItem);
            GetEB(theDialog, Edit, @s, procs);
            err := SetKeyRes(0, LastClickItem + 1, s, procs);
            LSetCell(@s[1], length(s), thePt, TheList);
          end;
          LSetSelect(true, myPt, TheList);
          err := GetKeyRes(0, myPt.v + 1, @s, procs);
          SetEB(theDialog, Edit, s, procs);
          LastClickItem := myPt.v;
        end;
      end
      else
      begin
        {Deselecting must commit the previously edited row too.}
        if LastClickItem<>-1 then begin
          SetPt(thePt,0,LastClickItem);
          GetEB(theDialog,Edit,@s,procs);
          err:=SetKeyRes(0,LastClickItem+1,s,procs);
          LSetCell(@s[1],Length(s),thePt,TheList);
        end;
        SetEB(theDialog,Edit,'',procs);
        LastClickItem := -1;
      end;
    end;
    otherwise
  end;

end;

procedure MAIN (AllGlobals: PNGlobalsPtr);
var
err: OSErr;
s: str255;
item: handle;
x, y, a, itemType, savedModule, parentModule: integer;
box, box2: rect;
cSize: point;
dummy: boolean;
begin
  with AllGlobals^ do
  if CompatRef = $0100B002 then
  case Message of
    {Prod relays child notifications to the caller below the chain frame.}
    XReceive:
    if IncomingType='HEY!' then with OnlineUsers^^[ActiveEntry]^^ do begin
      savedModule:=curModule; PopModule(procs); parentModule:=curModule;
      PushModule(procs); curModule:=savedModule;
      SendToModuleByID(IncomingType,Incoming,IncomingSize,parentModule,procs);
    end;

    XInitialize:
    tempAllGlobals := AllGlobals;
    XPref:
    begin
      if visDlg then
      SelectWindow(prefsDialog)
      else
      begin
        visDlg := true;
        prefsDialog := GetNewDialog(128, nil, pointer(-1));
        SetWTitle(prefsDialog, Modules^^[ModuleID]^^.name);
        LockModule(procs);
        dummy := BBSDialog(prefsDialog, @event, @close, @clobber, false, procs);
        GetFNum('Geneva', x);
        SetDlgFont(x, 9, procs);
        err := GetKeyRes(1, 0, @s, procs);
        SetEB(PrefsDialog, FinalModule, s, procs);
        LastClickItem := -1;
        GetDItem(prefsDialog, ChainList, itemType, item, box);
        SetDItem(prefsDialog, ChainList, itemType, @updateList, box);
        box.right := box.right - SBarWidth;
        SetRect(box2, 0, 0, 1, 0);
        SetPt(cSize, 0, 0);
        TheList := LNew(box, box2, cSize, 0, PrefsDialog, false, false, false, true);
        TheList^^.lClickLoop := @DragRoutine;
        TheNum := GetTotalResIndex('KEY#', 0, procs);
        x := LAddRow(TheNum,0,TheList);
        if TheNum > 0 then
        for y := 1 to TheNum do
        begin
          SetPt(cSize, 0, (y - 1));
          err := GetKeyRes(0, y, @s, procs);
          LSetCell(@s[1], length(s), cSize, TheList);
        end;
        LDoDraw(true, TheList);
        ShowWindow(PrefsDialog);
      end;
    end;
    XUserActive:
    with OnlineUsers^^[ActiveEntry]^^ do
    begin
      case UserVars(ModulePrivates^^[ModuleID]).stage of
        0:
        begin
          UserVars(ModulePrivates^^[ModuleID]).moduleIndex := 1;
          UserVars(ModulePrivates^^[ModuleID]).stage := 1;
        end;
        1:
        begin
          if UserVars(ModulePrivates^^[ModuleID]).moduleIndex <= GetTotalResIndex('KEY#', 0, procs) then
          begin
            err := GetKeyRes(0, UserVars(ModulePrivates^^[ModuleID]).moduleIndex, @s, procs);
            if HasAccess(s, procs) then
            begin
              pushModule(procs);
              if LinkByKeyword(s, procs) <> noErr then
              begin
                popModule(procs);
                SendANSIString(concat('Sorry, there was an error linking to "', s, '"!'), false, procs);
                UserVars(ModulePrivates^^[ModuleID]).stage := 2;
              end;
            end;
          end
          else
          UserVars(ModulePrivates^^[ModuleID]).stage := 2;
          UserVars(ModulePrivates^^[ModuleID]).moduleIndex := UserVars(ModulePrivates^^[ModuleID]).moduleIndex + 1;
        end;
        2:
        begin
          if Link(1, 0, procs) <> noErr then
          begin
            doCR(3, procs);
            SendANSIString('Sorry, there was an error linking!', false, procs);
            disconnect(procs);
          end;
          UserVars(ModulePrivates^^[ModuleID]).stage := 0;
        end;
        otherwise
      end;
    end;
  end;

end;

end.
