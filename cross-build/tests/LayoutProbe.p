unit LayoutProbe;
{PA keyword: LAYOUT}
interface
uses ClassicSDK, BBSHeaders;
procedure MAIN(g: AllGlobalsPtr);
implementation
type
    Results = array[0..127] of LongInt;
    ResultsPtr = ^Results;
    Callbacks = record delayed: ProcPtr; end;
    CallbacksPtr = ^Callbacks;
    CallbacksHandle = ^CallbacksPtr;
var
    destination: ResultsPtr;
    registered: CallbacksHandle;
procedure Later;
begin
    destination^[38] := $50414242;
end;
procedure MAIN(g: AllGlobalsPtr);
var
    a: AllGlobalsPtr;
    u: UserInfoPtr;
    m: ModulePtr;
    r: ResultsPtr;
    specs: ModuleSpecsPtr;
    color: ^ANSIChar;
begin
    r := ResultsPtr(g);
    a := nil;
    u := nil;
    m := nil;
    r^[0] := Ord4(@a^.Procs);
    r^[1] := Ord4(@a^.OnlineUsers);
    r^[2] := Ord4(@a^.Message);
    r^[3] := Ord4(@a^.ActiveEntry);
    r^[4] := Ord4(@a^.ModuleID);
    r^[5] := Ord4(@a^.Modules);
    r^[6] := Ord4(@a^.SystemPrefs);
    r^[7] := Ord4(@a^.NumUsersOnline);
    r^[8] := Ord4(@u^.ModulePrivates);
    r^[9] := Ord4(@u^.LocalLogon);
    r^[10] := Ord4(@u^.theUser.scrnWidth);
    r^[11] := Ord4(@u^.PauseCRs);
    r^[12] := Ord4(@m^.name);
    r^[13] := SizeOf(UserRec);
    r^[14] := SizeOf(ANSIChar);
    r^[15] := SizeOf(SysAddress);
    r^[16] := SizeOf(MacBinaryHeader);
    r^[17] := SizeOf(ModuleSpecsRec);
    r^[18] := SizeOf(PortRouting);
    r^[19] := Ord4(@a^.ModuleIndex);
    r^[20] := Ord4(@m^.ModuleSpecs);
    r^[21] := Ord4(@u^.theUser.handle);
    r^[22] := Ord4(@u^.theUser.UserNumber);
    r^[23] := Ord4(@u^.theUser.scrnHeight);
    specs := ModuleSpecsPtr(@r^[24]);
    specs^.XMask[XUserActive] := true;
    color := Pointer(@r^[33]);
    color^.bold := true;
    color^.hilited := true;
    color^.backFlag3 := true;
    destination := r;
    r^[35] := Ord4(@r^[36]);
    registered := CallbacksHandle(@r^[35]);
    registered^^.delayed := @Later;
end;
end.
