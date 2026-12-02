unit PAEditor;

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

	OneLine = string[160];

	theMsgHand = ^theMsgPtr;
	theMsgPtr = ^theMsgRec;
	theMsgRec = array[1..1] of OneLine;		{dynamically allocated as you go...}

	lineColorHand = ^lineColorPtr;
	lineColorPtr = ^lineColorRec;
	lineColorRec = packed array[1..1] of ANSIChar;

	UserVarsHand = ^UserVarsPtr;
	UserVarsPtr = ^UserVars;
	UserVars = record
			stage: integer;
			dummy: boolean;
			curLine: integer;
			curPos: longint;
			theMessage: theMsgHand;
			ReplaceLine: integer;
			lineStartColors: lineColorHand;
		end;

var
	ANSIHelp: charsHandle;
	theHelp: charsHandle;

procedure GrowHandle (theHandle: handle; howMuch: longint);
	begin
		SetHandleSize(handle(theHandle), GetHandleSize(handle(theHandle)) + howMuch);
	end;

procedure MAIN (AllGlobals: allGlobalsPtr);
	var
		x, a, b: integer;
		dummy: boolean;
		z, s: str255;
		l: longint;
		aLine: OneLine;
		aColor: ANSIChar;
	begin
		with AllGlobals^ do
			if CompatRef = CompatReference then
				begin
					case Message of
						XInitialize:
							begin
								handle(theHelp) := GetResource('TEXT', 0);
								handle(ANSIHelp) := GetResource('TEXT', 1);
							end;
						XShutDown:
							begin
								releaseResource(handle(theHelp));
								releaseResource(handle(theHelp));
							end;
						XConnect:
							with OnlineUsers^^[ActiveEntry]^^ do
								begin
									ModulePrivates^^[ModuleID] := NewHandleClear(sizeOf(UserVars));
									CheckErr(Memerror, 'AllocVars', procs);
									MoveHHi(ModulePrivates^^[ModuleID]);
									UserVarsHand(ModulePrivates^^[ModuleID])^^.stage := 1;
								end;
						XUserActive:
							begin
								with OnlineUsers^^[ActiveEntry]^^ do
									begin
										HLock(ModulePrivates^^[ModuleID]);
										with UserVarsHand(ModulePrivates^^[ModuleID])^^ do
											begin
												case stage of
													1:
														begin
															z := '|';
															for x := 2 to theUser.scrnWidth do
																if (x - 1) mod 8 = 0 then
																	z := concat(z, '|')
																else
																	z := concat(z, '=');
															SendANSIString(concat(ANSIToken, 'P', CR, LF, LF, 'Use: /S to save, /HELP for help, /ANSI for ANSI information', CR, LF, z, CR, LF, LF), true, procs);
															tempNoTimeOut := tempNoTimeOut + 1;
															theMessage := theMsgHand(NewHandle(0));
															lineStartColors := lineColorHand(NewHandle(0));
															MoveHHi(handle(theMessage));
															MoveHHi(handle(lineStartColors));
															curPos := 0;
															curLine := 1;
															aLine := '';
															if editorText <> nil then
																if editorText^ <> nil then
																	begin
																		if editorTextLength > 0 then
																			begin
																				x := 0;
																				aColor := GetCurrentANSI(procs);	{should be plain}
																				while x < editorTextLength do
																					begin
																						if editorText^^[x] = CR then
																							begin
																								GrowHandle(handle(theMessage), sizeOf(OneLine));
																								GrowHandle(handle(lineStartColors), sizeOf(ANSIChar));
																								lineStartColors^^[curLine] := aColor;
																								aColor := FixColor(aColor, aLine, procs);
																								theMessage^^[curLine] := aLine;
																								SendANSIString(concat(aLine, CR, LF), true, procs);
																								curLine := curLine + 1;
																								aLine := '';
																								if x < editorTextLength - 1 then
																									if editorText^^[x + 1] = LF then
																										x := x + 1;
																							end
																						else
																							begin
																								aLine[0] := chr(byte(aLine[0]) + 1);
																								aLine[byte(aLine[0])] := editorText^^[x];
																							end;
																						x := x + 1;
																					end;
																			end;
																		HUnLock(handle(editorText));
																		disposHandle(handle(editorText));
																		editorText := nil;
																	end;
															editorTextLength := 0;
															myprompt.excess := '';
															InputString('', '', theUser.scrnWidth, atWord, false, false, false, false, false, chr(0), procs);
															myPrompt.preserveANSIonCR := true;
															myPrompt.curPrompt := aLine;
															stage := 4;
														end;
													4:
														begin
															if copy(myprompt.curPrompt, 1, 1) = '/' then
																stage := 10
															else
																begin
																	GrowHandle(handle(theMessage), sizeOf(OneLine));
																	GrowHandle(handle(lineStartColors), sizeOf(ANSIChar));
																	lineStartColors^^[curLine] := myPrompt.MidPromptANSI;
																	theMessage^^[curLine] := myprompt.curPrompt;
{theMessage^^[curLine] := concat(myprompt.curPrompt, CR, LF);}
																	curLine := curLine + 1;
																	if myprompt.excess <> '' then
																		begin
																			myprompt.curPrompt := myprompt.excess;
																			myprompt.excess := '';
																		end
																	else
																		myprompt.curPrompt := '';
																	doCR(1, procs);
																	myprompt.UseCurrentANSIForInput := true;
																	ReprintPrompt(procs);
																end;
														end;
													10:
														begin
															z := myprompt.curPrompt;
															for x := 1 to length(z) do
																if (z[x] in ['a'..'z']) then
																	z[x] := chr(ord(z[x]) - 32);
															if z = '/S' then
																stage := 20
															else if (z = '/CLR') or (z = '/CLS') or (z = '/CLEAR') then
																stage := 30
															else if (z = '/HELP') or (z = '/?') then
																stage := 40
															else if (z = '/ANSI') then
																stage := 50
															else if (z = '/ABT') or (z = '/ABORT') then
																stage := 60
															else if (z = '/L') or (z = '/LI') then
																stage := 70
															else if (z = '/LN') then
																stage := 80
															else if (z = '/RL') then
																stage := 110
															else if (z[2] = 'R') then
																stage := 90
															else if (z[2] = 'D') then
																stage := 100
															else if (z[2] = 'C') and (z[3] = ':') then
																begin
																	z := copy(myprompt.curPrompt, 4, length(myprompt.curPrompt) - 3);
																	x := (theUser.ScrnWidth - CountChars(@z[1], 0, length(z), dummy, procs)) div 2;
																	if x > 0 then
																		for a := 1 to x do
																			z := concat(' ', z);
																	myPrompt.curPrompt := z;
																	stage := 4;
																end
															else
																begin
																	SaveANSI(procs);
																	SendANSIString(concat(CR, LF, ANSIToken, 'P', ANSIToken, '7Command not recognized.', CR, LF), true, procs);
																	RestoreANSI(procs);
																	myprompt.curPrompt := '';
																	myprompt.UseCurrentANSIForInput := true;
																	ReprintPrompt(procs);
																	stage := 4;
																end;
														end;
													20: {SAVE}
														begin
															if curLine > 1 then
																begin
																	editorText := charsHandle(NewHandle(0));
																	MoveHHi(handle(editorText));
																	curPos := 0;
																	aColor := lineStartColors^^[1];
																	for x := 1 to curLine - 1 do
																		begin
																			ANSIDifToString(aColor, lineStartColors^^[x], @s, procs);
																			theMessage^^[x] := concat(s, theMessage^^[x], CR, LF);
																			aColor := lineStartColors^^[x];
																			SetHandleSize(handle(editorText), GetHandleSize(handle(editorText)) + length(theMessage^^[x]));
																			BlockMove(@theMessage^^[x][1], @editorText^^[curPos], length(theMessage^^[x]));
																			curPos := curPos + length(theMessage^^[x]);
																		end;
																	editorTextLength := curPos;
																	NumToString(curPos, z);
																	SendANSIString(concat(CR, LF, ANSIToken, 'PSaving ', z, ' characters...', CR, LF), true, procs);
																	stage := 999;
																end
															else
																stage := 60;
														end;
													30: {CLEAR}
														begin
															SendANSIString(concat(CR, LF, ANSIToken, 'P', ANSIToken, '7Message cleared.', ANSIToken, 'P', CR, LF), true, procs);
															curLine := 1;
															SetHandleSize(handle(theMessage), 0);
															SetHandleSize(handle(lineStartColors), 0);
{theMessage^^[curLine] := '';}
															curPos := 0;
															stage := 4;
															myprompt.curPrompt := '';
															myprompt.UseCurrentANSIForInput := true;
															ReprintPrompt(procs);
														end;
													40: {HELP}
														begin
															SaveANSI(procs);
															SendANSIHandle(theHelp, 0, GetHandleSize(handle(theHelp)), true, procs);
															SendANSIString(concat(CR, LF, LF, ANSIToken, '7Continue...', CR, LF), true, procs);
															myprompt.curPrompt := '';
															RestoreANSI(procs);
															myprompt.UseCurrentANSIForInput := true;
															ReprintPrompt(procs);
															stage := 4;
														end;
													50: {ANSI}
														begin
															SaveANSI(procs);
															SendANSIHandle(ANSIHelp, 0, GetHandleSize(handle(ANSIHelp)), true, procs);
															SendANSIString(concat(CR, LF, LF, ANSIToken, '7Continue...', CR, LF), true, procs);
															myprompt.curPrompt := '';
															RestoreANSI(procs);
															myprompt.UseCurrentANSIForInput := true;
															ReprintPrompt(procs);
															stage := 4;
														end;
													60: {ABORT}
														begin
															SendANSIString(concat(CR, LF, LF, ANSIToken, 'Paborted!', CR, LF), true, procs);
															popAction(procs);
															popModule(procs);
															tempNoTimeOut := tempNoTimeOut - 1;
															stage := 1;
														end;
													70: {List}
														begin
															SaveANSI(procs);
															SendANSIString(concat(ANSIToken, 'P'), true, procs);
															if curLine > 1 then
																begin
																	for x := 1 to curLine - 1 do
																		begin
																			ANSIDifToString(GetCurrentANSI(procs), lineStartColors^^[x], @s, procs);
																			SendANSIString(concat(CR, LF, s, theMessage^^[x]), true, procs);
																		end;
																	SendANSIString(concat(CR, LF, ANSIToken, 'P', ANSIToken, '7Continue...', CR, LF), true, procs);
																end
															else
																SendANSIString(concat(CR, LF, ANSIToken, '7The message is blank...', CR, LF), true, procs);
															RestoreANSI(procs);
															myprompt.curPrompt := '';
															myprompt.UseCurrentANSIForInput := true;
															ReprintPrompt(procs);
															stage := 4;
														end;
													80: {List w/ line numbers}
														begin
															SaveANSI(procs);
															SendANSIString(concat(ANSIToken, 'P'), true, procs);
															if curline > 1 then
																begin
																	for x := 1 to curLine - 1 do
																		begin
																			NumToString(longint(x), z);
																			ANSIDifToString(GetCurrentANSI(procs), lineStartColors^^[x], @s, procs);
																			SendANSIString(concat(CR, LF, ANSIToken, 'P', z, ':', CR, LF, s, theMessage^^[x]), true, procs);
																		end;
																	SendANSIString(concat(CR, LF, ANSIToken, 'P', ANSIToken, '7Continue...', CR, LF), true, procs);
																end
															else
																SendANSIString(concat(CR, LF, ANSIToken, '7The message is blank...', CR, LF), true, procs);
															RestoreANSI(procs);
															myprompt.curPrompt := '';
															myprompt.UseCurrentANSIForInput := true;
															ReprintPrompt(procs);
															stage := 4;
														end;
													90: {Replace}
														begin
															x := length(myprompt.curPrompt);
															z := copy(myprompt.curPrompt, 3, x - 2);
															StringToNum(z, l);
															if (l = curLine - 1) then
																stage := 110
															else
																begin
																	ReplaceLine := loWord(l);
																	if (l >= curLine) or (l < 1) then
																		begin
																			SaveANSI(procs);
																			SendANSIString(concat(CR, LF, ANSIToken, 'P', ANSIToken, '7Out of range.', CR, LF), true, procs);
																			RestoreANSI(procs);
																			myprompt.curPrompt := '';
																			myprompt.UseCurrentANSIForInput := true;
																			ReprintPrompt(procs);
																			stage := 4;
																		end
																	else
																		begin
																			SaveANSI(procs);
																			ANSIDifToString(GetCurrentANSI(procs), lineStartColors^^[l], @s, procs);
																			SendANSIString(concat(CR, LF, ANSIToken, 'P', ANSIToken, '7Replacing line ', z, ':', ANSIToken, 'P', CR, LF, s), true, procs);
																			myprompt.UseCurrentANSIForInput := true;
																			InputString('', '', theUser.scrnWidth, atWord, false, false, false, false, false, chr(0), procs);
																			stage := 91;
																		end;
																end;
														end;
													91:
														begin
															theMessage^^[ReplaceLine] := myprompt.curPrompt;
															SendANSIString(concat(CR, LF, ANSIToken, 'P', ANSIToken, '7Continuing from last line...', CR, LF), true, procs);
															RestoreANSI(procs);
															InputString('', '', theUser.scrnWidth, atWord, false, false, false, false, false, chr(0), procs);
															myPrompt.preserveANSIonCR := true;
															stage := 4;
														end;
													100: {Delete}
														begin
															x := length(myprompt.curPrompt);
															z := copy(myprompt.curPrompt, 3, x - 2);
															StringToNum(z, l);
															SaveANSI(procs);
															if (l >= curLine) or (l < 1) then
																SendANSIString(concat(CR, LF, ANSIToken, 'P', ANSIToken, '7Out of range.'), true, procs)
															else
																begin
																	if l < curLine - 1 then
																		for x := l to curLine - 2 do
																			begin
																				theMessage^^[x] := theMessage^^[x + 1];
																				lineStartColors^^[x] := lineStartColors^^[x + 1];
																			end;
																	curLine := curLine - 1;
																	SetHandleSize(handle(theMessage), GetHandleSize(handle(theMessage)) - sizeOf(OneLine));
																	SetHandleSize(handle(lineStartColors), GetHandleSize(handle(lineStartColors)) - sizeOf(ANSIChar));
																	SendANSIString(concat(CR, LF, ANSIToken, 'P', ANSIToken, '7Line ', z, ' Deleted...'), true, procs);
																end;
															myprompt.curPrompt := '';
															doCR(1, procs);
															RestoreANSI(procs);
															myprompt.UseCurrentANSIForInput := true;
															ReprintPrompt(procs);
															stage := 4;
														end;
													110: {Replace last}
														begin
															SaveANSI(procs);
															if (curLine = 1) then
																SendANSIString(concat(CR, LF, ANSIToken, 'P', ANSIToken, '7The message is blank...'), true, procs)
															else
																begin
																	curLine := curLine - 1;
																	SetHandleSize(handle(theMessage), GetHandleSize(handle(theMessage)) - sizeOf(OneLine));
																	SetHandleSize(handle(lineStartColors), GetHandleSize(handle(lineStartColors)) - sizeOf(ANSIChar));
																	SendANSIString(concat(CR, LF, ANSIToken, 'P', ANSIToken, '7Replacing last line :'), true, procs)
																end;
															myprompt.curPrompt := '';
															doCR(1, procs);
															RestoreANSI(procs);
															myprompt.UseCurrentANSIForInput := true;
															ReprintPrompt(procs);
															stage := 4;
														end;
													999:
														if DoneSending(procs) then
															begin
																DisposHandle(handle(theMessage));
																DisposHandle(handle(lineStartColors));
																theMessage := nil;
																lineStartColors := nil;
																popAction(procs);
																popModule(procs);
																tempNoTimeOut := tempNoTimeOut - 1;
																stage := 1;
															end;
													otherwise
												end;
											end;
										HUnLock(ModulePrivates^^[ModuleID]);
									end;
							end;
						XDisconnect:
							disposHandle(OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID]);
					end;
				end;

	end;
end.