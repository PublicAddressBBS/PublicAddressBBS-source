unit PADefaults;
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

type
	UserVarsHand = ^UserVarsPtr;
	UserVarsPtr = ^UserVars;
	UserVars = record
			stage: integer;
			somePass: string[10];
		end;

procedure MAIN (AllGlobals: PNGlobalsPtr);
	var
		s, z: str255;
		l: longint;
	begin
		with AllGlobals^ do
			if CompatRef = $0100B002 then
				case Message of
					XConnect:
						with OnlineUsers^^[ActiveEntry]^^ do
							begin
								ModulePrivates^^[ModuleID] := NewHandle(sizeOf(UserVars));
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
													ClearScreen(procs);
													NumToString(longint(theUser.scrnWidth), s);
													NumToString(longint(theUser.scrnHeight), z);
													SendANSIString(concat(CR, LF, '1. Screen Display   : ', concat(s, ' X ', z)), true, procs);
													if theUser.useANSI then
														s := 'ENABLED'
													else
														s := 'DISABLED';
													SendANSIString(concat(CR, LF, '2. ANSI             : ', s), true, procs);
													if theUser.pauseScreens then
														s := 'Yes'
													else
														s := 'No';
													SendANSIString(concat(CR, LF, '3. Screen Pauses    : ', s, CR, LF, '4. Password         : XXXXXXXXXX', CR, LF), true, procs);
													InputString('Change Which (Q to quit)? ', '1234Q', 1, dontWrap, true, false, true, true, true, chr(0), procs);
													stage := 3;
												end;
											3:
												begin
													if myprompt.curPrompt = '' then
														stage := 1
													else
														case myprompt.curPrompt[1] of
															'1':
																stage := 5;
															'2':
																stage := 20;
															'3':
																stage := 30;
															'4':
																stage := 40;
															'Q':
																stage := 1000;
															otherwise
																stage := 1;
														end; {case}
												end;
											5:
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
													stage := 6;
												end;
											6:
												begin
													StringToNum(myprompt.curPrompt, l);
													if l < 10 then
														l := 10;
													theUser.scrnWidth := loword(l);
													stage := 7;
												end;
											7:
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
													stage := 8;
												end;
											8:
												begin
													StringToNum(myprompt.curPrompt, l);
													if l < 5 then
														l := 5;
													theUser.scrnHeight := loword(l);
													stage := 1;
												end;
											20:
												begin
													theUser.useANSI := true;
													SendANSIString(concat(CR, LF, LF, 'NORMAL ', ANSIToken, 'FFLASHING ', ANSIToken, 'P', ANSIToken, 'BINTENSE ', ANSIToken, 'P', ANSIToken, '2COLOR', ANSIToken, 'P'), true, procs);
													YesOrNo(concat(ansitoken, '3Is the above line styled as indicated (Do you have ANSI) ', ansitoken, 'P[', ansitoken, '3', ansitoken, 'BY', ansitoken, 'P/', ansitoken, '3', ansitoken, 'Bn', ansitoken, 'P]? '), true, procs);
													stage := 21;
												end;
											21:
												begin
													if myprompt.curPrompt = 'N' then
														theUser.useANSI := false;
													stage := 1;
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
													stage := 1;
												end;
											40:
												begin
													doCR(1, procs);
													InputString('Enter old password: ', '', 10, dontWrap, false, false, true, true, true, 'X', procs);
													stage := 41;
												end;
											41:
												begin
													if myprompt.curPrompt <> theUser.password then
														begin
															SendANSIString(concat(CR, LF, LF, 'Sorry, incorrect password.', CR, LF, LF), true, procs);
															stage := 1;
														end
													else
														stage := 42;
												end;
											42:
												begin
													doCR(1, procs);
													InputString('Enter new password: ', '', 10, dontWrap, false, false, true, true, true, 'X', procs);
													stage := 43;
												end;
											43:
												begin
													if length(myprompt.curPrompt) < 3 then
														begin
															SendANSIString(concat(CR, LF, LF, 'Password must be 3-10 characters.'), true, procs);
															stage := 32;
														end
													else
														begin
															{MPW Copy does not clamp an oversized count like the original helper.}
if length(myprompt.curPrompt)<=10 then somePass:=myprompt.curPrompt
else somePass := copy(myprompt.curPrompt, 1, 10);
															stage := 44;
														end;
												end;
											44:
												begin
													doCR(1, procs);
													InputString('Enter it again to make sure: ', '', 10, dontWrap, false, false, true, true, true, 'X', procs);
													stage := 45;
												end;
											45:
												begin
													if myprompt.curPrompt <> somePass then
														begin
															SendANSIString(concat(CR, LF, LF, 'Sorry, the passwords do not match.', CR, LF, LF), true, procs);
															stage := 1;
														end
													else
														stage := 46;
												end;
											46:
												begin
													theUser.password := somePass;
													SendANSIString(concat(CR, LF, LF, 'Password accepted.', CR, LF, LF), true, procs);
													stage := 1;
												end;
											1000:
												begin
													doCR(1, procs);
													stage := 1;
													popModule(procs);
												end;
											otherwise
										end;
									end;
								HUnLock(ModulePrivates^^[ModuleID]);
							end;
					XDisconnect:
						disposHandle(OnLineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID]);
				end;
	end;

end.
