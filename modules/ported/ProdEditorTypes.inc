{Production v1.0b4d6 editor layout. Packed byte flags prevent MPW scalar
 Byte alignment from shifting the terminal and transfer fields.}
type
 PEAccept=record key:Integer;display,makePrompt:Str255 end;
 PEAcceptPtr=^PEAccept;PEAcceptHand=^PEAcceptPtr;
 PEProto=packed record name:Str255;id,subid:Integer;capabilities:Integer;selector:Char;pad:Char end;
 PEProtoArray=array[1..9999]of PEProto;PEProtoPtr=^PEProtoArray;PEProtoHand=^PEProtoPtr;
 PEPrompt=packed record
  Promptline:Str255;PromptLength:Integer;AllowChars:Str255;
  reserved514:packed array[514..769]of Byte;
  AllowESCCode,FilterInput:Char;BreakChar:Char;pad773:Char;
  promptType:Integer;Capitalize,smartCaps,NumberPrompt:Char;pad779:Char;
  HighNum,LowNum:LongInt;Replace:Char;pad789:Char;
  wrap:Char;wrapped,invisible,background:Char;bgColor:Integer;
  lock:Char;pad797:Char;numAuto:Integer;pad800:Integer;
  AutoAccepts:array[1..100]of PEAcceptHand;
  curPrompt,excess:Str255;
 end;
 PEUserPtr=^PEUser;PEUserHand=^PEUserPtr;
 PEUser=packed record
  reserved0:packed array[0..289]of Byte;theUser:UserRec;
  reserved844:packed array[844..853]of Byte;isLocal:Char;pad855:Char;
  ModulePrivates:DynamPriHand;reserved860:packed array[860..889]of Byte;
  tempNoTimeOut:Integer;reserved892:packed array[892..907]of Byte;
  myPrompt:PEPrompt;reserved2622:packed array[2622..2737]of Byte;
  editorText:charsHandle;editorTextLength:Integer;
  reserved2744:packed array[2744..3693]of Byte;terminal:Ptr;
  reserved3698:packed array[3698..3721]of Byte;uploadInfo:ProtoInfHand;
 end;
 PEUsers=array[1..999]of PEUserHand;PEUsersPtr=^PEUsers;PEUsersHand=^PEUsersPtr;
 PEHostPtr=^PEHost;
 PEHost=record
  CompatRef:LongInt;gap4:packed array[4..29]of Byte;OnlineUsers:PEUsersHand;
  gap34:packed array[34..75]of Byte;AppVRefNum:Integer;gap78:Integer;filesDir:LongInt;
  gap84:packed array[84..151]of Byte;Message:Integer;Incoming,IncomingSize:LongInt;
  IncomingType:OSType;ModuleID:Integer;gap168:LongInt;ActiveEntry:Integer;
  gap174:packed array[174..273]of Byte;procs:ProcArray;
 end;
 PEWordPtr=^Integer;PELongPtr=^LongInt;

PEANSIptr=^ANSIChar;
