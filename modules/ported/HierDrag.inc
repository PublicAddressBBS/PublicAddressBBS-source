{The outline follows only the vertical coordinate. Edge scrolling contributes
 to the eventual displacement; release outside the view cancels the move.}
function DragListItem(list: ListHandle; start: Point; r: Rect): LongInt;
var current,next,resultPoint: Point; outline: Rect; inside: Boolean;
    lastTick: LongInt; scrolled,rowHeight,direction: Integer;
    dragPattern,normalPattern: Pattern; result: LongInt;
begin
    current := start; outline := r; scrolled := 0; rowHeight := r.bottom-r.top;
    lastTick := TickCount;
    GetIndPattern(dragPattern,128,1); GetIndPattern(normalPattern,128,2);
    PenPat(dragPattern); PenMode(srcXor); FrameRect(outline); inside := true;
    while WaitMouseUp do begin
        GetMouse(next); next.h := start.h;
        if next.v<>current.v then begin
            if inside then FrameRect(outline);
            OffsetRect(outline,0,next.v-current.v); current := next;
            inside := (current.v>=list^^.rView.top) and (current.v<=list^^.rView.bottom);
            if inside then FrameRect(outline)
        end;
        if inside then if TickCount>lastTick+4 then begin
            direction := 0;
            if current.v<=list^^.rView.top+rowHeight div 2 then begin
                if GetCtlValue(list^^.vScroll)>0 then direction := -1
            end else if current.v>=list^^.rView.bottom-rowHeight div 2 then
                if GetCtlValue(list^^.vScroll)<GetCtlMax(list^^.vScroll) then direction := 1;
            if direction<>0 then begin
                FrameRect(outline); PenMode(srcCopy); PenPat(normalPattern);
                LScroll(0,direction,list);
                PenMode(srcXor); PenPat(dragPattern); FrameRect(outline);
                scrolled := scrolled+direction*rowHeight; lastTick := TickCount
            end
        end
    end;
    if inside then FrameRect(outline);
    PenPat(normalPattern); PenMode(srcCopy); result := $80008000;
    if inside then begin
        resultPoint.v := scrolled+current.v-start.v; resultPoint.h := start.h;
        BlockMove(@resultPoint,@result,4)
    end;
    DragListItem := result
end;

function DragItem: Boolean;
var cell,selected,origin,displacement: Point; r: Rect; delta: LongInt;
    i,after,rowHeight: Integer; found,movingUp: Boolean; region: RgnHandle;
begin
    DragItem := false;
    if itemList^^.dataBounds.bottom<=0 then exit(DragItem);
    origin := itemList^^.mouseLoc; SetPt(cell,0,0);
    while LGetSelect(true,cell,itemList) do LSetSelect(false,cell,itemList);
    found := false; i := 0;
    while (i<itemList^^.dataBounds.bottom) and not found do begin
        SetPt(selected,0,i); LRect(r,selected,itemList);
        found := PtInRect(origin,r);
        if found then LSetSelect(true,selected,itemList) else i := i+1
    end;
    if not found then exit(DragItem);
    if StillDown then begin
        region := NewRgn; RectRgn(region,r);
        delta := DragListItem(itemList,origin,r); BlockMove(@delta,@displacement,4);
        rowHeight := r.bottom-r.top;
        if (delta<>$80008000) and (displacement.v<>0) then begin
            movingUp := displacement.v<0;
            if movingUp then after := (displacement.v+1) div rowHeight-1
            else after := displacement.v div rowHeight;
            after := selected.v+after;
            if after>=itemList^^.dataBounds.bottom then after := itemList^^.dataBounds.bottom-1;
            if after< -1 then after := -1;
            if (after<>selected.v) and (after<>selected.v-1) then begin
                lastRow := -1; LDoDraw(false,itemList);
                MoveAfter(selected.v+1,after+1); LDoDraw(true,itemList);
                UpdateList(FrontWindow,4);
                if movingUp then selected.v := after+1 else selected.v := after
            end
        end;
        DisposeRgn(region)
    end;
    SetPt(cell,0,0);
    while LGetSelect(true,cell,itemList) do LSetSelect(false,cell,itemList);
    LSetSelect(true,selected,itemList)
end;
