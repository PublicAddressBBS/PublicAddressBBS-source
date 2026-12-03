{Production InputNumber takes 32-bit bounds, unlike the archived SDK.}
procedure PNInputNumber(prompt,allowed:Str255;low,high:LongInt;
                       filterIt,CRBefore:Boolean;procs:ProcArray);
inline $205F,$2068,$00A4,$4E90;

{Host CODE1 $26260: first enabled matching XINF type; result ID untouched on miss.}
function PNFindModuleByType(kind:OSType;var moduleID:Integer;
                            procs:ProcArray):Boolean;
inline $205F,$2068,$0414,$4E90;

{The production compiler copied four bytes for each two-character dimension
 literal. Preserve its trailing byte as well as the logical Pascal text:
 Defaults $458/$466 and $50E/$51C; the New User dimension prompts do the same.}
procedure PNPreserveDimensionTails(auto:AcceptHand);
type TailByte=packed record value:Byte end; TailPtr=^TailByte;
var tail:TailPtr;p:Ptr;
begin
 p:=Ptr(auto^);tail:=TailPtr(LongInt(p)+5);tail^.value:=8;
 tail:=TailPtr(LongInt(p)+261);tail^.value:=152
end;
