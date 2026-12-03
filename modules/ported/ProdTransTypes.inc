type
  {Production protocol queue: the surviving SDK predates four inserted bytes.
  Files begin at320, count at284; completion scans every row and tests FileGood.}
  PTInfoHand =^PTInfoPtr;
  PTInfoPtr =^PTInfo;
  PTInfo = packed record
    beforeCount: packed array[0..283] of Byte;
    NumFiles: Integer;
    beforeFiles: packed array[286..319] of Byte;
    Files: array[1..1] of FilesRec;
  end;
  {Production transfer ABI. The historical compatibility SDK remains unchanged.
  Folder access belongs to the folder record; transfer permissions remain in
  the transfer configuration. Byte flags are explicit to avoid MPW bit packing.}
  PTAccept = record
    TheChar: Integer;
    DisplayWord, MakePrompt: Str255
  end;
  PTAcceptPtr =^PTAccept;
  PTAcceptHand =^PTAcceptPtr;
  PTProto = packed record
    Name: Str255;
    ProtoID, SubProtoID, capabilities: Integer;
    selector, pad: Char
  end;
  PTProtoArray = array[1..9999] of PTProto;
  PTProtoPtr =^PTProtoArray;
  PTProtoHand =^PTProtoPtr;
  PTFolderHand =^PTFolderPtr;
  PTFolderPtr =^PTFolder;
  PTFolder = record
    Folder: SingleFolderRec;
    AccessFlag, AccessSL: Integer;
    NextFolder, PreviousFolder: PTFolderHand;
    FolderVars: Handle
  end;
  PTTransHand =^PTTransPtr;
  PTTransPtr =^PTTrans;
  PTTrans = record
    theDir: DirLocInfoRec;
    DirOp: longint;
    UploadSL: integer;
    UploadFlag: integer;
    DownloadSL: integer;
    DownloadFlag: integer;
    FreeDownloads: boolean;
    MinAge: integer;
    FileNameLength: integer;
    MyFolderInfo: PTFolderHand;
    DescFileRef: integer;
    NumFiles: longint;
    UseMacBNameInUploadDesc: boolean;
    IgnorMacBinary: boolean;
    NameIndexFileRef: integer;
    DateIndexFileRef: integer;
    PopularityIndexFileRef: integer;
    NewScanFileRef: integer;
    RequireValidation: boolean;
    WhenOpened: longint;
    isOpened: boolean;
    DontMaint: boolean;
  end;
  PTPrompt = packed record
    Promptline: Str255;
    PromptLength: Integer;
    AllowChars: Str255;
    reserved514: packed array[514..769] of Byte;
    AllowESCCode, FilterInput, BreakChar, pad773: Char;
    PromptType: Integer;
    Capitalize, smartCaps, NumberPrompt, pad779: Char;
    HighNum, LowNum: LongInt;
    Replace, pad789, wrap, wrapped, invisible, background: Char;
    bgColor: Integer;
    LockAutos, pad797: Char;
    numAuto, pad800: Integer;
    autoAccepts: array[1..100] of PTAcceptHand;
    curPrompt, excess: Str255;
  end;
  PTUserHand =^PTUserPtr;
  PTUserPtr =^PTUser;
  PTUser = packed record
    beforeUser: packed array[0..289] of Byte;
    theUser: UserRec;
    beforeLocal: packed array[844..853] of Byte;
    LocalLogon: Char;
    pad855: Char;
    ModulePrivates: DynamPriHand;
    reserved860: LongInt;
    InBufferLength: LongInt;
    beforeModule: packed array[868..901] of Byte;
    curModule: Integer;
    savedModules: Handle;
    myPrompt: PTPrompt;
    beforeEditor: packed array[2622..2737] of Byte;
    editorText: charsHandle;
    editorTextLength: Integer;
    beforeTransfers: packed array[2744..3717] of Byte;
    DownloadProtoInfoHand, UploadProtoInfoHand, BatchDownloadProtoInfoHand, BatchUploadProtoInfoHand: PTInfoHand;
  end;
  PTUsers = array[1..9999] of PTUserHand;
  PTUsersPtr =^PTUsers;
  PTUsersHand =^PTUsersPtr;
  PTHostPtr =^PTHost;
  PTHost = record
    CompatRef: LongInt;
    SystemPrefs: SystemPrefsHand;
    beforeTotals: packed array[8..19] of Byte;
    totalUsers: LongInt;
    shortUserList: SearchUserHand;
    numUsersOnline: Integer;
    OnlineUsers: PTUsersHand;
    beforeAppRes: packed array[34..65] of Byte;
    AppRes: Integer;
    beforeVol: packed array[68..75] of Byte;
    AppVRefNum, GenericVRef: Integer;
    filesDir, ModuleDir, logsDir, driversDir, emailDir, AppDir, ProtoDir, GenericDir, RootDir, EMailAttachDir: LongInt;
    beforeFolders: packed array[120..137] of Byte;
    FolderInfoList, LastFolder: PTFolderHand;
    AllFlags: FlagHand;
    inBackground: Boolean;
    Message: Integer;
    Incoming, IncomingSize: LongInt;
    IncomingType: OSType;
    ModuleID, CModuleID, ProcessMode, ActiveEntry, CActiveEntry: Integer;
    MyPort: PortRouting;
    PromptFilters: array[1..10] of ProcPtr;
    PromptPrivs: array[1..10] of Handle;
    Procs: ProcArray;
  end;
