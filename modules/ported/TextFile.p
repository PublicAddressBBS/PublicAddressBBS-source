unit PATextFile;
{PA filename: Text File}
{PA host: v1.0b4d6}
interface
uses ClassicSDK, BBSHeaders;
{$I ProdDisplayTypes.inc}
procedure Main(host:PDHostPtr);
implementation
{$I ProdDisplayABI.inc}
type TextByte=packed record value:Byte end;TextBytePtr=^TextByte;
function PhaseSlot(user:Ptr;moduleID:Integer):PDLongPtr;
var slots:Handle;
begin
 slots:=Handle(PDLongPtr(PDAt(user,856))^);
 PhaseSlot:=PDLongPtr(PDAt(slots^,LongInt(moduleID-1)*4))
end;
procedure Main(host:PDHostPtr);
var user:Ptr;
begin
 if host^.CompatRef<>$0100B002 then exit(Main);
 if host^.Message<>XUserActive then exit(Main);
 user:=PDUser(host);
 {The module-private entry stores a phase number, not a handle. Listing
  suspends the module until the host next dispatches XUserActive. Keep the
  caller pointer, but re-read ModuleID after ListTextFile, as the original does.}
 case PhaseSlot(user,host^.ModuleID)^ of
  0:begin
   DoCR(2,host^.procs);
   ListTextFile(PDStringPtr(PDAt(user,3786))^,PDWordPtr(PDAt(user,3748))^,
                PDLongPtr(PDAt(user,3744))^,false,host^.procs);
   PhaseSlot(user,host^.ModuleID)^:=1
  end;
  1:begin
   {Host ListText marks byte2773 when space or control-C aborts output.
    Only its canonical true value suppresses the original end-of-file pause.}
   if TextBytePtr(PDAt(user,2773))^.value<>1 then begin
    DoCR(1,host^.procs);
    PausePrompt(concat(chr(26),'P',chr(26),'2[End of file]',chr(26),'P'),host^.procs)
   end;
   PhaseSlot(user,host^.ModuleID)^:=0;
   PopModule(host^.procs)
  end
 end
end;
end.
