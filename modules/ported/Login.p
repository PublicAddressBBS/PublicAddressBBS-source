unit PALogin;
{PA host: v1.0b4d6}

{Copyright ©1992-1994, Colen Garoutte-Carson}
{All Rights Reserved.}

{This source code may be modified and distributed freely, but only for use with}
{Public Address BBS Software}

interface
uses
ClassicSDK, BBSHeaders;

{$I ProdNavigationTypes.inc}

procedure MAIN (AllGlobals: PNGlobalsPtr);

implementation

{$I ProdNavigationCalls.inc}
{$I ProdLoginHelpers.inc}

type
UserVarsHand = ^UserVarsPtr;
UserVarsPtr = ^UserVars;
UserVars = record
  stage: integer;
  dummy: boolean;
  attempts: integer;
  ConnectTicks: longint; {retained private slot; welcome wait moved to chain}
  savedANSI: Boolean;
end;

procedure MAIN (AllGlobals: PNGlobalsPtr);
var
x: integer;
begin
  with AllGlobals^ do
  if CompatRef = $0100B002 then
  case Message of
    XConnect:
    with OnlineUsers^^[ActiveEntry]^^ do
    begin
      ModulePrivates^^[ModuleID] := NewHandleClear(sizeOf(UserVars));
      CheckErr(Memerror, 'AllocVars', procs);
      MoveHHi(ModulePrivates^^[ModuleID]);
      UserVarsHand(ModulePrivates^^[ModuleID])^^.stage := 5;
    end;
    XUserActive:
    with OnlineUsers^^[ActiveEntry]^^ do
    begin
      HLock(ModulePrivates^^[ModuleID]);
      with UserVarsHand(ModulePrivates^^[ModuleID])^^ do
      begin
        case stage of
          5:
          begin
            savedANSI := theUser.useANSI;
            SendANSIString(concat(CR, LF, LF, LF, 'Enter your user name, user number, or "NEW" if you do not have an account.'), true, procs);
            stage := 6;
          end;
          6:
          begin
            doCR(1, procs);
            InputString('USERNAME: ', '', 40, dontWrap, false, false, true, false, true, chr(0), procs);
            stage := 7;
          end;
          7:
          begin
            if myprompt.curPrompt = 'NEW' then
            begin
              stage := 11;
              if not PNLoginAllowsNew(OnlineUsers^^[ActiveEntry]^) then begin
                PNLoginDenied('Sorry, this port does not accept new users.',procs);
                attempts := attempts+1;
                if attempts>2 then stage:=10 else stage:=6;
              end;
            end
            else
            begin
              if not FindUser(myprompt.curPrompt, theUser, procs) then
              begin
                attempts := attempts + 1;
                if attempts > 2 then
                stage := 10
                else
                begin
                  SendANSIString(concat(CR, LF, LF, 'Unknown User.'), true, procs);
                  stage := 6;
                end;
              end
              else
              begin
                InputString('PASSWORD: ', '', 10, dontWrap, false, false, true, false, true, '.', procs);
                stage := 8;
              end;
            end;
          end;
          8:
          begin
            if myprompt.curPrompt = theUser.password then
            stage := 9
            else
            begin
              attempts := attempts + 1;
              if attempts > 2 then
              stage := 10
              else
              begin
                SendANSIString(concat(CR, LF, LF, 'Incorrect password.  Please try again.'), true, procs);
                {Clear the loaded account before asking for another identity.}
                PNLoginReset(theUser,savedANSI);
                stage := 6;
              end;
            end;
          end;
          9:
          begin
            if not PNLoginAdmits(OnlineUsers^^[ActiveEntry]^) then begin
              PNLoginDenied('Sorry, you are restricted from logging in on this port.',procs);
              disconnect(procs);
            end else begin
              doCR(1, procs);
              DoCallLogon := true;
              if Link(1, 0, procs) <> noErr then
              begin
                SendANSIString(concat(CR, LF, LF, LF, 'Sorry, there was an error linking.'), true, procs);
                disconnect(procs);
              end;
            end;
          end;
          10:
          begin
            SendANSIString(concat(CR, LF, LF, LF, LF, 'Too many tries.', CR, LF, 'If you have forgotten your name or password, contact the sysop.'), true, procs);
            disconnect(procs);
          end;
          11:
          begin
            if Link(2, 0, procs) <> noErr then
            begin
              SendANSIString(concat(CR, LF, LF, LF, 'Sorry, there was an error linking to the new user module.'), true, procs);
              disconnect(procs);
            end;
          end;
          otherwise
        end;
      end;
      HUnLock(ModulePrivates^^[ModuleID]);
    end;
    XDisconnect:
    disposHandle(OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID]);
  end;
end;

end.
