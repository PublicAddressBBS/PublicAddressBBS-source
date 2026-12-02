unit PALogin;

{Copyright ©1992-1994, Colen Garoutte-Carson}
{All Rights Reserved.}

{This source code may be modified and distributed freely, but only for use with}
{Public Address BBS Software}

interface
uses
	ClassicSDK, BBSHeaders;

procedure MAIN (AllGlobals: allGlobalsPtr);

implementation

type
	UserVarsHand = ^UserVarsPtr;
	UserVarsPtr = ^UserVars;
	UserVars = record
			stage: integer;
			dummy: boolean;
			attempts: integer;
			ConnectTicks: longint;
		end;

procedure MAIN (AllGlobals: allGlobalsPtr);
	var
		x: integer;
	begin
		with AllGlobals^ do
			if CompatRef = CompatReference then
				case Message of
					XConnect:
						with OnlineUsers^^[ActiveEntry]^^ do
							begin
								ModulePrivates^^[ModuleID] := NewHandleClear(sizeOf(UserVars));
								CheckErr(Memerror, 'AllocVars', procs);
								MoveHHi(ModulePrivates^^[ModuleID]);
								UserVarsHand(ModulePrivates^^[ModuleID])^^.stage := 1;
							end;
					XUserActive:
						with OnlineUsers^^[ActiveEntry]^^ do
							begin
								HLock(ModulePrivates^^[ModuleID]);
								with UserVarsHand(ModulePrivates^^[ModuleID])^^ do
									begin
										case stage of
											1:
												begin
													if LocalLogon then
														stage := 4
													else
														begin
															ConnectTicks := tickCount;
															stage := 2;
														end;
												end;
											2:
												begin
													if UserParseBufPos > 0 then
														for x := 0 to UserParseBufPos - 1 do
															if (UserParseBuffer^^[x] = chr(ESC)) or (UserParseBuffer^^[x] = CR) then
																begin
																	stage := 4;
																	leave;
																end;
													if (tickCount > ConnectTicks + 600) then
														stage := 4;
												end;
{3: }
{begin}
{ClearScreen(procs[ClearScreenP]);}
{doCR(1, procs[doCRP]);}
{InputString('Press RETURN: ', chr(0), 1, dontWrap, false, false, false, false, true, chr(0), procs);}
{stage := 4;}
{end;}
											4:
												begin
													ClearScreen(procs);
													ListTextFile('Welcome', AppVRefNum, filesDir, false, procs);
													stage := 5;
												end;
											5:
												begin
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
														stage := 11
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
																	stage := 6;
																end;
														end;
												end;
											9:
												begin
													doCR(1, procs);
													DoCallLogon := true;
													if Link(1, 0, procs) <> noErr then
														begin
															SendANSIString(concat(CR, LF, LF, LF, 'Sorry, there was an error linking.'), true, procs);
															disconnect(procs);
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