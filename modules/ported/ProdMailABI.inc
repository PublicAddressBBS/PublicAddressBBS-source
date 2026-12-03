{Prod mail/news ABI. These records expose only fields used by this group.
 Gaps are intentional: the v0.9 SDK records are not the v1 host layout.
 Conference access security moved into its linked folder; PostSec/Flag are70/72.}
type
 PMPrompt = packed record
  PromptLine: Str255; {caller908}
  PromptLength: Integer; {1164}
  AllowChars: Str255; {1166; host reserves another256 bytes}
  reservedAllow: packed array[1422..1677] of Byte;
  AllowESCCode,FilterInput: Char; {1678,1679}
  BreakChar: Char;
  padBreak: Char;
  PromptType: Integer; {1682}
  Capitalize: Char;
  padCapitalize: Char;
  beforeAutoCount: packed array[1686..1705] of Byte;
  NumAuto: Integer; {1706}
  reservedAuto: Integer;
  AutoAccepts: array[1..100] of AcceptHand; {1710}
  curPrompt: Str255; {2110}
 end;
 PMCallerHand = ^PMCallerPtr;
 PMCallerPtr = ^PMCaller;
 PMCaller = record
  beforeUser: packed array[0..289] of Byte;
  theUser: UserRec; {290, 554 bytes}
  beforePrivate: packed array[844..855] of Byte;
  ModulePrivates: DynamPriHand; {856}
  beforeModule: packed array[860..901] of Byte;
  curModule:Integer; {902}
  savedModules:Handle; {904}
  myPrompt: PMPrompt; {908}
  beforeEditor: packed array[2366..2737] of Byte;
  editorText: CharsHandle; {2738}
  editorTextLength: Integer;
 end;
 PMUsersHand=^PMUsersPtr;
 PMUsersPtr=^PMUsers;
 PMUsers=array[1..99999] of PMCallerHand;
 PMHostPtr=^PMHost;
 PMHost=record
  CompatRef: LongInt;
  SystemPrefs: SystemPrefsHand;
  beforeTerms: packed array[8..13] of Byte;
  NumTerms:Integer; {14}
  Terms:Handle; {16, array of terminal handles}
  totalUsers: LongInt; {20}
  shortUserList: SearchUserHand; {24}
  numUsersOnline: Integer; {28}
  OnlineUsers: PMUsersHand;
  beforeModules: packed array[34..41] of Byte;
  Modules: ModuleArrHand;
  beforeVolume: packed array[46..75] of Byte;
  AppVRefNum: Integer;
  GenericVRef: Integer;
  filesDir,ModuleDir,logsDir,driversDir,EMailDir,AppDir,ProtoDir,GenericDir: LongInt;
  RootDir,EMailAttachDir: LongInt;
  beforeMessage: packed array[120..151] of Byte;
  Message: Integer;
  Incoming,IncomingSize: LongInt;
  IncomingType: OSType;
  ModuleID,CModuleID,ProcessMode,ActiveEntry,CActiveEntry: Integer;
  beforeProcs: packed array[176..273] of Byte;
  Procs: ProcArray;
 end;
 PMWordPtr=^Integer;
{v1 GetDirID updates the volume as well as the directory ID.}
function PMGetDirID(name:Str255; var volume:Integer; parent:LongInt;
                   var directory:LongInt; procs:ProcArray):OSErr;
inline $205F,$2068,$036C,$4E90;
procedure PMNewsDefaults(conf:ConfHand);
var life:PMWordPtr;
begin
 {Original Prod creates news with only these two explicit defaults.
  ConfOp and inherited access settings are left to the host.}
 conf^^.MaxMsgs:=10;
 life:=PMWordPtr(LongInt(conf^)+76);life^:=60
end;

{Host CODE1$26260: first enabled XINF with this module type; failure leaves ID.}
function PMFindModuleByType(kind:OSType;var moduleID:Integer;procs:ProcArray):Boolean;
inline $205F,$2068,$0414,$4E90;

procedure PMCopyString(source,destination:Ptr;maximum:Integer);
var count:Integer;
begin
 count:=source^;if count<0 then count:=count+256;
 if count>maximum then count:=maximum;
 BlockMove(Ptr(LongInt(source)+1),Ptr(LongInt(destination)+1),count);
 destination^:=count
end;

type
 PMProtoItem=packed record
  Name:Str255;
  ProtoID,SubProtoID:Integer;
  capabilityBits:Integer; {Original packed capability word at 260.}
  Selector:Char;
  Reserved:Char;
 end;
 PMProtoHand=^PMProtoPtr;
 PMProtoPtr=^PMProtoArray;
 PMProtoArray=array[1..99999] of PMProtoItem;
 PMHandlePtr=^Handle;
function PMCallerFlag(user:PMCallerPtr;offset:LongInt):Boolean;
var p:Ptr;
begin p:=Ptr(LongInt(user)+offset);PMCallerFlag:=p^<>0 end;
function PMTransfer(user:PMCallerPtr;offset:LongInt):ProtoInfHand;
var p:PMHandlePtr;
begin p:=PMHandlePtr(LongInt(user)+offset);PMTransfer:=ProtoInfHand(p^) end;
function PMTransferFailed(user:PMCallerPtr;offset:LongInt):Boolean;
var transfer:Handle;p:Ptr;
begin
 transfer:=Handle(PMTransfer(user,offset));p:=Ptr(LongInt(transfer^)+152);
 PMTransferFailed:=p^<>0
end;
procedure PMSetByte(base:Ptr;offset:LongInt;value:Integer);
var p:Ptr;
begin p:=Ptr(LongInt(base)+offset);p^:=value end;
procedure PMStartRepeating(procs:ProcArray);inline $205F,$2068,$0410,$4E90;
procedure PMInputNumber(prompt,allowed:Str255;minimum,maximum:LongInt;
 filterIt,CRBefore:Boolean;procs:ProcArray);inline $205F,$2068,$00A4,$4E90;
function PMWhichProtocol(key:Char;count:Integer;protocols:PMProtoHand):Integer;
var i:Integer;
begin
 {Email $04B4 and SendMail $07A0 scan the whole list. Duplicate selector
  characters deliberately select the last matching protocol.}
 PMWhichProtocol:=0;
 for i:=1 to count do
  if protocols^^[i].Selector=key then PMWhichProtocol:=i
end;
