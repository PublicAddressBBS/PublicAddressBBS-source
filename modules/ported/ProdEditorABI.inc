{Production terminal-aware ANSI calls, not the historical SDK declarations.}
function PECurrentANSI(terminal:Ptr;procs:ProcArray):ANSIChar;inline $205F,$2068,$0350,$4E90;
procedure PEDiffANSI(oldColor,newColor:ANSIChar;s:StringPtr;terminal:Ptr;procs:ProcArray);inline $205F,$2068,$0358,$4E90;
function PEFixColor(color:ANSIChar;s:Str255;terminal:Ptr;procs:ProcArray):ANSIChar;inline $205F,$2068,$035C,$4E90;
function PEWordWrap(raw:charsPtr;size:LongInt;width:Integer;procs:ProcArray):charsPtr;inline $205F,$2068,$03DC,$4E90;
function PEOpenFile(name:Str255;vol:Integer;dir:LongInt;var ref:Integer;permissions:Integer;procs:ProcArray):OSErr;inline $205F,$2068,$03E8,$4E90;
function PEGetProtos(uploading,batch:Boolean;count:Ptr;procs:ProcArray):PEProtoHand;inline $205F,$2068,$0264,$4E90;

function PEGetDrive(name:StringPtr;vol:Ptr;useNum:Boolean;procs:ProcArray):OSErr;inline $205F,$2068,$0194,$4E90;

procedure PESetFlag(caller:PEUserPtr;offset:LongInt);
var p:Ptr;
begin p:=Ptr(LongInt(caller)+offset);p^:=1 end;

{The original bounded-copy helper writes only length plus data, preserving
 bytes beyond the logical string. MPW fixed-capacity assignments do not.}
procedure PECopy(source,destination:StringPtr;maximum:Integer);
var n:Integer;
begin
 n:=Length(source^);if n>maximum then n:=maximum;
 BlockMove(source,destination,n+1);destination^[0]:=Chr(n)
end;

function PECountChars(text:Ptr;offset,size:Integer;lineBreaks:Ptr;procs:ProcArray):Integer;inline $205F,$2068,$00C8,$4E90;
