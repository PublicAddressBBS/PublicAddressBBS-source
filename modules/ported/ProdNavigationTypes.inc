{v1.0b4d6 ABI view. Deliberately local: historical SDK declarations remain unchanged.
 Byte gaps are packed; named members start at the original host offsets.}
type
 PNPrompt = record
   reserved908: packed array[908..1705] of Byte;
   numAuto: Integer; alignment1708: Integer;
   autoAccepts: array[1..100] of AcceptHand;
   curPrompt: Str255;
 end;
 PNUserPtr = ^PNUser;
 PNUserHand = ^PNUserPtr;
 PNUser = record
   reserved0: packed array[0..289] of Byte;
   theUser: UserRec;
   reserved844: packed array[844..855] of Byte;
   ModulePrivates: DynamPriHand;
   reserved860: packed array[860..895] of Byte;
   DontGiveCredits, DoCallLogon, LoggedOn, ChatCallOn: Boolean;
   UserDisable: Boolean; curModule: Integer; savedModules: Handle;
   myPrompt: PNPrompt;
 end;
 PNUsersPtr = ^PNUsers;
 PNUsersHand = ^PNUsersPtr;
 PNUsers = array[1..99999] of PNUserHand;
 PNGlobalsPtr = ^PNGlobals;
 PNGlobals = record
   CompatRef: LongInt;
   SystemPrefs: SystemPrefsHand;
   reserved8: packed array[8..27] of Byte;
   numUsersOnline: Integer;
   OnlineUsers: PNUsersHand;
   reserved34: packed array[34..39] of Byte;
   NumModules: Integer; Modules: ModuleArrHand; ModuleIndex: NameIndexHand;
   reserved50: packed array[50..75] of Byte;
   AppVRefNum: Integer; GenericVRef: Integer;
   filesDir,ModuleDir,logsDir: LongInt;
   reserved92: packed array[92..145] of Byte;
   AllFlags: FlagHand;
   inBackground: Boolean;
   Message: Integer;
   Incoming,IncomingSize: LongInt; IncomingType: OSType;
   ModuleID,CModuleID,ProcessMode,ActiveEntry: Integer;
   reserved174: packed array[174..273] of Byte;
   procs: ProcArray;
 end;
