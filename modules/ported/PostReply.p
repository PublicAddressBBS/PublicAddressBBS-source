unit PAPostReply;
{PA filename: Post Reply}
{PA keyword: POSTREPLY}
{PA host: v1.0b4d6}
{PA code name: Post}
interface
uses ClassicSDK,BBSHeaders;
procedure Main(globals:Ptr);
implementation
{$I PostingABI.inc}

{Use the original International Utilities comparison, not ASCII case folding.
 The selector is IUMagString ($000A); the original Pascal helper passes the
 string data addresses and lengths to this same trap. Original helper $028E
 uses the autoPop form ADED after pushing its return address; an inline call
 has no helper return address and uses A9ED, as declared in StringCompare.p.}
function ComparePrefix(a,b:Ptr;na,nb:Integer):Integer;
inline $3F3C,$000A,$A9ED;
function SamePrefix(s,pattern:Str255):Boolean;
begin
    {The recovered compiler's Copy clamps to the available length, whereas
     this MPW runtime returns empty when asked for too many characters.}
    if Length(s)>3 then s:=Copy(s,1,3);
    SamePrefix:=ComparePrefix(At(@s,1),At(@pattern,1),Length(s),Length(pattern))=0
end;

{Original Main $0290. Link(0,0) resolves this module's KEYW 0 = POST and
 schedules the linked module; it does not synchronously run the editor.
 Populate the shared draft only after successful resolution.}
procedure Main(globals:Ptr);
var host:PostingHostPtr; user,context:Ptr; title:Str255;
begin
    host:=PostingHostPtr(globals);
    if host^.signature<>$0100B002 then exit(Main);
    if host^.event<>6 then exit(Main);
    user:=Caller(host);
    HLock(H(user,3736)^); context:=H(user,3736)^^;
    InvokeRebuild(globals,ProcPtr(L(context,614)^));
    if (L(context,596)^>0) and (L(context,596)^<=L(context,604)^) then begin
        if Link(0,0,host^.procs)=0 then begin
            L(context,422)^:=L(context,60)^;
            StoreText(At(context,426),TextAt(At(context,64)),59);
            At(context,495)^:=At(context,204)^;
            title:=TextAt(At(context,8));
            StoreText(At(context,298),title,50);
            {Both RE: and RE( suppress another prefix; preserve the latter
             historical convention as well as international comparison.}
            if not SamePrefix(title,'RE:') then
                if not SamePrefix(title,'RE(') then
                    StoreText(At(context,298),Concat('Re: ',title),50)
        end else PopModule(host^.procs)
    end else begin
        SendANSIString(Concat(chr(26),'P',chr(13),chr(10),chr(10),chr(26),
            '2',chr(26),'BNo message to reply to.',chr(26),'P'),true,host^.procs);
        PopModule(host^.procs)
    end;
    {PopModule may change host routing; unlock the saved caller's context.}
    HUnlock(H(user,3736)^)
end;
end.
