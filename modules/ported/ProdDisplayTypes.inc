{Public Address v1.0b4d6 view used by the surviving display modules.
 The archived UserInfoRec is used only through curModule (offset902), whose
 layout is unchanged. Later prompt/terminal fields use explicit accessors.}
type
 PDHostPtr=^PDHost;
 PDHost=record
  CompatRef:LongInt;
  SystemPrefs:SystemPrefsHand;
  gap8:packed array[8..27] of Byte;
  numUsersOnline:Integer;
  OnlineUsers:OnlineUsersArrHand;
  gap34:packed array[34..41] of Byte;
  Modules:ModuleArrHand;
  ModuleIndex:NameIndexHand;
  gap50:packed array[50..75] of Byte;
  AppVRefNum:Integer;
  gap78:packed array[78..79] of Byte;
  filesDir,ModuleDir,logsDir,driversDir,emailDir,AppDir:LongInt;
  gap104:packed array[104..145] of Byte;
  AllFlags:FlagHand;
  gap150:packed array[150..151] of Byte;
  Message:Integer;
  Incoming,IncomingSize:LongInt;
  IncomingType:OSType;
  ModuleID:Integer;
  gap168:packed array[168..171] of Byte;
  ActiveEntry:Integer;
  gap174:packed array[174..273] of Byte;
  Procs:ProcArray;
 end;
 PDWordPtr=^Integer;
 PDLongPtr=^LongInt;
 PDPointerPtr=^Ptr;
 PDStringPtr=^Str255;
