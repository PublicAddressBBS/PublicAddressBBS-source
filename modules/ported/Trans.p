unit PATrans;
{PA filename: Transfers}
{PA host: v1.0b4d6}
{Production restoration from the retained Dev source and archived machine code.
Scoped ABI records preserve the later host layout. Directory access, protocol
choices, transfer accounting and disconnect timing follow the Prod executable.
See docs/prod-trans-restoration.md for offsets and validation evidence.}
{Copyright ©1992-1994, Colen Garoutte-Carson}
{All Rights Reserved.}
{This source code may be modified and distributed freely, but only for use with}
{Public Address BBS Software}
interface
uses
  ClassicSDK, BBSHeaders;
  {$I ProdTransTypes.inc}

procedure MAIN(AllGlobals: PTHostPtr);
implementation
{$I ProdTransABI.inc}
const
  CurDirStore = $398;
  SFSaveDisk = $214;
type
  MyFoldersHand =^MyFoldersPtr;
  MyFoldersPtr =^MyFolders;
  MyFolders = array[1..1] of PTFolderHand;
  UserVarsHand =^UserVarsPtr;
  UserVarsPtr =^UserVars;
  {Each caller owns this 544-byte context. Stages resume after the host finishes
   prompting, editing or transferring. The host owns curTransfer and its queue.}
  UserVars = record
    stage: Integer;
    Folders: MyFoldersHand;
    numDirs, DirCount: Integer;
    curDir: PTTransHand;
    MyDesc: DescHand;
    DescText: charsHandle;
    MyProtos: PTProtoHand;
    NumProtos, NumFilesInBatch: Integer;
    myIndex: LongInt;
    curTransfer: PTInfoHand;
    ListMode, SavedStage: Integer;
    NewScan, NewNewScan: LongInt;
    DoLong, AnyNewFiles, AnyNewThisDir: Boolean;
    TheFile: FilesRec;
    TheDesc: DescRec;
    SearchMask: Str255;
    DisconnectAfterDownload: Boolean;
    CountdownSeconds, CountdownTick: LongInt;
  end;
  FileVarsHand =^FileVarsPtr;
  FileVarsPtr =^FileVarsRec;
  {Upload entries own this record through FileRefCon. Moving DescText here
   transfers ownership; clearing the caller's copy prevents a double free.}
  FileVarsRec = record
    theDir: PTTransHand;
    TheDesc: DescRec;
    DescText: charsHandle;
  end;
var
  Long: PTAcceptHand;
  Short: PTAcceptHand;
  Short2: PTAcceptHand;
  Name: PTAcceptHand;
  Name2: PTAcceptHand;
  Date: PTAcceptHand;
  Popularity: PTAcceptHand;
  List: PTAcceptHand;
  Search: PTAcceptHand;
  Download: PTAcceptHand;
  Upload: PTAcceptHand;
  Quit: PTAcceptHand;
  AreaChange: PTAcceptHand;
  Batch: PTAcceptHand;
  DeleteBatch1: PTAcceptHand;
  DeleteBatch2: PTAcceptHand;
  List2: PTAcceptHand;
  Clear: PTAcceptHand;
  Remove: PTAcceptHand;
  FileMask: PTAcceptHand;
  FileMask2: PTAcceptHand;
  Keyword: PTAcceptHand;
  Description: PTAcceptHand;
  New: PTAcceptHand;

function LongintStringCommas(i: longint): str255;
{convert long integer to string with commas}
var
  t, q: str255;
  a: integer;
begin
  NumToString(i, t);
  if length(t) > 3 then
  begin
    q := '';
    for a := length(t) downto 1 do
    begin
      if(((length(t) - a) mod 3) = 0) and(a <> length(t)) then
        if q <> '-' then
          q := concat(',', q);
      q := concat(t[a], q);
    end;
    t := q;
  end;
  LongintStringCommas := t;
end;

function longintString(i: longint): str255;
var
  t: str255;
begin
  NumToString(i, t);
  longintString := t
end;

function intString(i: integer): str255;
var
  t: str255;
begin
  NumToString(i, t);
  intString := t
end;

function space_it(it: string; how_long: integer; inFront, shorten: boolean): str255;
{make sure a string is a certain length, appending spaces if it isn't}
var
  temp: string;
  int: integer;
begin
  temp := it;
  if byte(temp[0]) < how_long then
  begin
    if inFront then
    begin
      if byte(temp[0]) > 0 then
        for int := 1 to byte(temp[0]) do
          temp[int + (how_long - byte(temp[0]))] := temp[int];
      for int := 1 to how_long - byte(temp[0]) do
        temp[int] := ' ';
    end
    else
      for int := (byte(temp[0]) + 1) to how_long do
        temp[int] := ' ';
    temp[0] := chr(how_long);
  end
  else
  if shorten then
    temp[0] := chr(how_long);
  space_it := temp
end;

procedure AddToHandle(theHandle: charsHandle; theString: str255);
var
  theSize: longint;
begin
  theSize := GetHandleSize(handle(theHandle));
  SetHandleSize(handle(theHandle), theSize + length(theString));
  BlockMove(@theString[1], @theHandle^^[theSize], length(theString));
end;

procedure AddCharToHandle(theHandle: charsHandle; theChar: char);
var
  theSize: longint;
begin
  theSize := GetHandleSize(handle(theHandle));
  SetHandleSize(handle(theHandle), Succ(theSize));
  theHandle^^[theSize] := theChar;
end;

{Make a file list item out of description and template}

{Expand the sysop's long/short listing template into a newly owned handle.
 Control-T introduces fields; widths and description wrapping follow the
 original parser. Callers lock the description while this reads its text.
 Keep the historical failure path: CharsPos is undefined if template setup
 fails before initialization, yet the original still performs its final resize.}
function MakeList(AllGlobals: PTHostPtr; Long: boolean; MyDesc: DescRec; DescText: CharsPtr; ScreenWidth: Integer): charsHandle;
const
  BufferSize = 128;
  FileVarTokenChar = chr($14);
  {control - T}
  label 1;
var
  MyChars, TempDesc: charsHandle;
  DoingDescription: boolean;
  tempVar, varLength, widthCount, x: integer;
  DoingToken: boolean;
  TemplateSize, templatePos, CharsPos, BufSize, y: longint;
  Template, tempDescText: charsPtr;
  err: OSErr;
  refNum: integer;
  s: str31;
  TheVar, prefix: str255;
begin
  MyChars := nil;
  with AllGlobals^do
  begin
    if Long then
      s := 'Long File list template'
    else
      s := 'Short File list template';
    err := PTOpenFile(s, AppVRefNum, FilesDir, refNum, 1, procs);
    if err = noErr then
    begin
      err := GetEOF(refNum, TemplateSize);
      if err = NoErr then
      begin
        Template := charsPtr(NewPtr(TemplateSize + 1));
        if Template <> nil then
        begin
          err := SetFPos(refNum, fsFromStart, 0);
          if err = NoErr then
          begin
            err := FSRead(refNum, TemplateSize, ptr(Template));
            if err = noErr then
            begin
              template^[templateSize] := FileVarTokenChar;
              templateSize := templateSize + 1;
              BufSize := TemplateSize;
              MyChars := charsHandle(NewHandle(TemplateSize));
              if MyChars <> nil then
              begin
                Prefix := '';
                CharsPos := 0;
                DoingDescription := false;
                templatePos := 0;
                varLength := 0;
                DoingToken := false;
                tempVar := 0;
                theVar := '';
                while(templatePos < TemplateSize) do
                begin
                  if DoingToken then
                  begin
                    case Template^[TemplatePos] of
                      'F', 'f':
                        theVar := MyDesc.fileName;
                      'K':
                        begin
                          y := MyDesc.SizeInBytes div 1024;
                          if y < 1 then
                            y := 1;
                          theVar := LongintStringCommas(y);
                        end;
                      'k':
                        theVar := LongintStringCommas(MyDesc.SizeInBytes);
                      'Y', 'y':
                        theVar := MyDesc.Keywords;
                      'D', 'd':
                        DoingDescription := true;
                      'W', 'w':
                        if(MyDesc.ULByWhoNum > 0) and(MyDesc.ULByWhoNum < totalUsers) then
                          theVar := concat(shortUserList^^[MyDesc.ULByWhoNum].handle, ' #', longintString(MyDesc.ULByWhoNum))
                        else
                          theVar := '>>UNKNOWN<<';
                      'L', 'l':
                        IUDateString(MyDesc.LastDL, shortDate, theVar);
                      'U', 'u':
                        IUDateString(MyDesc.uploadDate, shortDate, theVar);
                      'C', 'c':
                        theVar := intString(MyDesc.DownloadCount);
                      '0'..'9':
                        tempVar := (tempVar * 10) + (byte(Template^[TemplatePos]) - 48);
                      otherwise
                        begin
                          if DoingDescription then
                          begin
                            DoingDescription := false;
                            if myDesc.Desclength > 0 then
                            begin
                              if BufSize < CharsPos + myDesc.Desclength then
                              begin
                                BufSize := BufSize + BufferSize + myDesc.Desclength;
                                SetHandleSize(handle(MyChars), BufSize);
                              end;
                              tempDescText := PTWordWrap(DescText, myDesc.Desclength, ScreenWidth, procs);
                              if tempDescText <> nil then
                              begin
                                y := GetPtrSize(ptr(tempDescText));
                                if y > 0 then
                                begin
                                  for x := 0 to y - 1 do
                                    MyChars^^[CharsPos + x] := tempDescText^[x];
                                  CharsPos := CharsPos + y;
                                end;
                                disposPtr(ptr(tempDescText));
                              end;
                            end;
                          end
                          else
                          begin
                            if tempVar <> 0 then
                              theVar := space_it(theVar, tempVar, false, true);
                            if BufSize < CharsPos + length(theVar) then
                            begin
                              BufSize := BufSize + BufferSize + length(theVar);
                              SetHandleSize(handle(MyChars), BufSize);
                            end;
                            if length(theVar) > 0 then
                            begin
                              for x := 1 to length(theVar) do
                                MyChars^^[CharsPos + x - 1] := theVar[x];
                              CharsPos := CharsPos + length(theVar);
                            end;
                          end;
                          DoingToken := false;
                          theVar := '';
                          tempVar := 0;
                          Prefix := '';
                          goto 1;
                        end;
                    end;
                  end
                  else
                  begin
                    1:
                    if Template^[TemplatePos] = FileVarTokenChar then
                      DoingToken := true
                    else
                    begin
                      if Template^[TemplatePos] in[CR, LF] then
                        Prefix := ''
                      else
                      if length(Prefix) < 255 then
                        Prefix := concat(Prefix, Template^[TemplatePos]);
                      if BufSize = CharsPos then
                      begin
                        BufSize := BufSize + BufferSize;
                        SetHandleSize(handle(MyChars), BufSize);
                      end;
                      MyChars^^[CharsPos] := Template^[TemplatePos];
                      CharsPos := CharsPos + 1;
                    end;
                  end;
                  templatePos := templatePos + 1;
                end;
              end;
            end;
          end;
          disposPtr(ptr(Template));
        end;
      end;
      CloseFile(refNum, procs);
    end;
  end;
  SetHandleSize(handle(MyChars), CharsPos);
  MakeList := MyChars;
end;

function MoveTheCat(VRefNum: integer; sourceDirID, destinationDirID: longint; fname: Str255): OSErr;
var
  pb: CMovePBRec;
  s: str255;
begin
  s := fname;
  with pb do
  begin
    ioNamePtr := @s;
    ioVRefNum := VRefNum;
    ioNewName := nil;
    ioNewDirID := destinationDirID;
    ioDirID := sourceDirID;
  end;
  MoveTheCat := PBCatMove(@pb, false);
end;

function WithinString(it: char; ref: string): boolean;
var
  tmp: boolean;
  count: integer;
begin
  tmp := false;
  if length(ref) > 0 then
  begin
    count := 0;
    repeat
      begin
        count := count + 1;
        tmp := it = ref[count];
      end
    until(tmp) or(count = length(ref));
  end;
  WithinString := tmp;
end;

{Given a decimal from the SANE Num2Str, this procedure will remove all extrenuous decimal places}

function PurgeZeros(source: string): string;
var
  a: string;
  x: integer;
begin
  a := source;
  x := length(source);
  if x > 0 then
  begin
    while(a[length(a)] = '0') and(length(a) > 1) do
      a[0] := chr(byte(a[0]) - 1);
    if a[length(a)] = '.' then
      a[0] := chr(byte(a[0]) - 1);
  end;
  PurgeZeros := a;
end;

function BytesInBatch(theBatch: PTInfoHand): longint;
var
  x: integer;
  l: longint;
begin
  l := 0;
  x := 1;
  while x <= theBatch^^.NumFiles do
  begin
    l := l + theBatch^^.Files[x].FileSize;
    x := x + 1;
  end;
  BytesInBatch := l;
end;

{Each prompt owns fresh accepts; ClearPrompt will dispose them. Static choices
elsewhere stay locked, as in the original. Protocol duplicates select the last.}

procedure PTProtocolPrompt(AllGlobals: PTHostPtr; includeBatch, includeZero: Boolean; crs: Integer);
var
  x, n: Integer;
  h: PTAcceptHand;
  caller: PTUserPtr;
  s: Str255;
  p: Ptr;
begin
  caller := AllGlobals^.OnlineUsers^^[AllGlobals^.ActiveEntry]^;
  with AllGlobals^, caller^, UserVarsHand(ModulePrivates^^[ModuleID])^^do
  begin
    DoCR(crs, procs);
    ClearPrompt(procs);
    with myPrompt do
    begin
      s := Concat(ANSIToken, '4', ANSIToken, 'BProtocol ', ANSIToken, 'P(', ANSIToken, '4', ANSIToken,
        'B?', ANSIToken, 'P=', ANSIToken, '4', ANSIToken, 'BList', ANSIToken, 'P) : ');
      PTCopyString(@s, Ptr(LongInt(caller) + 908), 255);
      PromptLength := 1;
      s := '?Q';
      if includeBatch then
        s := Concat(s, 'B');
      if includeZero then
        s := Concat(s, '0');
      PTCopyString(@s, Ptr(LongInt(caller) + 1166), 255);
      if includeZero then
      begin
        PTAllowTail(caller, 5, - 104);
        PTAllowTail(caller, 6, 4);
        PTAllowTail(caller, 7, 41)
      end;
      if not includeBatch then
      begin
        p := Ptr(LongInt(caller) + 1169);
        p^ := - 104
      end;
      SetPromptType(AutoAccept, procs);
      Capitalize := Chr(1);
      n := 2;
      if includeBatch then
        n := 3;
      numAuto := NumProtos + n;
      autoAccepts[1] := PTAcceptHand(NewHandle(514));
      BlockMove(Ptr(Quit^), Ptr(autoAccepts[1]^), 514);
      autoAccepts[2] := PTAcceptHand(NewHandle(514));
      BlockMove(Ptr(List2^), Ptr(autoAccepts[2]^), 514);
      if includeBatch then
      begin
        autoAccepts[3] := PTAcceptHand(NewHandle(514));
        BlockMove(Ptr(Batch^), Ptr(autoAccepts[3]^), 514)
      end;
      for x := 1 to NumProtos do
      begin
        s := Concat(AllowChars, MyProtos^^[x].selector);
        PTCopyString(@s, Ptr(LongInt(caller) + 1166), 255);
        h := PTAcceptHand(NewHandle(514));
        autoAccepts[x + n] := h;
        h^^.TheChar := Ord(MyProtos^^[x].selector);
        PTCopyString(Ptr(LongInt(MyProtos^) + (x - 1) * 264), Ptr(LongInt(h^) + 2), 255);
        s := MyProtos^^[x].selector;
        PTCopyString(@s, Ptr(LongInt(h^) + 258), 255);
      end;
    end;
    PromptUser(procs);
  end;
end;

function PTWhichProto(key: Char; count: Integer; items: PTProtoHand): Integer;
var
  x, found: Integer;
begin
  found := 0;
  for x := 1 to count do
    if items^^[x].selector = key then
      found := x;
  PTWhichProto := found;
end;

{Stages 1-31 select an accessible directory and prepare individual transfers.
 The caller pointer is captured once: host callbacks may select another caller
 before this event finishes, but local updates still belong to this caller.}
procedure HandleFileSelection(AllGlobals: PTHostPtr);
var
  caller: PTUserPtr;
  Security: SecLevHand;
  TempPtr: CharsPtr;
  tempHand: charsHandle;
  dummy: boolean;
  x: integer;
  s: DecStr;
  err: OSErr;
  l: longint;
  MyFolder: PTFolderHand;
  mySFReply: SFReply;
  myPt: point;
  TL: SFTypeList;
  f: decform;
begin
  caller := AllGlobals^.OnlineUsers^^[AllGlobals^.ActiveEntry]^;
  with AllGlobals^, caller^, UserVarsHand(ModulePrivates^^[ModuleID])^^do
    case stage of
      1:
        begin
          SetHandleSize(handle(Folders), 0);
          numDirs := 0;
          MyFolder := FolderInfoList;
          while PTFindFolderInfoByType('FILE', MyFolder, procs) do
          begin
            if MyFolder^^.AccessSL <= theUser.seclev then
              if(MyFolder^^.AccessFlag = 0) or(theUser.flags[MyFolder^^.AccessFlag]) then
                if PTTransHand(MyFolder^^.FolderVars)^^.MinAge <= PTage(theUser.born, procs) then
                begin
                  numDirs := numDirs + 1;
                  SetHandleSize(handle(Folders), sizeOf(PTFolderHand) * numDirs);
                  Folders^^[numDirs] := MyFolder;
                end;
            MyFolder := MyFolder^^.NextFolder;
          end;
          if numDirs = 0 then
          begin
            SendANSIString(concat(CR, LF, LF, 'Sorry, no transfer dirs available...', CR, LF), true, procs);
            popModule(procs);
          end
          else
          begin
            doCR(2, procs);
            DirCount := 1;
            PTStartRepeating(procs);
            stage := 2;
          end;
        end;
      2:
        begin
          if PTAborted(caller) then
            stage := 3
          else
          begin
            sendANSIString(concat(intString(DirCount), '. ', Folders^^[DirCount]^^.Folder.FolderName,
              CR, LF), true, procs);
            DirCount := DirCount + 1;
            if DirCount > numDirs then
            begin
              popAction(procs);
              stage := 3;
            end;
          end;
        end;
      3:
        begin
          PTInputNumber(concat('Select transfer directory [', ANSIToken, '3', ANSIToken, 'BL', ANSIToken,
            'P)', ANSIToken, '3ist', ANSIToken, 'P/', ANSIToken, '3', ANSIToken, 'BQ', ANSIToken, 'P)',
            ANSIToken, '3uit', ANSIToken, 'P] : '), 'QL', 1, NumDirs, false, true, procs);
          stage := 4;
        end;
      4:
        begin
          if myPrompt.curPrompt = 'L' then
            stage := 1
          else
          if(myPrompt.curPrompt = '') or(myPrompt.curPrompt = 'Q') then
            stage := 2000
          else
          begin
            StringToNum(myPrompt.curPrompt, l);
            curDir := PTTransHand(Folders^^[loWord(l)]^^.FolderVars);
            stage := 6;
          end;
        end;
      6:
        begin
          SendANSIString(concat(CR, LF, LF, ansitoken, '4', ansitoken, 'BDirectory : ', ansitoken, 'P',
            curDir^^.MyFolderInfo^^.Folder.Foldername, CR, LF), true, procs);
          ClearPrompt(procs);
          with myprompt do
          begin
            Promptline := concat(ansitoken, 'PTransfer directory command [', ansitoken, '3?', ansitoken,
              'P=', ansitoken, '3Help', ansitoken, 'P] : ');
            PromptLength := 1;
            SetPromptType(AutoAccept, procs);
            Capitalize := Chr(1);
            LockAutos := Chr(1);
            PTPreserve(Ptr(caller));
            AllowChars := 'LRDUBQAC?SN';
            numAuto := 10;
            autoAccepts[1] := List;
            autoAccepts[2] := Search;
            autoAccepts[3] := Download;
            autoAccepts[4] := Upload;
            autoAccepts[5] := Quit;
            autoAccepts[6] := AreaChange;
            autoAccepts[7] := Batch;
            autoAccepts[8] := Clear;
            autoAccepts[9] := Remove;
            autoAccepts[10] := New;
          end;
          promptUser(procs);
          stage := 7;
        end;
      7:
        begin
          if myPrompt.curPrompt = '' then
            stage := 6
          else
          if myPrompt.curPrompt = 'A' then
            stage := 1
          else
          if myPrompt.curPrompt = 'C' then
            stage := 29
          else
          if myPrompt.curPrompt = '?' then
            stage := 8
          else
          if myPrompt.curPrompt = 'D' then
          begin
            if LocalLogon <> Chr(0) then
            begin
              SendANSIString(concat(CR, LF, LF, ANSIToken, '2Can''t download locally...', ANSIToken, 'P'),
                true, procs);
              stage := 6;
            end
            else
              stage := 10;
          end
          else
          if myPrompt.curPrompt = 'U' then
            stage := 17
          else
          if myPrompt.curPrompt = 'R' then
            stage := 31
          else
          if myPrompt.curPrompt = 'N' then
            stage := 52
          else
          if myPrompt.curPrompt = 'B' then
            stage := 54
          else
          if myPrompt.curPrompt = 'S' then
            stage := 41
          else
          if myPrompt.curPrompt = 'L' then
          begin
            savedStage := 40;
            stage := 36;
          end
          else
            stage := 2000;
        end;
      8:
        begin
          DoCR(2, procs);
          if theUser.useANSI then
          begin
            if FileExists('Transfer Help ANSI', AppVRefNum, filesDir, procs) then
              ListTextFile('Transfer Help ANSI', AppVRefNum, filesDir, false, procs)
            else
              ListTextFile('Transfer Help ASCII', AppVRefNum, filesDir, false, procs);
          end
          else
            ListTextFile('Transfer Help ASCII', AppVRefNum, filesDir, false, procs);
          stage := 6;
        end;
      10:
        begin
          if(curDir^^.DownloadSL <= theUser.seclev) and((curDir^^.DownloadFlag = 0) or(theUser.flags[curDir^^.DownloadFlag])) then
          begin
            dummy := true;
            if curDir^^.FreeDownloads = false then
            begin
              Security := GetSecurity(theUser.secLev, procs);
              if Security <> nil then
              begin
                if Security^^.enforceDailyDownloadLimit then
                  if theUser.todDownloads >= Security^^.dailyDownloadLimit then
                  begin
                    SendANSIString(concat(CR, LF, LF, ANSIToken, 'P', ANSIToken, '2Sorry, you have downloaded too many files today.',
                      ANSIToken, 'P'), true, procs);
                    dummy := false;
                  end;
                if Security^^.enforceTransferRatio then
                  if theUser.totDownloads >= theUser.totUploads * Security^^.transferRatio then
                  begin
                    f.style := FixedDecimal;
                    f.digits := 5;
                    Num2Str(f, Security^^.transferRatio, s);
                    s := PurgeZeros(s);
                    SendANSIString(concat(CR, LF, LF, ANSIToken, 'P', ANSIToken, '2Sorry, you must maintain a transfer ratio of 1 upload per ',
                      s, ' download(s).', ANSIToken, 'P'), true, procs);
                    dummy := false;
                  end;
                if Security^^.enforceDailyDownloadKLimit then
                  if theUser.todKDownloaded >= Security^^.dailyDownloadKLimit then
                  begin
                    SendANSIString(concat(CR, LF, LF, ANSIToken, 'P', ANSIToken, '2Sorry, you have downloaded too many K in files today.',
                      ANSIToken, 'P'), true, procs);
                    dummy := false;
                  end;
                if Security^^.enforceTransferKRatio then
                  if theUser.KDownloaded >= theUser.totUploads * Security^^.transferKRatio then
                  begin
                    f.style := FixedDecimal;
                    f.digits := 8;
                    Num2Str(f, Security^^.transferKRatio, s);
                    s := PurgeZeros(s);
                    SendANSIString(concat(CR, LF, LF, ANSIToken, 'P', ANSIToken, '2Sorry, you must maintain a transfer ratio of 1K uploaded per ',
                      s, 'K downloaded.', ANSIToken, 'P'), true, procs);
                    dummy := false;
                  end;
                releaseResource(handle(Security));
              end;
            end;
            if dummy = true then
            begin
              myIndex := 0;
              doCR(1, procs);
              InputBGColorString(concat(ANSIToken, 'PFileMask: ', ANSIToken, 'B'), '', 31, DontWrap, false,
                false, false, true, true, chr(0), 5, procs);
              stage := 11;
            end
            else
              stage := 6;
          end
          else
          begin
            SendANSIString(concat(CR, LF, 'Sorry, you cannot download from this directory.', CR, LF),
              true, procs);
            stage := 6;
          end;
        end;
      11:
        begin
          if myPrompt.curPrompt = '' then
            stage := 6
          else
          begin
            PTCopyString(@myPrompt.curPrompt, @SearchMask, 255);
            doCR(2, procs);
            stage := 12;
          end;
        end;
      12:
        begin
          MyDesc := PTLoadNextDescByFileMask(curDir, ByName, myIndex, SearchMask, false, procs);
          if MyDesc = nil then
            stage := 6
          else
          if MyDesc^^.Validated or theUser.SysOp then
          begin
            HLock(handle(MyDesc));
            tempHand := MakeList(AllGlobals, true, MyDesc^^, charsPtr(Ord4(MyDesc^) + sizeOf(DescRec)),
              theUser.scrnWidth - 1);
            HUnLock(handle(MyDesc));
            if tempHand <> nil then
            begin
              HLock(handle(tempHand));
              PTSendListing(caller, tempHand, procs);
              HUnLock(handle(tempHand));
              disposHandle(handle(tempHand));
            end;
            dummy := true;
            Security := GetSecurity(theUser.secLev, procs);
            if Security <> nil then
            begin
              if Security^^.enforceDailyDownloadKLimit then
                if theUser.todKDownloaded + (BytesInBatch(BatchDownloadProtoInfoHand) div 1024) >= Security^^.dailyDownloadKLimit then
                begin
                  SendANSIString(concat(CR, LF, ANSIToken, 'P', ANSIToken, '2Sorry, this file would exceed your download K limit.',
                    ANSIToken, 'P', CR, LF, LF), true, procs);
                  dummy := false;
                  stage := 12;
                end;
              if Security^^.enforceTransferKRatio then
                if theUser.KDownloaded + (BytesInBatch(BatchDownloadProtoInfoHand) div 1024) >= theUser.totUploads * Security^^.transferKRatio then
                begin
                  f.style := FixedDecimal;
                  f.digits := 8;
                  Num2Str(f, Security^^.transferKRatio, s);
                  s := PurgeZeros(s);
                  SendANSIString(concat(CR, LF, ANSIToken, 'P', ANSIToken, '2Sorry, must keep a ratio of 1K uploaded per ',
                    s, 'K downloaded.', ANSIToken, 'P', CR, LF, LF), true, procs);
                  dummy := false;
                  stage := 12;
                end;
              releaseResource(handle(Security));
            end;
            if dummy then
            begin
              MyProtos := PTGetProtos(false, false, NumProtos, procs);
              stage := 14;
            end;
          end;
        end;
      13:
        begin
          SendANSIString(concat(CR, LF, LF, 'Q: Quit transfer', CR, LF, '0: Don''t transfer this file'),
            true, procs);
          if NumProtos > 0 then
            for x := 1 to numprotos do
              SendANSIString(concat(CR, LF, MyProtos^^[x].selector, ': ', MyProtos^^[x].Name), true, procs);
          SendANSIString(concat(CR, LF, 'B: Add to batch queue', CR, LF), true, procs);
          stage := 14;
        end;
      14:
        begin
          PTProtocolPrompt(AllGlobals, true, true, 1);
          stage := 15
        end;
      15:
        begin
          if(myPrompt.curPrompt = 'Q') then
          begin
            disposHandle(handle(MyDesc));
            MyDesc := nil;
            disposHandle(handle(MyProtos));
            MyProtos := nil;
            numProtos := 0;
            stage := 6;
          end
          else
          if(myPrompt.curPrompt = '') then
            stage := 14
          else
          if(myPrompt.curPrompt = '0') then
          begin
            disposHandle(handle(MyDesc));
            MyDesc := nil;
            disposHandle(handle(MyProtos));
            MyProtos := nil;
            numProtos := 0;
            doCR(2, procs);
            stage := 12;
          end
          else
          if(myPrompt.curPrompt = '?') then
            stage := 13
          else
          if(myPrompt.curPrompt = 'B') then
            stage := 16
          else
          begin
            l := PTWhichProto(myPrompt.curPrompt[1], NumProtos, MyProtos);
            if l = 0 then
              stage := 14
            else
            begin
              PTCopyString(@MyDesc^^.fileName, @TheFile.fileName, 31);
              TheFile.TheDir := MyDesc^^.theDir;
              err := GetDrive(@TheFile.TheDir.VolumeName, TheFile.TheDir.VRefNum, false, procs);
              TheFIle.FileSize := MyDesc^^.SizeInBytes;
              TheFile.UseMacBinary := curDir^^.IgnorMacBinary = false;
              TheFile.fileRefCon := longint(curDir);
              PTAddFileToQue(TheFile, DownloadProtoInfoHand, false, procs);
              curTransfer := DownloadProtoInfoHand;
              EnterTransfer(false, false, MyProtos^^[l].ProtoID, MyProtos^^[l].SubProtoID, procs);
              disposHandle(handle(MyProtos));
              MyProtos := nil;
              numProtos := 0;
              disposHandle(handle(MyDesc));
              MyDesc := nil;
              DisconnectAfterDownload := false;
              stage := 500;
            end;
          end;
        end;
      16:
        {Add file to download batch}
        begin
          PTCopyString(@MyDesc^^.fileName, @TheFile.fileName, 31);
          TheFile.TheDir := MyDesc^^.theDir;
          err := GetDrive(@TheFile.TheDir.VolumeName, TheFile.TheDir.VRefNum, false, procs);
          TheFIle.FileSize := MyDesc^^.SizeInBytes;
          TheFile.UseMacBinary := curDir^^.IgnorMacBinary = false;
          TheFile.fileRefCon := longint(curDir);
          PTAddFileToQue(TheFile, BatchDownloadProtoInfoHand, false, procs);
          disposHandle(handle(MyProtos));
          MyProtos := nil;
          numProtos := 0;
          disposHandle(handle(MyDesc));
          MyDesc := nil;
          SendANSIString(concat(CR, LF, LF, 'File added to download batch queue...', CR, LF, LF), true,
            procs);
          stage := 12;
        end;
      17:
        begin
          if(curDir^^.UploadSL <= theUser.seclev) and((curDir^^.UploadFlag = 0) or(theUser.flags[curDir^^.UploadFlag])) then
          begin
            doCR(2, procs);
            if theUser.useANSI then
            begin
              if FileExists('Upload ANSI', AppVRefNum, filesDir, procs) then
                ListTextFile('Upload ANSI', AppVRefNum, filesDir, false, procs)
              else
                ListTextFile('Upload ASCII', AppVRefNum, filesDir, false, procs);
            end
            else
              ListTextFile('Upload ASCII', AppVRefNum, filesDir, false, procs);
            stage := 18;
          end
          else
          begin
            SendANSIString(concat(CR, LF, ANSIToken, '2Sorry, you cannot upload to this directory.', ANSIToken,
              'P', CR, LF), true, procs);
            stage := 6;
          end;
        end;
      18:
        begin
          doCR(1, procs);
          InputBGColorString(concat(ANSIToken, 'PFileName: ', ANSIToken, 'B'), '', curDir^^.FileNameLength,
            DontWrap, false, false, false, true, true, chr(0), 5, procs);
          stage := 19;
        end;
      19:
        begin
          if myPrompt.curPrompt = '' then
            stage := 6
          else
          if WithinString('/', myprompt.curPrompt) then
          begin
            SendANSIString(concat(CR, LF, LF, ANSIToken, '2Illegal character in file name!', ANSIToken,
              'P', CR, LF), true, procs);
            stage := 6;
          end
          else
          if WithinString(':', myprompt.curPrompt) then
          begin
            SendANSIString(concat(CR, LF, LF, ANSIToken, '2Illegal character in file name!', ANSIToken,
              'P', CR, LF), true, procs);
            stage := 6;
          end
          else
          begin
            myIndex := 0;
            MyDesc := PTLoadNextDescByFileMask(curDir, ByName, myIndex, myPrompt.curPrompt, true, procs);
            if MyDesc <> nil then
            begin
              disposhandle(handle(MyDesc));
              MyDesc := nil;
              SendANSIString(concat(CR, LF, LF, '"', myPrompt.curPrompt, '" - ', ANSIToken, '2file already exists!',
                ANSIToken, 'P', CR, LF), true, procs);
              stage := 6;
            end
            else
            begin
              PTCopyString(@myPrompt.curPrompt, @TheFile.FileName, 31);
              PTCopyString(@myPrompt.curPrompt, @TheDesc.FileName, 31);
              stage := 20;
            end;
          end;
        end;
      20:
        begin
          SendANSIString(concat(CR, LF, LF, 'Describe this file...  Abort to import StuffIt or Compact Pro description.'),
            true, procs);
          EnterEditor(procs);
          stage := 21;
        end;
      {Take ownership of the editor result. An empty description deliberately
       reaches SaveNewDesc: the host extracts StuffIt/Compact Pro comments.}
      21:
        begin
          DescText := editorText;
          theDesc.DescLength := editorTextLength;
          editorText := nil;
          editorTextLength := 0;
          SendANSIString(concat(CR, LF, LF, 'Enter any number of keywords separated by spaces.'), true,
            procs);
          InputBGColorString(concat(ANSIToken, 'P: ', ANSIToken, 'B'), '', 45, DontWrap, false, false,
            false, true, true, chr(0), 5, procs);
          stage := 22;
        end;
      22:
        begin
          if length(myPrompt.curPrompt) > 45 then
            myPrompt.curPrompt[0] := chr(45);
          PTCopyString(@myPrompt.curPrompt, @TheDesc.keywords, 45);
          theDesc.Validated := not curDir^^.RequireValidation;
          theDesc.ULByWhoNum := theUser.UserNumber;
          theDesc.DownloadCount := 0;
          theDesc.theDir := curDir^^.theDir;
          GetDateTime(theDesc.LastDL);
          theDesc.uploadDate := theDesc.LastDL;
          theDesc.sizeInBytes := 999999;
          SendANSIString(concat(CR, LF, LF, 'Short listing - ', CR, LF), true, procs);
          HLock(handle(DescText));
          tempHand := MakeList(AllGlobals, false, theDesc, charsPtr(DescText^), theUser.scrnWidth - 1);
          HUnLock(handle(DescText));
          if tempHand <> nil then
          begin
            HLock(handle(tempHand));
            PTSendListing(caller, tempHand, procs);
            HUnLock(handle(tempHand));
            disposHandle(handle(tempHand));
          end;
          SendANSIString(concat(ANSIToken, 'P', CR, LF, 'Long listing - ', CR, LF), true, procs);
          HLock(handle(DescText));
          tempHand := MakeList(AllGlobals, true, theDesc, charsPtr(DescText^), theUser.scrnWidth - 1);
          HUnLock(handle(DescText));
          if tempHand <> nil then
          begin
            HLock(handle(tempHand));
            PTSendListing(caller, tempHand, procs);
            HUnLock(handle(tempHand));
            disposHandle(handle(tempHand));
          end;
          YesOrNo(concat(ANSIToken, 'P', ansitoken, '3Is this OK ', ansitoken, 'P[', ansitoken, '3', ansitoken,
            'BY', ansitoken, 'P/', ansitoken, '3', ansitoken, 'Bn', ansitoken, 'P]? '), true, procs);
          stage := 23;
        end;
      23:
        begin
          if myPrompt.curPrompt = 'N' then
          begin
            disposHandle(handle(DescText));
            DescText := nil;
            stage := 6;
          end
          else
            stage := 24;
        end;
      24:
        begin
          dummy := true;
          doCR(1, procs);
          if LocalLogon <> Chr(0) then
          begin
            myPt.h := 80;
            myPt.v := 55;
            SFGetFile(myPt, '', nil, - 1, @TL[0], nil, mySFReply);
            if mySFReply.good then
            begin
              TheDesc.theDir := curDir^^.theDir;
              PTCopyString(@mySFReply.FName, @theDesc.fileName, 31);
              if(PtrToLong(CurDirStore)^<> curDir^^.theDir.DirID) or(- (PtrToInt(SFSaveDisk)^) <> curDir^^.theDir.VRefNum) then
                {If it's not a file in the transfer directory itself}
                begin
                  if - (PtrToInt(SFSaveDisk)^) <> curDir^^.theDir.VRefNum then
                    {If it's not on this volume}
                    begin
                      case PTStorageAlert(AllGlobals, 135) of
                        2:
                          begin
                            TheDesc.theDir.VRefNum := - (PtrToInt(SFSaveDisk)^);
                            TheDesc.theDir.DirID := PtrToLong(CurDirStore)^;
                            err := GetDrive(@TheDesc.theDir.VolumeName, TheDesc.theDir.VRefNum, true,
                              procs);
                          end;
                        1:
                          begin
                            dummy := DuplicateFile(mySFReply.FName, - (PtrToInt(SFSaveDisk)^), PtrToLong(CurDirStore)^,
                              theDesc.fileName, curDir^^.theDir.VRefNum, curDir^^.theDir.DirID, procs) = noErr;
                            if dummy then
                              if PTStorageAlert(AllGlobals, 133) = 1 then
                                DeleteFile(mySFReply.FName, - (PtrToInt(SFSaveDisk)^), PtrToLong(CurDirStore)^,
                                  procs);
                          end;
                        otherwise
                      end;
                    end
                  else
                    case PTStorageAlert(AllGlobals, 134) of
                      1:
                        begin
                          err := MoveTheCat(- (PtrToInt(SFSaveDisk)^), PtrToLong(CurDirStore)^, curDir^^.theDir.DirID,
                            mySFReply.FName);
                          CheckErr(err, 'MoveFile', procs);
                          PTCopyString(@mySFReply.FName, @theDesc.fileName, 31);
                        end;
                      2:
                        begin
                          TheDesc.theDir.VRefNum := - (PtrToInt(SFSaveDisk)^);
                          TheDesc.theDir.DirID := PtrToLong(CurDirStore)^;
                          err := GetDrive(@TheDesc.theDir.VolumeName, TheDesc.theDir.VRefNum, true, procs);
                          PTCopyString(@mySFReply.FName, @theDesc.fileName, 31);
                        end;
                      4:
                        dummy := DuplicateFile(mySFReply.FName, - (PtrToInt(SFSaveDisk)^), PtrToLong(CurDirStore)^,
                          theDesc.fileName, curDir^^.theDir.VRefNum, curDir^^.theDir.DirID, procs) = noErr;
                    end;
                end;
              if dummy then
              begin
                if DescText <> nil then
                begin
                  HLock(handle(DescText));
                  tempPtr := DescText^;
                end
                else
                  tempPtr := nil;
                if not PTSaveNewDesc(curDir, TheDesc, tempPtr, theDesc.DescLength, procs) then
                  LogErrorString('Unable to save description!', 'SaveNewDesc', procs);
                if DescText <> nil then
                  HUnLock(handle(DescText));
                SystemPrefs^^.upldsToday := SystemPrefs^^.upldsToday + 1;
                theUser.todUploads := theUser.todUploads + 1;
                theUser.totUploads := theUser.totUploads + 1;
                theUser.todKUploaded := theUser.todKUploaded + (theDesc.SizeInBytes div 1024);
                theUser.kUploaded := theUser.kUploaded + (theDesc.SizeInBytes div 1024);
                Security := GetSecurity(theUser.SecLev, procs);
                if Security <> nil then
                begin
                  if Security^^.enforceTransferCreditSystem then
                    GiveCredits(Security^^.CreditsPerKUpload * (theDesc.SizeInBytes div 1024), theUser.UserNumber,
                      procs);
                  releaseResource(handle(Security));
                end;
              end
              else
                SysBeep(1);
            end;
            disposHandle(handle(DescText));
            DescText := nil;
            stage := 6;
          end
          else
          begin
            MyProtos := PTGetProtos(true, false, NumProtos, procs);
            stage := 26;
          end;
        end;
      25:
        begin
          SendANSIString(concat(CR, LF, LF, 'Q: Quit transfer'), true, procs);
          if NumProtos > 0 then
            for x := 1 to numprotos do
              SendANSIString(concat(CR, LF, MyProtos^^[x].selector, ': ', MyProtos^^[x].Name), true, procs);
          SendANSIString(concat(CR, LF, 'B: Add to batch queue'), true, procs);
          stage := 26;
        end;
      26:
        begin
          PTProtocolPrompt(AllGlobals, true, false, 2);
          stage := 27
        end;
      27:
        begin
          if(myPrompt.curPrompt = 'Q') then
          begin
            disposHandle(handle(DescText));
            DescText := nil;
            disposHandle(handle(MyProtos));
            MyProtos := nil;
            numProtos := 0;
            stage := 6;
          end
          else
          if(myPrompt.curPrompt = '') then
            stage := 26
          else
          if(myPrompt.curPrompt = '?') then
            stage := 25
          else
          if(myPrompt.curPrompt = 'B') then
            stage := 28
          else
          begin
            l := PTWhichProto(myPrompt.curPrompt[1], NumProtos, MyProtos);
            if l = 0 then
              stage := 26
            else
            begin
              PTCopyString(@TheDesc.fileName, @TheFile.fileName, 31);
              TheFile.TheDir := curDir^^.theDir;
              TheDesc.TheDir := curDir^^.theDir;
              TheFIle.FileSize := 0;
              TheFile.UseMacBinary := curDir^^.IgnorMacBinary = false;
              TheFile.UseMacBinaryName := curDir^^.UseMacBNameInUploadDesc;
              handle(TheFile.fileRefCon) := NewHandleClear(sizeOf(FileVarsRec));
              FileVarsHand(TheFile.fileRefCon)^^.theDir := curDir;
              FileVarsHand(TheFile.fileRefCon)^^.TheDesc := theDesc;
              FileVarsHand(TheFile.fileRefCon)^^.DescText := DescText;
              DescText := nil;
              PTAddFileToQue(TheFile, UploadProtoInfoHand, false, procs);
              curTransfer := UploadProtoInfoHand;
              EnterTransfer(true, false, MyProtos^^[l].ProtoID, MyProtos^^[l].SubProtoID, procs);
              disposHandle(handle(MyProtos));
              MyProtos := nil;
              numProtos := 0;
              stage := 600;
            end;
          end;
        end;
      28:
        {Add file to upload batch}
        begin
          PTCopyString(@TheDesc.fileName, @TheFile.fileName, 31);
          TheFile.TheDir := curDir^^.theDir;
          TheDesc.TheDir := curDir^^.theDir;
          TheFIle.FileSize := 0;
          TheFile.UseMacBinary := curDir^^.IgnorMacBinary = false;
          TheFile.UseMacBinaryName := curDir^^.UseMacBNameInUploadDesc;
          handle(TheFile.fileRefCon) := NewHandleClear(sizeOf(FileVarsRec));
          FileVarsHand(TheFile.fileRefCon)^^.theDir := curDir;
          FileVarsHand(TheFile.fileRefCon)^^.TheDesc := theDesc;
          FileVarsHand(TheFile.fileRefCon)^^.DescText := DescText;
          DescText := nil;
          PTAddFileToQue(TheFile, BatchUploadProtoInfoHand, false, procs);
          disposHandle(handle(MyProtos));
          MyProtos := nil;
          numProtos := 0;
          SendANSIString(concat(CR, LF, LF, 'File added to upload batch queue...'), true, procs);
          stage := 6;
        end;
      29:
        begin
          pushPrompt(procs);
          ClearPrompt(procs);
          with myprompt do
          begin
            AllowChars := 'UD';
            PTAllowTail(caller, 3, - 104);
            SetPromptType(AutoAccept, procs);
            PTPreserve(Ptr(caller));
            Capitalize := Chr(1);
            LockAutos := Chr(1);
            numAuto := 4;
            autoAccepts[1] := Download;
            autoAccepts[2] := Upload;
            autoAccepts[3] := DeleteBatch1;
            autoAccepts[4] := DeleteBatch2;
          end;
          promptUser(procs);
          myPrompt.Promptline := concat(ansitoken, 'PTransfer directory command [', ansitoken, '3?', ansitoken,
            'P=', ansitoken, '3Help', ansitoken, 'P] : ', Clear^^.DisplayWord);
          stage := 30;
        end;
      30:
        begin
          if myPrompt.curPrompt = chr(BS) then
          begin
            popPrompt(procs);
            myPrompt.curPrompt := '';
            resumePrompt(procs);
            stage := 7;
          end
          else
          if myPrompt.curPrompt = '' then
          begin
            popPrompt(procs);
            stage := 6;
          end
          else
          if myPrompt.curPrompt = 'U' then
          begin
            popPrompt(procs);
            PTClearProtoInfo(BatchUploadProtoInfoHand, procs);
            SendANSIString(concat(CR, LF, LF, 'Upload queue cleared...'), true, procs);
            stage := 6;
          end
          else
          if myPrompt.curPrompt = 'D' then
          begin
            popPrompt(procs);
            PTClearProtoInfo(BatchDownloadProtoInfoHand, procs);
            SendANSIString(concat(CR, LF, LF, 'Download queue cleared...'), true, procs);
            stage := 6;
          end;
        end;
      31:
        begin
          doCR(1, procs);
          InputBGColorString(concat(ANSIToken, 'PFileMask: ', ANSIToken, 'B'), '', 31, DontWrap, false,
            false, false, true, true, chr(0), 5, procs);
          stage := 32;
          myIndex := 0;
        end;
    end;
end;

{These shared choices stay allocated until shutdown. Prompts either borrow
 them with LockAutos or clone them, letting the host own the disposable copies.}
procedure InitializeChoices;
begin
  List := PTAcceptHand(NewHandle(sizeOf(PTAccept)));
  MoveHHi(handle(List));
  List^^.TheChar := Ord('L');
  List^^.DisplayWord := 'List';
  PTChoiceTail(List, 7, - 104);
  List^^.MakePrompt := 'L';
  List2 := PTAcceptHand(NewHandle(sizeOf(PTAccept)));
  MoveHHi(handle(List2));
  List2^^.TheChar := Ord('?');
  List2^^.DisplayWord := 'List';
  PTChoiceTail(List2, 7, 8);
  PTChoiceTail(List2, 8, 4);
  PTChoiceTail(List2, 9, 76);
  List2^^.MakePrompt := '?';
  Search := PTAcceptHand(NewHandle(sizeOf(PTAccept)));
  MoveHHi(handle(Search));
  Search^^.TheChar := Ord('S');
  Search^^.DisplayWord := 'Search';
  PTChoiceTail(Search, 9, - 104);
  Search^^.MakePrompt := 'S';
  Download := PTAcceptHand(NewHandle(sizeOf(PTAccept)));
  MoveHHi(handle(Download));
  Download^^.TheChar := Ord('D');
  Download^^.DisplayWord := 'Download';
  PTChoiceTail(Download, 11, - 104);
  PTChoiceTail(Download, 12, 6);
  PTChoiceTail(Download, 13, 83);
  Download^^.MakePrompt := 'D';
  Upload := PTAcceptHand(NewHandle(sizeOf(PTAccept)));
  MoveHHi(handle(Upload));
  Upload^^.TheChar := Ord('U');
  Upload^^.DisplayWord := 'Upload';
  PTChoiceTail(Upload, 9, - 104);
  Upload^^.MakePrompt := 'U';
  Quit := PTAcceptHand(NewHandle(sizeOf(PTAccept)));
  MoveHHi(handle(Quit));
  Quit^^.TheChar := Ord('Q');
  Quit^^.DisplayWord := 'Quit';
  PTChoiceTail(Quit, 7, - 104);
  PTChoiceTail(Quit, 8, 6);
  PTChoiceTail(Quit, 9, 85);
  Quit^^.MakePrompt := 'Q';
  AreaChange := PTAcceptHand(NewHandle(sizeOf(PTAccept)));
  MoveHHi(handle(AreaChange));
  AreaChange^^.TheChar := Ord('A');
  AreaChange^^.DisplayWord := 'Area Change';
  AreaChange^^.MakePrompt := 'A';
  Batch := PTAcceptHand(NewHandle(sizeOf(PTAccept)));
  MoveHHi(handle(Batch));
  Batch^^.TheChar := Ord('B');
  Batch^^.DisplayWord := 'Batch ';
  PTChoiceTail(Batch, 9, 8);
  Batch^^.MakePrompt := 'B';
  Clear := PTAcceptHand(NewHandle(sizeOf(PTAccept)));
  MoveHHi(handle(Clear));
  Clear^^.TheChar := Ord('C');
  Clear^^.DisplayWord := 'Clear ';
  PTChoiceTail(Clear, 9, 8);
  Clear^^.MakePrompt := 'C';
  Remove := PTAcceptHand(NewHandle(sizeOf(PTAccept)));
  MoveHHi(handle(Remove));
  Remove^^.TheChar := Ord('R');
  Remove^^.DisplayWord := 'Remove';
  PTChoiceTail(Remove, 9, - 104);
  Remove^^.MakePrompt := 'R';
  DeleteBatch1 := PTAcceptHand(NewHandle(sizeOf(PTAccept)));
  MoveHHi(handle(DeleteBatch1));
  DeleteBatch1^^.TheChar := Ord(chr(BS));
  DeleteBatch1^^.DisplayWord := concat(chr(BS), chr(BS), chr(BS), chr(BS), chr(BS), chr(BS), '      ',
    chr(BS), chr(BS), chr(BS), chr(BS), chr(BS), chr(BS));
  DeleteBatch1^^.MakePrompt := chr(BS);
  DeleteBatch2 := PTAcceptHand(NewHandle(sizeOf(PTAccept)));
  MoveHHi(handle(DeleteBatch2));
  DeleteBatch2^^.TheChar := Ord(chr(DEL));
  DeleteBatch2^^.DisplayWord := concat(chr(BS), chr(BS), chr(BS), chr(BS), chr(BS), chr(BS), '      ',
    chr(BS), chr(BS), chr(BS), chr(BS), chr(BS), chr(BS));
  DeleteBatch2^^.MakePrompt := chr(BS);
  Name := PTAcceptHand(NewHandle(sizeOf(PTAccept)));
  MoveHHi(handle(Name));
  Name^^.TheChar := Ord('N');
  Name^^.DisplayWord := 'Name';
  PTChoiceTail(Name, 7, - 104);
  PTChoiceTail(Name, 8, 1);
  PTChoiceTail(Name, 9, 8);
  Name^^.MakePrompt := 'N';
  Name2 := PTAcceptHand(NewHandle(sizeOf(PTAccept)));
  MoveHHi(handle(Name2));
  Name2^^.TheChar := Ord(CR);
  Name2^^.DisplayWord := 'Name';
  PTChoiceTail(Name2, 7, 8);
  PTChoiceTail(Name2, 8, 4);
  PTChoiceTail(Name2, 9, 78);
  Name2^^.MakePrompt := 'N';
  Date := PTAcceptHand(NewHandle(sizeOf(PTAccept)));
  MoveHHi(handle(Date));
  Date^^.TheChar := Ord('D');
  Date^^.DisplayWord := 'Date';
  PTChoiceTail(Date, 7, - 104);
  PTChoiceTail(Date, 8, 4);
  PTChoiceTail(Date, 9, 78);
  Date^^.MakePrompt := 'D';
  Popularity := PTAcceptHand(NewHandle(sizeOf(PTAccept)));
  MoveHHi(handle(Popularity));
  Popularity^^.TheChar := Ord('P');
  Popularity^^.DisplayWord := 'Popularity';
  PTChoiceTail(Popularity, 13, - 104);
  Popularity^^.MakePrompt := 'P';
  Long := PTAcceptHand(NewHandle(sizeOf(PTAccept)));
  MoveHHi(handle(Long));
  Long^^.TheChar := Ord('L');
  Long^^.DisplayWord := 'Long';
  PTChoiceTail(Long, 7, - 104);
  PTChoiceTail(Long, 8, 10);
  PTChoiceTail(Long, 9, 80);
  Long^^.MakePrompt := 'L';
  Short := PTAcceptHand(NewHandle(sizeOf(PTAccept)));
  MoveHHi(handle(Short));
  Short^^.TheChar := Ord('S');
  Short^^.DisplayWord := 'Short';
  PTChoiceTail(Short, 8, 4);
  PTChoiceTail(Short, 9, 76);
  Short^^.MakePrompt := 'S';
  Short2 := PTAcceptHand(NewHandle(sizeOf(PTAccept)));
  MoveHHi(handle(Short2));
  Short2^^.TheChar := Ord(CR);
  Short2^^.DisplayWord := 'Short';
  PTChoiceTail(Short2, 8, 5);
  PTChoiceTail(Short2, 9, 83);
  Short2^^.MakePrompt := 'S';
  FileMask := PTAcceptHand(NewHandle(sizeOf(PTAccept)));
  MoveHHi(handle(FileMask));
  FileMask^^.TheChar := Ord('F');
  FileMask^^.DisplayWord := 'FileMask';
  PTChoiceTail(FileMask, 11, - 104);
  PTChoiceTail(FileMask, 12, 5);
  PTChoiceTail(FileMask, 13, 83);
  FileMask^^.MakePrompt := 'F';
  FileMask2 := PTAcceptHand(NewHandle(sizeOf(PTAccept)));
  MoveHHi(handle(FileMask2));
  FileMask2^^.TheChar := Ord(CR);
  FileMask2^^.DisplayWord := 'FileMask';
  PTChoiceTail(FileMask2, 11, 8);
  PTChoiceTail(FileMask2, 12, 8);
  PTChoiceTail(FileMask2, 13, 70);
  FileMask2^^.MakePrompt := 'F';
  Keyword := PTAcceptHand(NewHandle(sizeOf(PTAccept)));
  MoveHHi(handle(Keyword));
  Keyword^^.TheChar := Ord('K');
  Keyword^^.DisplayWord := 'Keyword';
  Keyword^^.MakePrompt := 'K';
  Description := PTAcceptHand(NewHandle(sizeOf(PTAccept)));
  MoveHHi(handle(Description));
  Description^^.TheChar := Ord('D');
  Description^^.DisplayWord := 'Description';
  Description^^.MakePrompt := 'D';
  New := PTAcceptHand(NewHandle(sizeOf(PTAccept)));
  MoveHHi(handle(New));
  New^^.TheChar := Ord('N');
  New^^.DisplayWord := 'New Files';
  PTChoiceTail(New, 12, 11);
  PTChoiceTail(New, 13, 68);
  New^^.MakePrompt := 'N';
end;

procedure MAIN(AllGlobals: PTHostPtr);
var
  caller: PTUserPtr;
  Security: SecLevHand;
  TempPtr: CharsPtr;
  tempHand: charsHandle;
  dummy: boolean;
  x: integer;
  s: DecStr;
  z: str255;
  err: OSErr;
  l: longint;
  MyFolder: PTFolderHand;
  mySFReply: SFReply;
  myPt: point;
  TL: SFTypeList;
  f: decform;
begin
  with AllGlobals^do
    if CompatRef = $0100B002 then
    begin
      case Message of
        XInitialize:
          InitializeChoices;
        XReceive:
          begin
            if IncomingType = 'NEWF' then
              with onlineUsers^^[ActiveEntry]^^do
              begin
                HLock(ModulePrivates^^[ModuleID]);
                with UserVarsHand(ModulePrivates^^[ModuleID])^^do
                begin
                  SetHandleSize(handle(Folders), 0);
                  numDirs := 0;
                  AnyNewFiles := false;
                  DirCount := 0;
                  MyFolder := FolderInfoList;
                  while PTFindFolderInfoByType('FILE', MyFolder, procs) do
                  begin
                    if MyFolder^^.AccessSL <= theUser.seclev then
                      if(MyFolder^^.AccessFlag = 0) or(theUser.flags[MyFolder^^.AccessFlag]) then
                        if PTTransHand(MyFolder^^.FolderVars)^^.MinAge <= PTage(theUser.born, procs) then
                        begin
                          numDirs := numDirs + 1;
                          SetHandleSize(handle(Folders), sizeOf(PTFolderHand) * numDirs);
                          Folders^^[numDirs] := MyFolder;
                        end;
                    MyFolder := MyFolder^^.NextFolder;
                  end;
                  if numDirs > 0 then
                  begin
                    pushModule(procs);
                    curModule := ModuleID;
                    SendANSIString(concat('Scanning for new files...', CR, LF), true, procs);
                    PTStartRepeating(procs);
                    ListMode := ByName;
                    DoLong := false;
                    stage := 3000;
                  end;
                end;
                HUnLock(ModulePrivates^^[ModuleID]);
              end;
          end;
        XUserActive:
          begin
            caller := OnlineUsers^^[ActiveEntry]^;
            with caller^do
            begin
              HLock(ModulePrivates^^[ModuleID]);
              with UserVarsHand(ModulePrivates^^[ModuleID])^^do
              begin
                case stage of
                  1, 2, 3, 4, 6, 7, 8, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25,
                    26, 27, 28, 29, 30, 31:
                    HandleFileSelection(AllGlobals);
                  32:
                    begin
                      if myPrompt.curPrompt = '' then
                        stage := 6
                      else
                      begin
                        doCR(2, procs);
                        PTCopyString(@myPrompt.curPrompt, @SearchMask, 255);
                        stage := 33;
                      end;
                    end;
                  33:
                    begin
                      MyDesc := PTLoadNextDescByFileMask(curDir, ByName, myIndex, SearchMask, false, procs);
                      if MyDesc = nil then
                        stage := 6
                      else
                      begin
                        if(MyDesc^^.ULByWhoNum = theUser.UserNumber) or(theUser.SysOp) then
                        begin
                          HLock(handle(MyDesc));
                          tempHand := MakeList(AllGlobals, true, MyDesc^^, charsPtr(Ord4(MyDesc^) + sizeOf(DescRec)),
                            theUser.scrnWidth - 1);
                          HUnLock(handle(MyDesc));
                          if tempHand <> nil then
                          begin
                            HLock(handle(tempHand));
                            PTSendListing(caller, tempHand, procs);
                            HUnLock(handle(tempHand));
                            disposHandle(handle(tempHand));
                          end;
                          YesOrNo(concat(ANSIToken, 'P', ansitoken, '3Remove this file ', ansitoken, 'P[',
                            ansitoken, '3', ansitoken, 'By', ansitoken, 'P/', ansitoken, '3', ansitoken,
                            'BN', ansitoken, 'P]? '), false, procs);
                          stage := 34;
                        end
                        else
                        begin
                          disposHandle(handle(MyDesc));
                          MyDesc := nil;
                        end;
                      end;
                    end;
                  34:
                    begin
                      if myPrompt.curPrompt = 'N' then
                      begin
                        disposHandle(handle(MyDesc));
                        MyDesc := nil;
                        doCR(2, procs);
                        stage := 33;
                      end
                      else
                      begin
                        if PTRemoveDescByIndex(curDir, ByName, myIndex, procs) = false then
                          LogErrorString('Unable to remove description!', 'RemoveDescByName', procs);
                        if theUser.SysOp then
                        begin
                          doCR(1, procs);
                          YesOrNo(concat(ANSIToken, 'P', ansitoken, '3Delete actual file ', ansitoken,
                            'P[', ansitoken, '3', ansitoken, 'By', ansitoken, 'P/', ansitoken, '3', ansitoken,
                            'BN', ansitoken, 'P]? '), false, procs);
                          stage := 35;
                        end
                        else
                        begin
                          myPrompt.curPrompt := 'Y';
                          stage := 35;
                        end;
                      end;
                    end;
                  35:
                    begin
                      if myPrompt.curPrompt = 'N' then
                      begin
                        disposHandle(handle(MyDesc));
                        MyDesc := nil;
                        stage := 6;
                      end
                      else
                      begin
                        HLock(handle(MyDesc));
                        err := GetDrive(@MyDesc^^.TheDir.VolumeName, MyDesc^^.TheDir.VRefNum, false, procs);
                        HUnLock(handle(MyDesc));
                        DeleteFile(MyDesc^^.FileName, MyDesc^^.TheDir.VRefNum, MyDesc^^.TheDir.DirID,
                          procs);
                        disposHandle(handle(MyDesc));
                        MyDesc := nil;
                        stage := 6;
                      end;
                    end;
                  36:
                    begin
                      doCR(1, procs);
                      ClearPrompt(procs);
                      with myprompt do
                      begin
                        Promptline := concat(ANSIToken, 'P', 'List Order [', ANSIToken, '3', ANSIToken,
                          'BD', ANSIToken, 'P)', ANSIToken, '3ate', ANSIToken, 'P/', ANSIToken, '3', ANSIToken,
                          'BP', ANSIToken, 'P)', ANSIToken, '3opularity', ANSIToken, 'P/', ANSIToken, '3',
                          ANSIToken, 'BCR', ANSIToken, 'P=', ANSIToken, '3', ANSIToken, 'BN', ANSIToken,
                          'P)', ANSIToken, '3ame', ANSIToken, 'P] : ');
                        PromptLength := 1;
                        AllowChars := 'PDN';
                        SetPromptType(AutoAccept, procs);
                        Capitalize := Chr(1);
                        LockAutos := Chr(1);
                        numAuto := 4;
                        autoAccepts[1] := Name;
                        autoAccepts[2] := Name2;
                        autoAccepts[3] := Date;
                        autoAccepts[4] := Popularity;
                      end;
                      promptUser(procs);
                      stage := 37;
                    end;
                  37:
                    begin
                      if myPrompt.curPrompt = 'D' then
                        ListMode := ByDate
                      else
                      if myprompt.curPrompt = 'P' then
                        ListMode := ByPopularity
                      else
                        ListMode := ByName;
                      stage := 38;
                    end;
                  38:
                    begin
                      doCR(1, procs);
                      ClearPrompt(procs);
                      with myprompt do
                      begin
                        Promptline := concat(ANSIToken, 'P', 'List type [', ANSIToken, '3', ANSIToken,
                          'BL', ANSIToken, 'P)', ANSIToken, '3ong', ANSIToken, 'P/', ANSIToken, '3', ANSIToken,
                          'BCR', ANSIToken, 'P=', ANSIToken, '3', ANSIToken, 'BS', ANSIToken, 'P)', ANSIToken,
                          '3hort', ANSIToken, 'P] : ');
                        PromptLength := 1;
                        AllowChars := 'SL';
                        PTAllowTail(caller, 3, - 104);
                        SetPromptType(AutoAccept, procs);
                        Capitalize := Chr(1);
                        LockAutos := Chr(1);
                        numAuto := 3;
                        autoAccepts[1] := Short;
                        autoAccepts[2] := Short2;
                        autoAccepts[3] := Long;
                      end;
                      promptUser(procs);
                      stage := 39;
                    end;
                  39:
                    begin
                      doCR(2, procs);
                      DoLong := myprompt.curPrompt = 'L';
                      myIndex := 0;
                      PTStartRepeating(procs);
                      stage := SavedStage;
                    end;
                  40:
                    begin
                      if PTAborted(caller) then
                        stage := 6
                      else
                      begin
                        MyDesc := PTLoadNextDesc(curDir, ListMode, myIndex, procs);
                        if MyDesc = nil then
                        begin
                          popAction(procs);
                          stage := 6;
                        end
                        else
                        if MyDesc^^.Validated or theUser.SysOp then
                        begin
                          HLock(handle(MyDesc));
                          tempHand := MakeList(AllGlobals, DoLong, MyDesc^^, charsPtr(Ord4(MyDesc^) + sizeOf(DescRec)),
                            theUser.scrnWidth - 1);
                          HUnLock(handle(MyDesc));
                          if tempHand <> nil then
                          begin
                            HLock(handle(tempHand));
                            PTSendListing(caller, tempHand, procs);
                            HUnLock(handle(tempHand));
                            disposHandle(handle(tempHand));
                          end;
                          disposHandle(handle(MyDesc));
                          MyDesc := nil;
                        end;
                      end;
                    end;
                  41:
                    begin
                      doCR(2, procs);
                      ClearPrompt(procs);
                      with myprompt do
                      begin
                        PromptLine := concat('Search method [', ANSIToken, '3', ANSIToken, 'BK', ANSIToken,
                          'P)', ANSIToken, '3eyword', ANSIToken, 'P/', ANSIToken, '3', ANSIToken, 'BD',
                          ANSIToken, 'P)', ANSIToken, '3escription', ANSIToken, 'P/', ANSIToken, '3', ANSIToken,
                          'BCR', ANSIToken, 'P=', ANSIToken, '3', ANSIToken, 'BF', ANSIToken, 'P)', ANSIToken,
                          '3ileMask', ANSIToken, 'P] : ');
                        PromptLength := 1;
                        AllowChars := 'FKD';
                        SetPromptType(AutoAccept, procs);
                        Capitalize := Chr(1);
                        LockAutos := Chr(1);
                        numAuto := 4;
                        autoAccepts[1] := FileMask;
                        autoAccepts[2] := FileMask2;
                        autoAccepts[3] := Keyword;
                        autoAccepts[4] := Description;
                      end;
                      promptUser(procs);
                      stage := 42;
                    end;
                  42:
                    begin
                      if myPrompt.curPrompt = 'K' then
                        stage := 43
                      else
                      if myPrompt.curPrompt = 'D' then
                        stage := 49
                      else
                        stage := 46;
                    end;
                  43:
                    begin
                      SendANSIString(concat(CR, LF, ANSIToken, 'P'), true, procs);
                      InputString('Keyword: ', '', 45, DontWrap, false, false, false, true, true, chr(0),
                        procs);
                      stage := 44;
                    end;
                  44:
                    begin
                      if myPrompt.curPrompt = '' then
                        stage := 6
                      else
                      begin
                        PTCopyString(@myPrompt.curPrompt, @SearchMask, 255);
                        savedStage := 45;
                        doCR(1, procs);
                        stage := 36;
                      end;
                    end;
                  45:
                    begin
                      if PTAborted(caller) then
                        stage := 6
                      else
                      begin
                        MyDesc := PTLoadNextDescByKeyword(curDir, ListMode, myIndex, searchMask, procs);
                        if MyDesc = nil then
                        begin
                          popAction(procs);
                          stage := 6;
                        end
                        else
                        if MyDesc^^.Validated or theUser.SysOp then
                        begin
                          HLock(handle(MyDesc));
                          tempHand := MakeList(AllGlobals, DoLong, MyDesc^^, charsPtr(Ord4(MyDesc^) + sizeOf(DescRec)),
                            theUser.scrnWidth - 1);
                          HUnLock(handle(MyDesc));
                          if tempHand <> nil then
                          begin
                            HLock(handle(tempHand));
                            PTSendListing(caller, tempHand, procs);
                            HUnLock(handle(tempHand));
                            disposHandle(handle(tempHand));
                          end;
                          disposHandle(handle(MyDesc));
                          MyDesc := nil;
                        end;
                      end;
                    end;
                  46:
                    begin
                      SendANSIString(concat(CR, LF, ANSIToken, 'P'), true, procs);
                      InputBGColorString(concat(ANSIToken, 'PFileMask: ', ANSIToken, 'B'), '', 31, DontWrap,
                        false, false, false, true, true, chr(0), 5, procs);
                      stage := 47;
                    end;
                  47:
                    begin
                      if myPrompt.curPrompt = '' then
                        stage := 6
                      else
                      begin
                        PTCopyString(@myPrompt.curPrompt, @SearchMask, 255);
                        savedStage := 48;
                        doCR(1, procs);
                        stage := 36;
                      end;
                    end;
                  48:
                    begin
                      if PTAborted(caller) then
                        stage := 6
                      else
                      begin
                        MyDesc := PTLoadNextDescByFileMask(curDir, ListMode, myIndex, SearchMask, false,
                          procs);
                        if MyDesc = nil then
                        begin
                          popAction(procs);
                          stage := 6;
                        end
                        else
                        if MyDesc^^.Validated or theUser.SysOp then
                        begin
                          HLock(handle(MyDesc));
                          tempHand := MakeList(AllGlobals, DoLong, MyDesc^^, charsPtr(Ord4(MyDesc^) + sizeOf(DescRec)),
                            theUser.scrnWidth - 1);
                          HUnLock(handle(MyDesc));
                          if tempHand <> nil then
                          begin
                            HLock(handle(tempHand));
                            PTSendListing(caller, tempHand, procs);
                            HUnLock(handle(tempHand));
                            disposHandle(handle(tempHand));
                          end;
                          disposHandle(handle(MyDesc));
                          MyDesc := nil;
                        end;
                      end;
                    end;
                  49:
                    begin
                      SendANSIString(concat(CR, LF, ANSIToken, 'P'), true, procs);
                      InputString('Description search mask: ', '', 45, DontWrap, false, false, false,
                        true, true, chr(0), procs);
                      stage := 50;
                    end;
                  50:
                    begin
                      if myPrompt.curPrompt = '' then
                        stage := 6
                      else
                      begin
                        PTCopyString(@myPrompt.curPrompt, @SearchMask, 255);
                        savedStage := 51;
                        doCR(1, procs);
                        stage := 36;
                      end;
                    end;
                  51:
                    begin
                      if PTAborted(caller) then
                        stage := 6
                      else
                      begin
                        MyDesc := PTLoadNextDescByDescMask(curDir, ListMode, myIndex, SearchMask, procs);
                        if MyDesc = nil then
                        begin
                          popAction(procs);
                          stage := 6;
                        end
                        else
                        if MyDesc^^.Validated or theUser.SysOp then
                        begin
                          HLock(handle(MyDesc));
                          tempHand := MakeList(AllGlobals, DoLong, MyDesc^^, charsPtr(Ord4(MyDesc^) + sizeOf(DescRec)),
                            theUser.scrnWidth - 1);
                          HUnLock(handle(MyDesc));
                          if tempHand <> nil then
                          begin
                            HLock(handle(tempHand));
                            PTSendListing(caller, tempHand, procs);
                            HUnLock(handle(tempHand));
                            disposHandle(handle(tempHand));
                          end;
                          disposHandle(handle(MyDesc));
                          MyDesc := nil;
                        end;
                      end;
                    end;
                  52:
                    begin
                      NewScan := PTLoadFileNewScan(curDir, theUser.UserNumber, procs);
                      NewNewScan := NewScan;
                      SavedStage := 53;
                      doCR(1, procs);
                      stage := 36;
                    end;
                  53:
                    begin
                      if PTAborted(caller) then
                        stage := 6
                      else
                      begin
                        MyDesc := PTLoadNextNewDesc(curDir, ListMode, myIndex, NewScan, l, procs);
                        if MyDesc = nil then
                        begin
                          PTSaveFileNewScan(curDir, theUser.UserNumber, NewNewScan, procs);
                          popAction(procs);
                          stage := 6;
                        end
                        else
                        if MyDesc^^.Validated or theUser.SysOp then
                        begin
                          if l > NewNewScan then
                            NewNewScan := l;
                          HLock(handle(MyDesc));
                          tempHand := MakeList(AllGlobals, DoLong, MyDesc^^, charsPtr(Ord4(MyDesc^) + sizeOf(DescRec)),
                            theUser.scrnWidth - 1);
                          HUnLock(handle(MyDesc));
                          if tempHand <> nil then
                          begin
                            HLock(handle(tempHand));
                            PTSendListing(caller, tempHand, procs);
                            HUnLock(handle(tempHand));
                            disposHandle(handle(tempHand));
                          end;
                          disposHandle(handle(MyDesc));
                          MyDesc := nil;
                        end;
                      end;
                    end;
                  54:
                    begin
                      pushPrompt(procs);
                      ClearPrompt(procs);
                      with myprompt do
                      begin
                        AllowChars := 'UD';
                        PTAllowTail(caller, 3, - 104);
                        SetPromptType(AutoAccept, procs);
                        PTPreserve(Ptr(caller));
                        Capitalize := Chr(1);
                        LockAutos := Chr(1);
                        numAuto := 4;
                        autoAccepts[1] := Download;
                        autoAccepts[2] := Upload;
                        autoAccepts[3] := DeleteBatch1;
                        autoAccepts[4] := DeleteBatch2;
                      end;
                      promptUser(procs);
                      myPrompt.Promptline := concat(ansitoken, 'PTransfer directory command [', ansitoken,
                        '3?', ansitoken, 'P=', ansitoken, '3Help', ansitoken, 'P] : ', Batch^^.DisplayWord);
                      stage := 55;
                    end;
                  55:
                    begin
                      if myPrompt.curPrompt = chr(BS) then
                      begin
                        popPrompt(procs);
                        myPrompt.curPrompt := '';
                        resumePrompt(procs);
                        stage := 7;
                      end
                      else
                      if myPrompt.curPrompt = '' then
                      begin
                        popPrompt(procs);
                        stage := 6;
                      end
                      else
                      if myprompt.curPrompt = 'U' then
                      begin
                        popPrompt(procs);
                        myIndex := 0;
                        stage := 58;
                      end
                      else
                      if myprompt.curPrompt = 'D' then
                      begin
                        popPrompt(procs);
                        myIndex := 0;
                        stage := 63;
                      end;
                    end;
                  56:
                    begin
                      DoCR(1, procs);
                      if BatchUploadProtoInfoHand^^.NumFiles < 1 then
                      begin
                        SendANSIString(concat(CR, LF, ANSIToken, 'P', ANSIToken, '2There are no files in the upload queue.',
                          ANSIToken, 'P'), true, procs);
                        stage := 6;
                      end
                      else
                      begin
                        ClearPrompt(procs);
                        with myprompt do
                        begin
                          Promptline := concat('Batch [', ANSIToken, '3', ANSIToken, 'BL', ANSIToken,
                            'P)', ANSIToken, '3ist', ANSIToken, 'P/', ANSIToken, '3', ANSIToken, 'BR', ANSIToken,
                            'P)', ANSIToken, '3emove', ANSIToken, 'P/', ANSIToken, '3', ANSIToken, 'BC',
                            ANSIToken, 'P)', ANSIToken, '3lear', ANSIToken, 'P/', ANSIToken, '3', ANSIToken,
                            'BU', ANSIToken, 'P)', ANSIToken, '3pload', ANSIToken, 'P/', ANSIToken, '3',
                            ANSIToken, 'BQ', ANSIToken, 'P)', ANSIToken, '3uit', ANSIToken, 'P] : ');
                          AllowChars := 'LRCUQ';
                          SetPromptType(AutoAccept, procs);
                          PTPreserve(Ptr(caller));
                          Capitalize := Chr(1);
                          LockAutos := Chr(1);
                          numAuto := 5;
                          autoAccepts[1] := List;
                          autoAccepts[2] := Remove;
                          autoAccepts[3] := Clear;
                          autoAccepts[4] := Upload;
                          autoAccepts[5] := Quit;
                        end;
                        promptUser(procs);
                        stage := 57;
                      end;
                    end;
                  57:
                    begin
                      if myPrompt.curPrompt = 'L' then
                      begin
                        myIndex := 0;
                        stage := 58;
                      end
                      else
                      if myprompt.curPrompt = 'R' then
                        stage := 59
                      else
                      if myprompt.curPrompt = 'Q' then
                        stage := 6
                      else
                      if myPrompt.curPrompt = 'C' then
                      begin
                        for l := 1 to BatchUploadProtoInfoHand^^.NumFiles do
                        begin
                          if FileVarsHand(BatchUploadProtoInfoHand^^.files[l].FileRefCon)^^.DescText <> nil then
                            disposHandle(handle(FileVarsHand(BatchUploadProtoInfoHand^^.files[l].FileRefCon)^^.DescText));
                          disposHandle(handle(BatchUploadProtoInfoHand^^.files[l].FileRefCon));
                        end;
                        PTClearProtoInfo(BatchUploadProtoInfoHand, procs);
                        SendANSIString(concat(CR, LF, LF, 'Upload queue cleared...', CR, LF), true, procs);
                        stage := 6;
                      end
                      else
                      if myPrompt.curPrompt = 'U' then
                      begin
                        MyProtos := PTGetProtos(true, true, NumProtos, procs);
                        doCR(1, procs);
                        stage := 70;
                      end
                      else
                        stage := 56;
                    end;
                  58:
                    begin
                      if(BatchUploadProtoInfoHand^^.NumFiles <> 0) and(myIndex = 0) then
                        doCR(2, procs);
                      myIndex := myIndex + 1;
                      if myIndex > BatchUploadProtoInfoHand^^.NumFiles then
                        stage := 56
                      else
                        SendANSIString(concat(space_it(longintString(myIndex), 2, true, false), '. ',
                          space_it(BatchUploadProtoInfoHand^^.Files[myIndex].fileName, 33, false, false),
                          ' - ', FileVarsHand(BatchUploadProtoInfoHand^^.files[myIndex].FileRefCon)^^.theDir^^.MyFolderInfo^^.Folder.FolderName,
                          CR, LF), true, procs);
                    end;
                  59:
                    begin
                      doCR(1, procs);
                      PTInputNumber('Which file #? : ', '', 1, BatchUploadProtoInfoHand^^.NumFiles, false,
                        true, procs);
                      stage := 60;
                    end;
                  60:
                    begin
                      if myPrompt.curPrompt <> '' then
                      begin
                        SendANSIString(concat(CR, LF, LF, 'File removed.', CR, LF), true, procs);
                        StringToNum(myPrompt.curPrompt, l);
                        if FileVarsHand(BatchUploadProtoInfoHand^^.files[l].FileRefCon)^^.DescText <> nil then
                          disposHandle(handle(FileVarsHand(BatchUploadProtoInfoHand^^.files[l].FileRefCon)^^.DescText));
                        disposHandle(handle(BatchUploadProtoInfoHand^^.files[l].FileRefCon));
                        if l < BatchUploadProtoInfoHand^^.NumFiles then
                          BlockMove(@BatchUploadProtoInfoHand^^.files[l + 1], @BatchUploadProtoInfoHand^^.files[l],
                            sizeOf(FilesRec) * (BatchUploadProtoInfoHand^^.NumFiles - l));
                        BatchUploadProtoInfoHand^^.NumFiles := BatchUploadProtoInfoHand^^.NumFiles - 1;
                      end
                      else
                        doCR(1, procs);
                      stage := 56;
                    end;
                  61:
                    begin
                      DoCR(1, procs);
                      if BatchDownloadProtoInfoHand^^.NumFiles < 1 then
                      begin
                        SendANSIString(concat(CR, LF, ANSIToken, 'P', ANSIToken, '2There are no files in the download queue.',
                          ANSIToken, 'P'), true, procs);
                        stage := 6;
                      end
                      else
                      begin
                        ClearPrompt(procs);
                        with myprompt do
                        begin
                          Promptline := concat('Batch [', ANSIToken, '3', ANSIToken, 'BL', ANSIToken,
                            'P)', ANSIToken, '3ist', ANSIToken, 'P/', ANSIToken, '3', ANSIToken, 'BR', ANSIToken,
                            'P)', ANSIToken, '3emove', ANSIToken, 'P/', ANSIToken, '3', ANSIToken, 'BC',
                            ANSIToken, 'P)', ANSIToken, '3lear', ANSIToken, 'P/', ANSIToken, '3', ANSIToken,
                            'BD', ANSIToken, 'P)', ANSIToken, '3ownload', ANSIToken, 'P/', ANSIToken, '3',
                            ANSIToken, 'BQ', ANSIToken, 'P)', ANSIToken, '3uit', ANSIToken, 'P] : ');
                          AllowChars := 'LRCDQ';
                          SetPromptType(AutoAccept, procs);
                          PTPreserve(Ptr(caller));
                          Capitalize := Chr(1);
                          LockAutos := Chr(1);
                          numAuto := 5;
                          autoAccepts[1] := List;
                          autoAccepts[2] := Remove;
                          autoAccepts[3] := Clear;
                          autoAccepts[4] := Download;
                          autoAccepts[5] := Quit;
                        end;
                        promptUser(procs);
                        stage := 62;
                      end;
                    end;
                  62:
                    begin
                      if myPrompt.curPrompt = 'L' then
                      begin
                        myIndex := 0;
                        stage := 63;
                      end
                      else
                      if myprompt.curPrompt = 'R' then
                        stage := 64
                      else
                      if myprompt.curPrompt = 'Q' then
                        stage := 6
                      else
                      if myPrompt.curPrompt = 'C' then
                      begin
                        PTClearProtoInfo(BatchDownloadProtoInfoHand, procs);
                        SendANSIString(concat(CR, LF, LF, 'Download queue cleared...', CR, LF), true,
                          procs);
                        stage := 6;
                      end
                      else
                      if myPrompt.curPrompt = 'D' then
                      begin
                        stage := 6201;
                      end
                      else
                        stage := 61;
                    end;
                  63:
                    begin
                      if(BatchDownloadProtoInfoHand^^.NumFiles <> 0) and(myIndex = 0) then
                        doCR(2, procs);
                      myIndex := myIndex + 1;
                      if myIndex > BatchDownloadProtoInfoHand^^.NumFiles then
                      begin
                        if MyPort.WhatKind = Serial then
                          if BatchDownloadProtoInfoHand^^.NumFiles > 0 then
                          begin
                            MakeTimeString((BytesInBatch(BatchDownloadProtoInfoHand)) div(MyPort.Port^^.currentBaud div 10),
                              false, @z, procs);
                            SendANSIString(concat(ANSIToken, '7Total Time:                          ',
                              space_It(z, 8, true, false), ANSIToken, 'P', CR, LF), true, procs);
                          end;
                        stage := 61;
                      end
                      else
                      begin
                        s := concat(space_it(longintString(myIndex), 2, true, false), '. ', space_it(BatchDownloadProtoInfoHand^^.Files[myIndex].fileName,
                          33, false, false));
                        if MyPort.WhatKind = Serial then
                        begin
                          MakeTimeString((BatchDownloadProtoInfoHand^^.Files[myIndex].FileSize) div(MyPort.Port^^.currentBaud div 10),
                            false, @z, procs);
                          s := concat(s, space_it(z, 8, true, false));
                        end;
                        s := concat(s, ' - ', PTTransHand(BatchDownloadProtoInfoHand^^.files[myIndex].FileRefCon)^^.MyFolderInfo^^.Folder.FolderName,
                          CR, LF);
                        SendANSIString(s, true, procs);
                      end;
                    end;
                  64:
                    begin
                      doCR(1, procs);
                      PTInputNumber('Which file #? : ', '', 1, BatchDownloadProtoInfoHand^^.NumFiles,
                        false, true, procs);
                      stage := 65;
                    end;
                  65:
                    begin
                      if myPrompt.curPrompt <> '' then
                      begin
                        SendANSIString(concat(CR, LF, LF, 'File removed.', CR, LF), true, procs);
                        StringToNum(myPrompt.curPrompt, l);
                        if l < BatchDownloadProtoInfoHand^^.NumFiles then
                          BlockMove(@BatchDownloadProtoInfoHand^^.files[l + 1], @BatchDownloadProtoInfoHand^^.files[l],
                            sizeOf(FilesRec) * (BatchDownloadProtoInfoHand^^.NumFiles - l));
                        BatchDownloadProtoInfoHand^^.NumFiles := BatchDownloadProtoInfoHand^^.NumFiles - 1;
                      end
                      else
                        doCR(1, procs);
                      stage := 61;
                    end;
                  66:
                    begin
                      SendANSIString(concat(CR, LF, LF, 'Q: Quit transfer'), true, procs);
                      if NumProtos > 0 then
                        for x := 1 to numprotos do
                          SendANSIString(concat(CR, LF, MyProtos^^[x].selector, ': ', MyProtos^^[x].Name),
                            true, procs);
                      doCR(1, procs);
                      stage := 67;
                    end;
                  67:
                    begin
                      PTProtocolPrompt(AllGlobals, false, false, 1);
                      stage := 68
                    end;
                  68:
                    begin
                      if myPrompt.curPrompt = '' then
                        stage := 67
                      else
                      if myPrompt.curPrompt = '?' then
                        stage := 66
                      else
                      if myPrompt.curPrompt = 'Q' then
                      begin
                        doCR(1, procs);
                        stage := 61;
                      end
                      else
                      begin
                        l := PTWhichProto(myPrompt.curPrompt[1], NumProtos, MyProtos);
                        if l = 0 then
                          stage := 67
                        else
                        begin
                          curTransfer := BatchDownloadProtoInfoHand;
                          EnterTransfer(false, true, MyProtos^^[l].ProtoID, MyProtos^^[l].SubProtoID,
                            procs);
                          stage := 500;
                        end;
                      end;
                    end;
                  69:
                    begin
                      SendANSIString(concat(CR, LF, LF, 'Q: Quit transfer'), true, procs);
                      if NumProtos > 0 then
                        for x := 1 to numprotos do
                          SendANSIString(concat(CR, LF, MyProtos^^[x].selector, ': ', MyProtos^^[x].Name),
                            true, procs);
                      doCR(1, procs);
                      stage := 70;
                    end;
                  70:
                    begin
                      PTProtocolPrompt(AllGlobals, false, false, 1);
                      stage := 71
                    end;
                  71:
                    begin
                      if myPrompt.curPrompt = '' then
                        stage := 70
                      else
                      if myPrompt.curPrompt = '?' then
                        stage := 69
                      else
                      if myPrompt.curPrompt = 'Q' then
                      begin
                        doCR(1, procs);
                        stage := 56;
                      end
                      else
                      begin
                        l := PTWhichProto(myPrompt.curPrompt[1], NumProtos, MyProtos);
                        if l = 0 then
                          stage := 70
                        else
                        begin
                          curTransfer := BatchUploadProtoInfoHand;
                          EnterTransfer(true, true, MyProtos^^[l].ProtoID, MyProtos^^[l].SubProtoID, procs);
                          stage := 600;
                        end;
                      end;
                    end;
                  {Visit every queued file, including failed entries. Only good
                   files earn accounting updates; both paths advance the index.}
                  500:
                    {Done downloading of files}
                    begin
                      l := curTransfer^^.NumFiles;
                      if PTTransferFailed(curTransfer) then
                      begin
                        SendANSIString(concat(CR, LF, LF, 'Download aborted!', CR, LF, LF), true, procs);
                        DisconnectAfterDownload := false
                      end
                      else
                      if not DisconnectAfterDownload then
                        SendANSIString(concat(CR, LF, LF, 'Download successful...', CR, LF, LF), true,
                          procs);
                      Security := GetSecurity(theUser.SecLev, procs);
                      while l > 0 do
                      begin
                        if curTransfer^^.files[l].FileGood then
                        begin
                          if PTTransHand(curTransfer^^.Files[l].fileRefCon)^^.FreeDownloads = false then
                          begin
                            theUser.todkDownloaded := theUser.todkDownloaded + (curTransfer^^.Files[l].FileSize div 1024);
                            theUser.kDownloaded := theUser.kDownloaded + (curTransfer^^.Files[l].FileSize div 1024);
                            theUser.totDownloads := theUser.totDownloads + 1;
                            theUser.todDownloads := theUser.todDownloads + 1;
                            if Security <> nil then
                              if Security^^.enforceTransferCreditSystem then
                                GiveCredits(- (Security^^.CreditsPerKDownload * (curTransfer^^.Files[l].FileSize div 1024)),
                                  theUser.UserNumber, procs);
                          end;
                          myIndex := 0;
                          MyDesc := PTLoadNextDescByFileMask(PTTransHand(curTransfer^^.Files[l].fileRefCon),
                            ByName, myIndex, curTransfer^^.Files[l].filename, true, procs);
                          if MyDesc <> nil then
                          begin
                            MyDesc^^.SizeInBytes := curTransfer^^.Files[l].FileSize;
                            MyDesc^^.DownloadCount := MyDesc^^.DownloadCount + 1;
                            SystemPrefs^^.dnldsToday := SystemPrefs^^.dnldsToday + 1;
                            HLock(handle(MyDesc));
                            GetDateTime(MyDesc^^.LastDL);
                            if not PTSaveDescByIndex(PTTransHand(curTransfer^^.Files[l].fileRefCon), ByName,
                              myIndex, MyDesc^^, nil, 0, true, procs) then
                              LogErrorString('Unable to update file description!', 'SaveDescByName', procs);
                            HUnLock(handle(MyDesc));
                            disposHandle(handle(MyDesc));
                            MyDesc := nil;
                          end;
                        end;
                        l := l - 1;
                      end;
                      if Security <> nil then
                        releaseResource(handle(Security));
                      PTClearProtoInfo(curTransfer, procs);
                      if DisconnectAfterDownload then
                        stage := 501
                      else
                        stage := 6;
                    end;
                  501:
                    {Original $6484: wait ten seconds; any received byte cancels.}
                    begin
                      ClearScreen(procs);
                      SendANSIString(Concat('', ANSIToken, 'P', ANSIToken, '2', ANSIToken, 'BPress a key or you will be disconnected in 10 seconds...'),
                        true, procs);
                      CountdownSeconds := 10;
                      CountdownTick := TickCount;
                      stage := 502;
                    end;
                  502:
                    begin
                      if InBufferLength > 0 then
                        stage := 6
                      else
                      if CountdownTick + 60 <= TickCount then
                      begin
                        if CountdownSeconds = 1 then
                          Disconnect(procs)
                        else
                        begin
                          if CountdownSeconds = 10 then
                            BackSpace(13, procs)
                          else
                            BackSpace(12, procs);
                          CountdownSeconds := CountdownSeconds - 1;
                          NumToString(CountdownSeconds, z);
                          if CountdownSeconds = 1 then
                            SendANSIString('1 second...', false, procs)
                          else
                            SendANSIString(Concat(z, ' seconds...'), false, procs);
                          CountdownTick := CountdownTick + 60;
                        end;
                      end;
                    end;
                  6201:
                    begin
                      DoCR(1, procs);
                      YesOrNo(Concat('', ANSIToken, 'P', ANSIToken, '3Disconnect after download ', ANSIToken,
                        'P[', ANSIToken, '3', ANSIToken, 'By', ANSIToken, 'P/', ANSIToken, '3', ANSIToken,
                        'BN', ANSIToken, 'P]? '), false, procs);
                      stage := 6202
                    end;
                  6202:
                    begin
                      DisconnectAfterDownload := myPrompt.curPrompt = 'Y';
                      MyProtos := PTGetProtos(false, true, NumProtos, procs);
                      DoCR(1, procs);
                      stage := 67;
                    end;
                  {Save successful uploads, then release every queued description
                   and its FileRefCon record before the host clears the queue.}
                  600:
                    {Done uploading of files}
                    begin
                      l := curTransfer^^.NumFiles;
                      if PTTransferFailed(curTransfer) then
                        SendANSIString(concat(CR, LF, LF, 'Upload aborted!', CR, LF, LF), true, procs)
                      else
                        SendANSIString(concat(CR, LF, LF, 'Upload successful...', CR, LF, LF), true, procs);
                      Security := GetSecurity(theUser.SecLev, procs);
                      while l > 0 do
                      begin
                        if curTransfer^^.files[l].FileGood then
                        begin
                          theDesc := FileVarsHand(curTransfer^^.files[l].FileRefCon)^^.theDesc;
                          PTCopyString(@curTransfer^^.files[l].fileName, @theDesc.fileName, 31);
                          DescText := FileVarsHand(curTransfer^^.files[l].FileRefCon)^^.DescText;
                          if DescText <> nil then
                          begin
                            HLock(handle(DescText));
                            tempPtr := DescText^;
                          end
                          else
                            tempPtr := nil;
                          if not PTSaveNewDesc(FileVarsHand(curTransfer^^.files[l].FileRefCon)^^.theDir,
                            TheDesc, tempPtr, theDesc.DescLength, procs) then
                            LogErrorString('Unable to save description!', 'SaveNewDesc', procs);
                          if DescText <> nil then
                            HUnLock(handle(DescText));
                          DescText := nil;
                          SystemPrefs^^.upldsToday := SystemPrefs^^.upldsToday + 1;
                          theUser.todUploads := theUser.todUploads + 1;
                          theUser.totUploads := theUser.totUploads + 1;
                          theUser.todKUploaded := theUser.todKUploaded + (theDesc.SizeInBytes div 1024);
                          theUser.kUploaded := theUser.kUploaded + (theDesc.SizeInBytes div 1024);
                          if Security <> nil then
                            if Security^^.enforceTransferCreditSystem then
                              GiveCredits(Security^^.CreditsPerKUpload * (theDesc.SizeInBytes div 1024),
                                theUser.UserNumber, procs);
                        end;
                        l := l - 1;
                      end;
                      for l := 1 to curTransfer^^.NumFiles do
                      begin
                        if FileVarsHand(curTransfer^^.files[l].FileRefCon)^^.DescText <> nil then
                          disposHandle(handle(FileVarsHand(curTransfer^^.files[l].FileRefCon)^^.DescText));
                        disposHandle(handle(curTransfer^^.files[l].FileRefCon));
                      end;
                      if Security <> nil then
                        releaseResource(handle(Security));
                      PTClearProtoInfo(curTransfer, procs);
                      stage := 6;
                    end;
                  2000:
                    begin
                      doCR(1, procs);
                      popModule(procs);
                      stage := 1;
                    end;
                  {NEWF scans the accessible folders collected by XReceive.
                   Its watermark advances only for descriptions we may show.}
                  3000:
                    {NewScan XReceive}
                    begin
                      dirCount := dirCount + 1;
                      if dirCount > numDirs then
                      begin
                        if AnyNewFiles = false then
                          SendANSIString(concat(CR, LF, 'No new files...'), true, procs);
                        popAction(procs);
                        stage := 2000;
                      end
                      else
                      begin
                        curDir := PTTransHand(Folders^^[dirCount]^^.FolderVars);
                        NewScan := PTLoadFileNewScan(curDir, theUser.UserNumber, procs);
                        NewNewScan := NewScan;
                        AnyNewThisDir := false;
                        myIndex := 0;
                        stage := 3001;
                      end;
                    end;
                  3001:
                    begin
                      if PTAborted(caller) then
                        stage := 2000
                      else
                      begin
                        MyDesc := PTLoadNextNewDesc(curDir, ListMode, myIndex, NewScan, l, procs);
                        if MyDesc = nil then
                        begin
                          if NewNewScan <> NewScan then
                            PTSaveFileNewScan(curDir, theUser.UserNumber, NewNewScan, procs);
                          stage := 3000;
                        end
                        else
                        if MyDesc^^.Validated or theUser.SysOp then
                        begin
                          if not AnyNewThisDir then
                          begin
                            AnyNewThisDir := true;
                            AnyNewFiles := true;
                            s := '--------------------------------';
                            s[0] := chr(length(curDir^^.MyFolderInfo^^.folder.FolderName));
                            SendANSIString(concat(CR, LF, ANSIToken, '4', ANSIToken, 'B', curDir^^.MyFolderInfo^^.folder.FolderName,
                              CR, LF, s, ANSIToken, 'P', CR, LF), true, procs);
                          end;
                          if l > NewNewScan then
                            NewNewScan := l;
                          HLock(handle(MyDesc));
                          tempHand := MakeList(AllGlobals, DoLong, MyDesc^^, charsPtr(Ord4(MyDesc^) + sizeOf(DescRec)),
                            theUser.scrnWidth - 1);
                          HUnLock(handle(MyDesc));
                          if tempHand <> nil then
                          begin
                            HLock(handle(tempHand));
                            PTSendListing(caller, tempHand, procs);
                            HUnLock(handle(tempHand));
                            disposHandle(handle(tempHand));
                          end;
                          disposHandle(handle(MyDesc));
                          MyDesc := nil;
                        end;
                      end;
                    end;
                  otherwise
                end;
              end;
              HUnLock(ModulePrivates^^[ModuleID]);
            end;
          end;
        XConnect:
          with OnlineUsers^^[ActiveEntry]^^do
          begin
            ModulePrivates^^[ModuleID] := NewHandleClear(sizeOf(UserVars));
            CheckErr(Memerror, 'AllocVars', procs);
            MoveHHi(ModulePrivates^^[ModuleID]);
            UserVarsHand(ModulePrivates^^[ModuleID])^^.stage := 1;
            handle(UserVarsHand(ModulePrivates^^[ModuleID])^^.Folders) := NewHandle(0);
          end;
        XDIsconnect:
          with OnlineUsers^^[ActiveEntry]^^do
          begin
            if BatchUploadProtoInfoHand <> nil then
              if BatchUploadProtoInfoHand^^.numFiles > 0 then
                for l := 1 to BatchUploadProtoInfoHand^^.numFiles do
                  if BatchUploadProtoInfoHand^^.files[l].FileRefCon <> 0 then
                  begin
                    if FileVarsHand(BatchUploadProtoInfoHand^^.files[l].FileRefCon)^^.DescText <> nil then
                      disposHandle(handle(FileVarsHand(BatchUploadProtoInfoHand^^.files[l].FileRefCon)^^.DescText));
                    disposHandle(handle(BatchUploadProtoInfoHand^^.files[l].FileRefCon));
                  end;
            if UserVarsHand(ModulePrivates^^[ModuleID])^^.DescText <> nil then
              disposHandle(handle(UserVarsHand(ModulePrivates^^[ModuleID])^^.DescText));
            if UserVarsHand(ModulePrivates^^[ModuleID])^^.MyProtos <> nil then
              disposHandle(handle(UserVarsHand(ModulePrivates^^[ModuleID])^^.MyProtos));
            disposHandle(handle(UserVarsHand(ModulePrivates^^[ModuleID])^^.Folders));
            disposHandle(ModulePrivates^^[ModuleID]);
          end;
        XShutDown:
          begin
            disposHandle(handle(DeleteBatch1));
            disposHandle(handle(DeleteBatch2));
            disposHandle(handle(List));
            disposHandle(handle(List2));
            disposHandle(handle(Search));
            disposHandle(handle(Download));
            disposHandle(handle(Upload));
            disposHandle(handle(Quit));
            disposHandle(handle(AreaChange));
            disposHandle(handle(Batch));
            disposHandle(handle(Clear));
            disposHandle(handle(Name));
            disposHandle(handle(Name2));
            disposHandle(handle(Date));
            disposHandle(handle(Popularity));
            disposHandle(handle(Long));
            disposHandle(handle(Short));
            disposHandle(handle(Short2));
            disposHandle(handle(Remove));
            disposHandle(handle(Description));
            disposHandle(handle(Keyword));
            disposHandle(handle(FileMask));
            disposHandle(handle(FileMask2));
          end;
      end;
    end;
end;

end
.
