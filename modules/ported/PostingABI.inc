{Post/Post Reply share the Message Base owner's 882-byte context. They do
 not allocate it or install callbacks. All pointers below are caller-local;
 another caller may enter the same module while the editor is running.}
type
    PWord = ^Integer;
    PLong = ^LongInt;
    PHandle = ^Handle;
    PPointer = ^Ptr;
    PostingHost = record
        signature: LongInt;
        preferences: Handle;
        gap08: packed array[8..29] of Byte;
        users: Handle;
        gap22: packed array[34..151] of Byte;
        event: Integer;
        gap9A: packed array[154..165] of Byte;
        moduleID: Integer;
        gapA8: packed array[168..171] of Byte;
        entry: Integer;
        gapAE: packed array[174..273] of Byte;
        procs: ProcArray;
    end;
    PostingHostPtr = ^PostingHost;
function At(p:Ptr; offset:LongInt):Ptr;
begin At:=Ptr(LongInt(p)+offset) end;
function W(p:Ptr; offset:LongInt):PWord;
begin W:=PWord(At(p,offset)) end;
function L(p:Ptr; offset:LongInt):PLong;
begin L:=PLong(At(p,offset)) end;
function H(p:Ptr; offset:LongInt):PHandle;
begin H:=PHandle(At(p,offset)) end;
function Caller(host:PostingHostPtr):Ptr;
begin Caller:=H(host^.users^,LongInt(host^.entry-1)*4)^^ end;
function TextAt(p:Ptr):Str255;
var s:Str255; n:Integer;
begin n:=p^;if n<0 then n:=n+256;BlockMove(p,@s,n+1);TextAt:=s end;
procedure StoreText(p:Ptr;s:Str255;maximum:Integer);
begin
    if Length(s)>maximum then s:=Copy(s,1,maximum);
    {The original bounded copy leaves unused tail bytes untouched.}
    BlockMove(@s,p,Length(s)+1)
end;
procedure InvokeRebuild(globals:Ptr; routine:ProcPtr);
inline $205F,$4E90;
