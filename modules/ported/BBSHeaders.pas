unit BBSHeaders;

interface

const
  CompatReference = 12;
  XUserActive = 6;
  ANSIToken = #$1A;

type
  ProcArray = packed array[0..148] of Pointer;
  UserInfoPtr = ^UserInfo;
  UserInfoHandle = ^UserInfoPtr;
  UserInfo = packed record
    BeforePauseCRs: array[0..2939] of Byte;
    PauseCRs: SmallInt
  end;
  OnlineUsersPtr = ^OnlineUsersArray;
  OnlineUsersHandle = ^OnlineUsersPtr;
  OnlineUsersArray = packed array[1..32767] of UserInfoHandle;
  allGlobalsPtr = ^allGlobalsRec;
  allGlobalsRec = packed record
    CompatRef: SmallInt;
    BeforeOnlineUsers: array[2..27] of Byte;
    OnlineUsers: OnlineUsersHandle;
    BeforeMessage: array[32..147] of Byte;
    Message: SmallInt;
    BeforeActiveEntry: array[150..167] of Byte;
    ActiveEntry: SmallInt;
    BeforeProcs: array[170..269] of Byte;
    Procs: ProcArray
  end;

procedure PausePrompt(constref Text: ShortString; constref Procs: ProcArray);
  cdecl; external name 'pa_pause_prompt';
procedure popModule(constref Procs: ProcArray);
  cdecl; external name 'pa_pop_module';

implementation

end.
