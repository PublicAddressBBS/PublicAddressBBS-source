unit PAPost;
{PA filename: Post}
{PA keyword: POST}
{PA host: v1.0b4d6}
{PA code name: Post}
interface
uses ClassicSDK,BBSHeaders;
procedure Main(globals:Ptr);
implementation
{$I PostingABI.inc}

function Stage(user:Ptr;host:PostingHostPtr):PLong;
begin Stage:=L(H(user,856)^^,LongInt(host^.moduleID-1)*4) end;

{This slot stores a phase number directly, not a movable handle. No
 XUserInit/XUserDispose allocation or preferences lifecycle exists in Post.}
procedure AskRecipient(procs:ProcArray);
begin
    DoCR(1,procs);
    InputString(Concat(chr(26),'7Address message to whom? ',chr(26),'P[',
        chr(26),'7RETURN',chr(26),'P=',chr(26),'7All',chr(26),'P] : '),
        '',40,WrapType(2),false,false,false,false,true,chr(0),procs)
end;

{Original Main $0204, phase handlers $025E,$03F4,$05B8,$064A,$0694,
 $06C2,$07F2,$081C,$08B0. Each invocation performs exactly one phase.}
procedure Main(globals:Ptr);
var host:PostingHostPtr;user,context,conference:Ptr;
    found:UserRec;security:SecLevHand;input,canonical,correction:Str255;
    flag,bitNumber,i,difference:Integer;flagByte:LongInt;
    flagSet,denied,written:Boolean;now,compensation:LongInt;
begin
    host:=PostingHostPtr(globals);
    if host^.signature<>$0100B002 then exit(Main);
    if host^.event<>6 then exit(Main);
    user:=Caller(host); HLock(H(user,3736)^);context:=H(user,3736)^^;
    case Stage(user,host)^ of
        0:begin
            conference:=H(context,4)^^;
            flag:=W(conference,72)^;bitNumber:=flag-1;
            {Preserve the original eager BTST, including its unsigned word
             shift for flag zero. The denial is low security AND (no flag
             requirement OR flag present), not the usual ACL expression.
             These are AccessSec/AccessFlag at70/72; the separate posting
             fields are74/76 and are not read by this original module.}
            flagByte:=BitAnd(LongInt(bitNumber),65535) div 8+512;
            flagSet:=BitAnd(At(user,flagByte)^,BitShift(1,BitAnd(bitNumber,7)))<>0;
            denied:=(W(conference,70)^>W(user,510)^) and ((flag=0) or flagSet);
            if denied then begin
                SendANSIString(Concat(chr(26),'P',chr(13),chr(10),chr(10),chr(26),
                    '2',chr(26),'BSorry, you do not have access to post in this message base.',
                    chr(26),'P'),true,host^.procs);
                Stage(user,host)^:=8
            end else if L(context,422)^<1 then begin
                AskRecipient(host^.procs);Stage(user,host)^:=1
            end else begin
                if At(context,426)^=0 then
                    if FindUserByNum(L(context,422)^,found,host^.procs) then
                        StoreText(At(context,426),found.handle,59);
                Stage(user,host)^:=2
            end
        end;
        1:begin
            input:=TextAt(At(user,2110));
            if input='' then begin
                SendANSIString('All',false,host^.procs);
                L(context,422)^:=0;StoreText(At(context,426),'All',59)
            end else begin
                if FindUser(input,found,host^.procs) then begin
                    canonical:=found.handle;
                    if canonical<>input then begin
                        correction:='';
                        for i:=1 to Length(input) do correction:=Concat(correction,chr(8));
                        correction:=Concat(correction,canonical);
                        difference:=Length(input)-Length(canonical);
                        if difference>0 then begin
                            if (difference>2) and (At(user,523)^<>0) then
                                correction:=Concat(correction,chr(27),'[K')
                            else for i:=1 to difference do correction:=Concat(correction,' ')
                        end;
                        StoreText(At(user,2110),canonical,255);
                        SendANSIString(correction,false,host^.procs)
                    end;
                    L(context,422)^:=found.UserNumber
                end else L(context,422)^:=-1;
                {Use the possibly canonicalized live input after output.}
                StoreText(At(context,426),TextAt(At(user,2110)),59)
            end;
            Stage(user,host)^:=2
        end;
        2:begin
            if At(context,298)^=0 then begin
                DoCR(1,host^.procs);
                InputBGColorString(Concat('Title: ',chr(26),'B'),'',50,WrapType(2),
                    false,false,false,false,true,chr(0),5,host^.procs);
                Stage(user,host)^:=3
            end else Stage(user,host)^:=4
        end;
        3:begin
            input:=TextAt(At(user,2110));
            if input='' then Stage(user,host)^:=8
            else begin StoreText(At(context,298),input,50);Stage(user,host)^:=4 end
        end;
        4:begin
            GetDateTime(L(context,0)^);
            EnterEditor(host^.procs);Stage(user,host)^:=5
        end;
        5:begin
            GetDateTime(now);
            if H(user,2738)^=nil then Stage(user,host)^:=8
            else begin
                Stage(user,host)^:=7;
                security:=GetSecurity(W(user,510)^,host^.procs);
                if security<>nil then begin
                    {This is posting credit compensation, not a time refund.
                     Host GiveCredits persists it to the owning user account.}
                    if At(Ptr(security^),42)^<>0 then begin
                        compensation:=((now-L(context,0)^)*W(Ptr(security^),44)^) div 60;
                        GiveCredits(compensation,L(user,290)^,host^.procs)
                    end;
                    conference:=H(context,4)^^;
                    if (At(conference,38)^<>0) and (At(conference,128)^=0) and
                       (At(Ptr(security^),3)^<>0) then begin
                        YesOrNo(Concat(chr(26),'3Anonymous ',chr(26),'P[',chr(26),
                            '3',chr(26),'By',chr(26),'P/',chr(26),'3',chr(26),
                            'BN',chr(26),'P]? '),false,host^.procs);
                        Stage(user,host)^:=6
                    end;
                    ReleaseResource(Handle(security))
                end
            end
        end;
        6:begin
            {Only the exact one-character Y answer sets the byte. A negative
             answer leaves it unchanged, as in the archived instructions.}
            if W(user,2110)^=$0159 then At(context,494)^:=1;
            Stage(user,host)^:=7
        end;
        7:begin
            L(context,0)^:=L(context,596)^;
            L(context,350)^:=L(user,290)^;
            StoreText(At(context,354),TextAt(At(user,294)),59);
            W(context,506)^:=W(context,620)^;
            W(host^.preferences^,86)^:=W(host^.preferences^,86)^+1;
            written:=WriteMsg(ConfHand(H(context,4)^),CharsHandle(H(user,2738)^),
                MsgHeaderPtr(At(context,298))^,host^.procs);
            {WriteMsg borrows the editor handle. Dispose it even when the
             write fails; the original deliberately ignores its result.}
            DisposeHandle(H(user,2738)^);H(user,2738)^:=nil;
            Stage(user,host)^:=8
        end;
        8:begin
            L(context,0)^:=L(context,596)^;
            for i:=0 to 285 do At(context,298+i)^:=0;
            Stage(user,host)^:=0;PopModule(host^.procs)
        end
    end;
    HUnlock(H(user,3736)^)
end;
end.
