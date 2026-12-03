unit PANewUser;
{PA host: v1.0b4d6}
{PA filename: New User}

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

type
	UserVarsHand = ^UserVarsPtr;
	UserVarsPtr = ^UserVars;
	UserVars = record
			stage: integer;
			attempts: integer;
			timing: DateTimeRec;
		end;

{'SEND' IMC}
	SendMailPtr = ^SendMailRec;
	SendMailRec = record
			sendTo: longint; {if zero use string to find number}
			sendToString: string[61];	{if blank, name found with sendTo number}
			toAnon: boolean;
			Title: string[51];		{if blank will prompt for one}
			ToFido: boolean;
			ToFidoZone: integer;
			ToFidoI: integer;
			ToFidoII: integer;
			AllowAnon: boolean;
			AllowFile: boolean;
		end;

procedure MAIN (AllGlobals: PNGlobalsPtr);
	var
		x, sendModule: integer;
		z, s, s1: str255;
		err: OSErr;
		l: longint;
		dummy: boolean;
		tempUser: UserRec;
		MsgHead: MsgHeaderRec;
		TheConf: ConfHand;
		MySendRec: SendMailRec;

	procedure Print (what: str255);
		begin
			with AllGlobals^ do
				begin
					doCR(1, procs);
					SendANSIString(what, true, procs);
				end;
		end;

	begin
		with AllGlobals^ do
			if CompatRef = $0100B002 then
				case Message of
					XConnect:
						begin
							onLineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID] := NewHandleClear(sizeOf(UserVars));
							CheckErr(Memerror, 'AllocVars', procs);
							MoveHHi(onLineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID]);
						end;
					XUserActive:
						with onLineUsers^^[ActiveEntry]^^ do
							begin
								HLock(ModulePrivates^^[ModuleID]);
								with UserVarsHand(ModulePrivates^^[ModuleID])^^ do
									begin
										case stage of
											0:
												begin
													attempts := 1;
													if SystemPrefs^^.closedSystem then
														begin
															ListTextFile('No New Users', AppVRefNum, filesDir, false, procs);
															stage := 50;
														end
													else
														stage := 1;
												end;
											1:
												begin
													theUser.streetAddress := '';
													theUser.zipCode := '';
													theUser.Notes := '';
													ListTextFile('New User Info', AppVRefNum, filesDir, false, procs);
													stage := 2;
												end;
											2:
												begin
													doCR(2, procs);
													if SystemPrefs^^.UseHandles then
														begin
															SendANSIString(concat(CR, LF, 'Enter your handle:'), true, procs);
															InputString('> ', '', 40, dontWrap, false, true, false, true, true, chr(0), procs);
															stage := 3;
														end
													else
														stage := 4;
												end;
											3:
												begin
													if myprompt.curPrompt = '' then
														begin
															attempts := attempts + 1;
															SendANSIString(concat(CR, LF, LF, 'You must enter something.'), true, procs);
															stage := 2;
															if attempts > 2 then
																disconnect(Procs);
														end
													else
														begin
															if not FindUser(myprompt.curPrompt, tempUser, procs) then
																begin
																	theUser.handle := myprompt.curPrompt;
																	attempts := 1;
																	stage := 4;
																end
															else
																begin
																	SendANSIString(concat(CR, LF, LF, 'That name is already in use.'), true, procs);
																	stage := 2;
																end;
														end;
												end;
											4:
												begin
													SendANSIString(concat(CR, LF, LF, 'Enter your FULL REAL name:'), true, procs);
													InputString('> ', '', 40, dontWrap, false, true, false, true, true, chr(0), procs);
													stage := 5;
												end;
											5:
												begin
													if myprompt.curPrompt = '' then
														begin
															attempts := attempts + 1;
															SendANSIString(concat(CR, LF, LF, 'You must enter something.'), true, procs);
															stage := 4;
															if attempts > 2 then
																disconnect(Procs);
														end
													else
														begin
															theUser.name := myprompt.curPrompt;
															if not SystemPrefs^^.UseHandles then
																theUser.handle := myprompt.curPrompt;
															stage := 6;
														end;
												end;
											6:
												begin
													SendANSIString(concat(CR, LF, LF, 'Enter your street address:'), true, procs);
													InputString('> ', '', 40, dontWrap, false, false, false, true, true, chr(0), procs);
													stage := 7;
												end;
											7:
												begin
													if myprompt.curPrompt = '' then
														begin
															SendANSIString(concat(CR, LF, LF, 'You must enter something.'), true, procs);
															stage := 6;
														end
													else
														begin
															theUser.streetAddress := myprompt.curPrompt;
															stage := 8;
														end;
												end;
											8:
												begin
													SendANSIString(concat(CR, LF, LF, 'Enter your city and state:'), true, procs);
													InputString('> ', '', 40, dontWrap, false, false, false, true, true, chr(0), procs);
													stage := 9;
												end;
											9:
												begin
													if myprompt.curPrompt = '' then
														begin
															SendANSIString(concat(CR, LF, LF, 'You must enter something.'), true, procs);
															stage := 8;
														end
													else
														begin
															theUser.cityState := myprompt.curPrompt;
															stage := 10;
														end;
												end;
											10:
												begin
													SendANSIString(concat(CR, LF, LF, 'Enter your zip code:'), true, procs);
													InputString('> ', 'ABCDEFGHIJKLMNOPQRSTUVWXYZ-0123456789', 10, dontWrap, false, false, true, true, true, chr(0), procs);
													stage := 11;
												end;
											11:
												begin
													if myprompt.curPrompt = '' then
														begin
															SendANSIString(concat(CR, LF, LF, 'You must enter something.'), true, procs);
															stage := 10;
														end
													else
														begin
															theUser.zipCode := myprompt.curPrompt;
															stage := 12;
														end;
												end;
											12:
												begin
													SendANSIString(concat(CR, LF, LF, 'Enter your VOICE phone number (form: XXX-XXX-XXXX):'), true, procs);
													InputPhoneNumber('> ', true, chr(0), procs);
													stage := 13;
												end;
											13:
												begin
													if (length(myprompt.curPrompt) <> 12) or (copy(myprompt.curPrompt, 4, 3) = '555') or (copy(myprompt.curPrompt, 4, 3) = '976') or (copy(myprompt.curPrompt, 1, 3) = '900') then
														begin
															SendANSIString(concat(CR, LF, LF, 'Sorry, that is an invalid phone number.'), true, procs);
															stage := 12;
														end
													else
														begin
															theUser.phone := myprompt.curPrompt;
															stage := 14;
														end;
												end;
											14:
												begin
													theUser.credits := SystemPrefs^^.newUserCredits;
													GetDateTime(theUser.firstCall);
													theUser.secLev := SystemPrefs^^.newSecLevel;
													for x := 1 to 48 do
														if SystemPrefs^^.newFlags[x] then
															theUser.flags[x] := true
														else
															theUser.flags[x] := false;
													stage := 15;
												end;
											15:
												begin
													doCR(1, procs);
													InputString('Are you male or female (m/f)? ', 'MF', 1, dontWrap, true, false, true, false, true, chr(0), procs);
													stage := 16;
												end;
											16:
												begin
													if myprompt.curPrompt = '' then
														stage := 15
													else
														begin
															if myprompt.curPrompt = 'M' then
																theUser.gender := true
															else
																theUser.gender := false;
															stage := 17;
														end;
												end;
											17:
												begin
													doCR(1, procs);
													PNInputNumber('What month were you born in (1-12)? ', '1234567890', 1, 12, false, true, procs);
													stage := 18;
												end;
											18:
												begin
													if myprompt.curPrompt = '' then
														stage := 17
													else
														begin
															StringToNum(myprompt.curPrompt, l);
															timing.month := loword(l);
															stage := 19;
														end;
												end;
											19:
												begin
													doCR(1, procs);
													PNInputNumber('What day were you born on (1-31)? ', '1234567890', 1, 31, false, true, procs);
													stage := 20;
												end;
											20:
												begin
													if myprompt.curPrompt = '' then
														stage := 19
													else
														begin
															StringToNum(myprompt.curPrompt, l);
															timing.day := loword(l);
															stage := 21;
														end;
												end;
											21:
												begin
													doCR(1, procs);
													PNInputNumber('What year were you born in? 19', '1234567890', 1, 99, false, true, procs);
													stage := 22;
												end;
											22:
												begin
													if myprompt.curPrompt = '' then
														stage := 21
													else
														begin
															StringToNum(myprompt.curPrompt, l);
															timing.year := loword(l) + 1900;
															with timing do
																begin
																	hour := 0;
																	minute := 0;
																	second := 0;
																end;
															Date2Secs(timing, theUser.born);
															stage := 23;
														end;
												end;
											23:
												begin
													doCR(1, procs);
													PNInputNumber('What is your screen width [80]? ', '1234567890', 1, 120, false, true, procs);
													myPrompt.numAuto := 1;
													myPrompt.autoAccepts[1] := acceptHand(NewHandle(SizeOf(acceptRec)));
													HNoPurge(handle(myPrompt.autoAccepts[1]));
													MoveHHi(handle(myPrompt.autoAccepts[1]));
													myPrompt.autoAccepts[1]^^.theChar := CR;
													myPrompt.autoAccepts[1]^^.DisplayWord := '80';
													myPrompt.autoAccepts[1]^^.MakePrompt := '80';
                            PNPreserveDimensionTails(myPrompt.autoAccepts[1]);
													stage := 24;
												end;
											24:
												begin
													StringToNum(myprompt.curPrompt, l);
													x := LoWord(l);
													if x < 10 then
														x := 10;
													theUser.scrnWidth := x;
													stage := 25;
												end;
											25:
												begin
													doCR(1, procs);
													PNInputNumber('What is your screen height [24]? ', '1234567890', 1, 120, false, true, procs);
													myPrompt.numAuto := 1;
													myPrompt.autoAccepts[1] := acceptHand(NewHandle(SizeOf(acceptRec)));
													HNoPurge(handle(myPrompt.autoAccepts[1]));
													MoveHHi(handle(myPrompt.autoAccepts[1]));
													myPrompt.autoAccepts[1]^^.theChar := CR;
													myPrompt.autoAccepts[1]^^.DisplayWord := '24';
													myPrompt.autoAccepts[1]^^.MakePrompt := '24';
                            PNPreserveDimensionTails(myPrompt.autoAccepts[1]);
													stage := 26;
												end;
											26:
												begin
													StringToNum(myprompt.curPrompt, l);
													x := LoWord(l);
													if x < 10 then
														x := 10;
													theUser.scrnHeight := x;
													theUser.useAnsi := true;
													stage := 27;
												end;
											27:
												begin
													SendANSIString(concat(CR, LF, LF, 'NORMAL ', ANSIToken, 'FFLASHING ', ANSIToken, 'P', ANSIToken, 'BINTENSE ', ANSIToken, 'P', ANSIToken, '2COLOR', ANSIToken, 'P'), true, procs);
													YesOrNo(concat(ansitoken, '3Is the above line styled as indicated (Do you have ANSI) ', ansitoken, 'P[', ansitoken, '3', ansitoken, 'BY', ansitoken, 'P/', ansitoken, '3', ansitoken, 'Bn', ansitoken, 'P]? '), true, procs);
													stage := 28;
												end;
											28:
												begin
													if myprompt.curPrompt = 'Y' then
														theUser.useANSI := true
													else
														theUser.useANSI := false;
													stage := 30;
												end;
											30:
												begin
													doCR(1, procs);
													YesOrNo(concat(ansitoken, '3Do you want pauses every screenful ', ansitoken, 'P[', ansitoken, '3', ansitoken, 'BY', ansitoken, 'P/', ansitoken, '3', ansitoken, 'Bn', ansitoken, 'P]? '), true, procs);
													stage := 31;
												end;
											31:
												begin
													if myprompt.curPrompt = 'Y' then
														theUser.pauseScreens := true
													else
														theUser.pauseScreens := false;
													stage := 32;
												end;
											32:
												begin
													ClearScreen(procs);
													if SystemPrefs^^.UseHandles then
														SendANSIString(concat('Handle    : ', theUser.handle, CR, LF), true, procs)
													else
														theUser.handle := theUser.name;
													SendANSIString(concat('Real Name : ', theUser.name), true, procs);
													SendANSIString(concat(CR, LF, 'Address   : ', theUser.streetAddress), true, procs);
													SendANSIString(concat(CR, LF, 'City, St  : ', theUser.cityState), true, procs);
													SendANSIString(concat(CR, LF, 'Zip Code  : ', theUser.zipCode), true, procs);
													SendANSIString(concat(CR, LF, 'Phone #   : ', theUser.phone, CR, LF), true, procs);
													YesOrNo(concat(ansitoken, '3Is this all correct ', ansitoken, 'P[', ansitoken, '3', ansitoken, 'BY', ansitoken, 'P/', ansitoken, '3', ansitoken, 'Bn', ansitoken, 'P]? '), true, procs);
													stage := 33;
												end;
											33:
												begin
													if myprompt.curPrompt = 'Y' then
														stage := 34
													else
														begin
															ClearScreen(procs);
															stage := 2;
														end;
												end;
											34:
												begin
													SendANSIString(concat(CR, LF, LF, LF, 'Enter your password now, 3-10 characters, dots will echo:'), true, procs);
													InputString('> ', '', 10, dontWrap, false, false, true, true, true, '.', procs);
													stage := 35;
												end;
											35:
												begin
													if length(myprompt.curPrompt) < 3 then
														begin
															SendANSIString(concat(CR, LF, LF, 'Minimum of 3 characters.'), true, procs);
															stage := 34;
														end
													else
														begin
															theUser.password := myprompt.curPrompt;
															SendANSIString(concat(CR, LF, 'Re-enter password for verification:'), true, procs);
															InputString('> ', '', 10, dontWrap, false, false, true, true, true, '.', procs);
															stage := 36;
														end;
												end;
											36:
												begin
													if myprompt.curPrompt <> theUser.password then
														begin
															SendANSIString(concat(CR, LF, LF, 'Passwords do not match, try again.'), true, procs);
															stage := 34;
														end
													else
														stage := 37;
												end;
											37:
												begin
													GetDateTime(theUser.lastCall);
													MakeNewUserAcct(theUser, procs);
													NumToString(theUser.UserNumber, z);
													SendANSIString(concat(CR, LF, LF, 'Your user number is :', z, CR, LF), true, procs);
													if theUser.useANSI then
														ListTextFile('Validation Feedback ANSI', AppVRefNum, filesDir, false, procs)
													else
														ListTextFile('Validation Feedback ASCII', AppVRefNum, filesDir, false, procs);
													stage := 38;
												end;
											38:
												begin
													with MySendRec do
														begin
															sendTo := 1; {if zero use string to find number}
															sendToString := '';	{if blank, name found with sendTo number}
															toAnon := false;
															Title := 'VALIDATION FEEDBACK';		{if blank will prompt for one}
															ToFido := false;
															AllowAnon := false;
															AllowFile := false;
														end;
													{Lookup is explicit in Prod; missing sender still advances stage40.}
if PNFindModuleByType('SNDM',sendModule,procs) then
  SendToModuleByID('SEND',@MySendRec,130,sendModule,procs);
													stage := 40;
												end;
											40:
												begin
													DoCallLogon := true;
													if link(1, 0, procs) <> noErr then
														begin
															SendANSIString(concat(CR, LF, LF, LF, 'Sorry, there was an error linking.'), true, procs);
															disconnect(procs);
														end;
													stage := 0;
												end;
											50:
												begin
													doCR(1, procs);
													InputString('NEWPASS: ', '', 10, dontWrap, false, false, true, false, true, '.', procs);
													stage := 51;
												end;
											51:
												begin
													if myprompt.curPrompt = SystemPrefs^^.NewUserPassword then
														begin
															attempts := 1;
															stage := 1;
														end
													else
														begin
															attempts := attempts + 1;
															if attempts > 2 then
																disconnect(procs)
															else
																begin
																	SendANSIString(concat(CR, LF, LF, 'Incorrect new user password.  Please try again.'), true, procs);
																	stage := 50;
																end;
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
