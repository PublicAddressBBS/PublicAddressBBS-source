unit PACheckEMail;
{PA filename: Check EMail}

{Copyright ©1992-1994, Colen Garoutte-Carson}
{All Rights Reserved.}

{This source code may be modified and distributed freely, but only for use with}
{Public Address BBS Software}

interface
uses
	ClassicSDK, BBSHeaders;

procedure MAIN (AllGlobals: allGlobalsPtr);

implementation

procedure MAIN (AllGlobals: allGlobalsPtr);
	var
		MsgNum, Qscan: longint;
		theConf: ConfHand;
		dummy: boolean;
	begin
		with AllGlobals^ do
			if CompatRef = CompatReference then
				case Message of
					XUserActive:
						with OnlineUsers^^[ActiveEntry]^^ do
							begin
								case longint(ModulePrivates^^[ModuleID]) of
									0:
										begin
											MsgNum := 0;
											dummy := LoadConf(AppVRefNum, EMailDir, theConf, procs);
											if HasNextMsgTo(theConf, theUser.UserNumber, 0, MsgNum, procs) then
												begin
													MsgNum := MsgNum - 1;
													QScan := LoadMsgQScan(theConf, theUser.UserNumber, 0, procs);
													if HasNextNewMsgTo(theConf, theUser.UserNumber, 0, MsgNum, QScan, procs) then
														SendANSIString(concat(CR, LF, 'You have ', ANSIToken, 'Bnew', ANSIToken, 'P mail waiting.', CR, LF), true, procs)
													else
														SendANSIString(concat(CR, LF, 'You have mail waiting.', CR, LF), true, procs);
													MsgNum := 0;
													YesOrNo('Do you want to read your mail now? ', true, procs);
													longint(ModulePrivates^^[ModuleID]) := 1;
												end
											else
												popModule(procs);
										end;
									1:
										begin
											doCR(2, procs);
											if myprompt.curprompt = 'Y' then
												longint(ModulePrivates^^[ModuleID]) := 3
											else
												longint(ModulePrivates^^[ModuleID]) := 2;
										end;
									2:
										begin
											longint(ModulePrivates^^[ModuleID]) := 0;
											popModule(procs);
										end;
									3:
										begin
											longint(ModulePrivates^^[ModuleID]) := 0;
											if Link(1, 0, procs) <> noErr then
												begin
													SendANSIString(concat(CR, LF, LF, 'There was an error linking.', CR, LF), true, procs);
													popModule(procs);
												end;
										end;
									otherwise
								end;
							end;
				end;
	end;

end.