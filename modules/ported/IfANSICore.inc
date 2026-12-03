{Reconstructed from the v1.0b4d6 IfANSI and IfANSI - CHAT XTRN 42.
 Both installations use this code. Each module supplies its own KEY# 0.}
interface
uses ClassicSDK, BBSHeaders;

type
    ProdUser = packed array[0..$020B] of Char;
    ProdUserPtr = ^ProdUser;
    ProdUserHandle = ^ProdUserPtr;
    ProdUsers = array[1..9999] of ProdUserHandle;
    ProdUsersPtr = ^ProdUsers;
    ProdUsersHandle = ^ProdUsersPtr;

    ProdModule = record
        beforeName: LongInt;
        name: Str31;
    end;
    ProdModulePtr = ^ProdModule;
    ProdModuleHandle = ^ProdModulePtr;
    ProdModules = array[1..9999] of ProdModuleHandle;
    ProdModulesPtr = ^ProdModules;
    ProdModulesHandle = ^ProdModulesPtr;

    {Only the fields this module reads are named. Keep the gaps: using the
     older SDK's whole host record here would read the wrong user and module.
     Offsets are taken from the v1 executable, not guessed from field names.}
    ProdHost = record
        compatibility: LongInt;
        gap04: packed array[4..29] of Char;
        onlineUsers: ProdUsersHandle;
        gap22: packed array[34..41] of Char;
        modules: ProdModulesHandle;
        gap2E: packed array[46..151] of Char;
        message: Integer;
        gap9A: packed array[154..165] of Char;
        moduleID: Integer;
        gapA8: packed array[168..171] of Char;
        activeEntry: Integer;
        gapAE: packed array[174..273] of Char;
        procs: ProcArray;
    end;
    ProdHostPtr = ^ProdHost;

procedure Main(host: ProdHostPtr);

implementation
const
    hostSignature = $0100B002;
    plainKey = 1;
    ansiKey = 2;
    plainEdit = 3;
    ansiEdit = 4;
    useANSIByte = $020B;
var
    savedHost: ProdHostPtr;
    prefsDialog: DialogPtr;
    prefsOpen: Boolean;

{Original $020E. The host calls this after removing the dialog. Keep the
 module pinned until this callback: closing the window is not the same as
 finishing the code that disposes it.}
procedure DisposePrefs(dialog: DialogPtr);
begin
    if dialog = prefsDialog then begin
        prefsOpen := false;
        UnlockModule(savedHost^.procs);
    end;
    DisposeDialog(dialog);
end;

{Original $024C. Closing saves both keywords, including empty strings.
 Report each write separately so a failed first write does not prevent the
 second one. The host removes the dialog and later calls DisposePrefs.}
procedure SaveAndClose(dialog: DialogPtr);
var
    keyword: Str255;
    status: OSErr;
begin
    GetEB(prefsDialog, plainEdit, @keyword, savedHost^.procs);
    status := SetKeyRes(0, plainKey, keyword, savedHost^.procs);
    CheckErr(status, 'SaveIfANSI:1', savedHost^.procs);
    GetEB(prefsDialog, ansiEdit, @keyword, savedHost^.procs);
    status := SetKeyRes(0, ansiKey, keyword, savedHost^.procs);
    CheckErr(status, 'SaveIfANSI:2', savedHost^.procs);
    BBSRmveDlog(dialog, savedHost^.procs);
end;

procedure ShowPreferences(host: ProdHostPtr);
var
    keyword: Str255;
    fontNumber: Integer;
    registered: Boolean;
begin
    if prefsOpen then begin
        {There is one preferences window per module, not one per caller.}
        SelectWindow(prefsDialog);
        exit(ShowPreferences);
    end;
    prefsOpen := true;
    prefsDialog := GetNewDialog(128, nil, Pointer(-1));
    SetWTitle(prefsDialog, host^.modules^^[host^.moduleID]^^.name);
    LockModule(host^.procs);
    {Return control to the BBS while the window is open. A private modal loop
     here would stop other callers from being serviced.}
    registered := BBSDialog(prefsDialog, nil, @SaveAndClose, @DisposePrefs, false, host^.procs);
    GetFNum('Geneva', fontNumber);
    SetDlgFont(fontNumber, 9, host^.procs);
    if GetKeyRes(0, plainKey, @keyword, host^.procs) <> noErr then keyword := '';
    SetEB(prefsDialog, plainEdit, keyword, host^.procs);
    if GetKeyRes(0, ansiKey, @keyword, host^.procs) <> noErr then keyword := '';
    SetEB(prefsDialog, ansiEdit, keyword, host^.procs);
    ShowWindow(prefsDialog);
end;

procedure RouteUser(host: ProdHostPtr);
begin
    {Original $046E. ANSI capability allows a preferred destination; it does
     not guarantee that destination is configured. Try the plain keyword if
     the ANSI link fails. On success the host owns the next module, so leave
     without popping it. Only two failed choices produce the error message.}
    if ord(host^.onlineUsers^^[host^.activeEntry]^^[useANSIByte]) <> 0 then
        if Link(0, ansiKey, host^.procs) = noErr then exit(RouteUser);
    if Link(0, plainKey, host^.procs) = noErr then exit(RouteUser);
    SendANSIString(concat(chr(13), chr(10), chr(10), chr(10),
                          'Sorry, there was an error linking.'), true, host^.procs);
    PopModule(host^.procs);
end;

{Original $032A. The same entry handles both variants. Their KEY# resources
 choose different destinations. Refuse an incompatible host before reading
 any of the version-specific offsets above. Unused messages do nothing.}
procedure Main(host: ProdHostPtr);
begin
    if host^.compatibility = hostSignature then
        case host^.message of
            XInitialize: begin
                prefsOpen := false;
                savedHost := host;
            end;
            XPref: ShowPreferences(host);
            XUserActive: RouteUser(host);
            otherwise
        end;
end;
end.
