unit PAEmail;
{PA host: v1.0b4d6}
{PA filename: Email}

{Copyright ©1992-1994, Colen Garoutte-Carson}
{All Rights Reserved.}

{This source code may be modified and distributed freely, but only for use with}
{Public Address BBS Software}

interface
uses
	ClassicSDK, BBSHeaders;

procedure MAIN (AllGlobals: allGlobalsPtr);

implementation

{$I ProdMailABI.inc}

type
	UserVarsHand = ^UserVarsPtr;
	UserVarsPtr = ^UserVars;
	UserVars = record
			stage: integer;
			whichOne: longint;
			curMesg: longint;
			curCount: longint;
			counter: MsgNumIndexHand;
			qScan: longint;
			MsgHead: MsgHeaderRec;
            OriginalHead: MsgHeaderRec; {Prod308: header before receipt/edit changes}
			DisplayHand: handle;
			ShowingMessage: boolean;
			theConf: ConfHand;
			theMsgText: charsPtr;
			tempEditorText: CharsHandle;
			hasTempText: boolean;
			MyProtos: PMProtoHand;
			NumProtos: integer;
			TheFile: FilesRec;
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

type
 QuotePacketRec=record header:MsgHeaderRec;text:CharsHandle;textLength:LongInt end;

var
	Quit: AcceptHand;
	List: AcceptHand;

function spaceit (what: str255; howMany: integer): str255;
	var
		y, x: integer;
		z: str255;
	begin
		spaceIt := '';
		y := howMany - length(what);
		if y < 1 then
			y := 0;
		z := '';
		for x := 1 to y do
			z := concat(z, ' ');
		spaceIt := concat(what, z);
	end;

procedure Prefix (theString: str255; theHandle: charsHandle);
	var
		x: longint;
	begin
		x := GetHandleSize(handle(theHandle));
		SetHandleSize(handle(theHandle), x + length(theString));
		BlockMove(@theHandle^^[0], @theHandle^^[length(theString)], x);
		BlockMove(@theString[1], @theHandle^^[0], length(theString));
	end;

function longintString (i: longint): str255;				{convert longint to string}
	var
		t: str255;
	begin
		NumToString(i, t);
		longintString := t
	end;

function integerString (i: integer): str255;				{convert integer to string}
	var
		t: str255;
	begin
		NumToString(i, t);
		integerString := t
	end;

procedure MAIN (AllGlobals: allGlobalsPtr);

	procedure MyWrapHandle (var
 theText: CharsHandle; width: Byte);
		var
			tempPtr: CharsPtr;
		begin
			if theText <> nil then
				begin
					HLock(handle(theText));
					tempPtr := WordWrap(theText^, GetHandleSize(handle(theText)), width, PMHostPtr(AllGlobals)^.procs);
					disposHandle(handle(theText));
					theText := CharsHandle(NewHandle(GetPtrSize(Ptr(tempPtr))));
					BlockMove(Ptr(tempPtr), Ptr(theText^), GetPtrSize(Ptr(tempPtr)));
					DisposPtr(Ptr(tempPtr));
				end;
		end;

		var
			caller:PMCallerPtr;
			dummy: boolean;
			tempChars: CharsHandle;
			x, a, b, c: integer;
			s, z: str255;
			err: OSErr;
			l: longint;
			tempUser: UserRec;
			MySendRec: SendMailRec;
			tempEditorLength: longint;
			pb: HParamBlockRec;
			Security: SecLevHand;
            destinationID:Integer;
            quotePacket:QuotePacketRec;
            newAccountConf:ConfHand;
	begin
		with PMHostPtr(AllGlobals)^ do
			if CompatRef = $0100B002 then
				begin
					case Message of
                        17: begin
                            {Host MakeNewUserAcct broadcasts after assigning the new/reused ID.}
                            if LoadConf(AppVRefNum,EMailDir,newAccountConf,procs) then begin
                              l:=0;
                              while HasNextMsgTo(newAccountConf,UserPtr(Incoming)^.UserNumber,0,l,procs) do
                                dummy:=ToggleDeleteMsg(newAccountConf,l,procs)
                            end
                        end;
						XInitialize:
							begin
								Quit := AcceptHand(NewHandle(sizeOf(AcceptRec)));
								MoveHHi(handle(Quit));
								Quit^^.TheChar := 'Q';
								Quit^^.DisplayWord := 'Quit';
								{Original $05C8 copies two longwords, including literal padding.}
                                PMSetByte(Ptr(Quit^),7,-104);
								Quit^^.MakePrompt := 'Q';
								List := AcceptHand(NewHandle(sizeOf(AcceptRec)));
								MoveHHi(handle(List));
								List^^.TheChar := '?';
								List^^.DisplayWord := 'List';
                                {Original $0608 also copies the start of the next literal.}
                                PMSetByte(Ptr(List^),7,-104);
                                PMSetByte(Ptr(List^),8,4);
                                PMSetByte(Ptr(List^),9,Ord('Q'));
								List^^.MakePrompt := '?';
							end;
						XShutDown:
							begin
								disposhandle(handle(List));
								disposhandle(handle(Quit));
							end;
						XMaint:
							begin
								if numUsersOnline > 0 then
									for x := 1 to numUsersOnline do
										if OnlineUsers^^[x] <> nil then
											with OnlineUsers^^[x]^^ do
												if PMCallerFlag(OnlineUsers^^[x]^,898) then
													if ModulePrivates^^[ModuleID] <> nil then
														if UserVarsHand(ModulePrivates^^[ModuleID])^^.counter <> nil then
															begin
																disposHandle(handle(UserVarsHand(ModulePrivates^^[ModuleID])^^.counter));
																UserVarsHand(ModulePrivates^^[ModuleID])^^.counter := BuildMsgToNumIndex(UserVarsHand(ModulePrivates^^[ModuleID])^^.theConf, 0, theUser.usernumber, UserVarsHand(ModulePrivates^^[ModuleID])^^.curCount, procs);
															end;
							end;
						XConnect:
							with OnlineUsers^^[ActiveEntry]^^ do
								begin
									ModulePrivates^^[ModuleID] := NewHandleClear(sizeOf(UserVars));
									CheckErr(Memerror, 'AllocVars', procs);
									MoveHHi(ModulePrivates^^[ModuleID]);
									UserVarsHand(ModulePrivates^^[ModuleID])^^.stage := 1;
								end;
						XUserActive: begin
                            caller:=OnlineUsers^^[ActiveEntry]^;
							with caller^ do
								begin
									HLock(ModulePrivates^^[ModuleID]);
									with UserVarsHand(ModulePrivates^^[ModuleID])^^ do
										begin
											case stage of
												1:
													begin
														dummy := LoadConf(AppVRefNum, emailDir, theConf, procs);
														qscan := LoadMsgQScan(theConf, theUser.userNumber, 0, procs);
														stage := 2;
													end;
												2:
													begin
														counter := MsgNumIndexHand(NewHandle(0));
														MoveHHi(handle(counter));
														doCR(1, procs);
														curMesg := 0;
														curCount := 0;
														whichOne := 0;
														stage := 11;
														PMStartRepeating(procs);
													end;
												11:
													if PMCallerFlag(caller,3680) then
														stage := 14
													else
														begin
															dummy := ReadNextMsgHeadTo(theConf, theUser.userNumber, 0, curMesg, MsgHead, procs);
															if dummy then
																stage := 12
															else
																begin
																	PopAction(procs);
																	if curCount = 0 then
																		begin
																																						stage := 999;
																		end
																	else
																		stage := 14;
																end;
														end;
												12:
													begin
														curCount := curCount + 1;
														SetHandleSize(handle(counter), longint(curCount * 4));
														NumToString(longint(curCount), s);
														if msgHead.anonymous then
															begin
																Security := GetSecurity(theUser.SecLev, procs);
																if Security <> nil then
																	begin
																		if Security^^.canReadAnony then
																			z := concat(s, '. ', spaceit(msgHead.title, 42), '<<Anon>>/', msgHead.fromUserName)
																		else
																			z := concat(s, '. ', spaceit(msgHead.title, 42), '<<Anonymous>>');
																		releaseResource(handle(Security));
																	end
																else
																	z := concat(s, '. ', spaceit(msgHead.title, 42), '<<Anonymous>>')
															end
														else
															begin
																if MsgHead.fromFido then
																	z := concat(s, '. ', spaceit(msgHead.title, 42), msgHead.fromUserName, ', ', longintString(msgHead.fromFidoZone), ':', longintString(msgHead.fromFidoI), '/', longintString(msgHead.fromFidoII))
																else
																	z := concat(s, '. ', spaceit(msgHead.title, 42), msgHead.fromUserName);
															end;
														if msgHead.QScan > QScan then
															z := concat('*', z)
														else
															z := concat(' ', z);
														SendANSIString(concat(z, CR, LF), true, procs);
														counter^^[curCount] := curMesg;
{curMesg := curMesg + 1;}
														stage := 11;
													end;
												14:
													begin
														doCR(2, procs);
														PMInputNumber(concat(ANSIToken, 'PSelect Message ', ANSIToken, 'P[', ANSIToken, '3', ANSIToken, 'BQ', ANSIToken, 'P)', ANSIToken, '3uit', ANSIToken, 'P/', ANSIToken, '3', ANSIToken, 'BL', ANSIToken, 'P)', ANSIToken, '3ist', ANSIToken, 'P/', ANSIToken, '3RETURN', ANSIToken, 'P=', ANSIToken, '3#1', ANSIToken, 'P] : '), 'LQ1234567890', 1, curCount, true, true, procs);
														stage := 15;
													end;
												15:
													begin
														if (myprompt.curPrompt = '') and (curCount > 0) then
															myPrompt.curPrompt := '1';
														if myprompt.curPrompt = 'L' then
															begin
																SetHandleSize(handle(counter), 0);
																curMesg := 0;
																curCount := 0;
																whichOne := 0;
																PMStartRepeating(procs);
																doCR(2, procs);
																stage := 11;
															end
														else if myprompt.curPrompt = 'Q' then
															stage := 1000
														else
															begin
																StringToNum(myprompt.curPrompt, l);
																whichOne := loword(l);
																if whichOne <> 0 then
																	stage := 16
																else
																	stage := 1000;
															end;
													end;
												16:
													begin {make sure editorText is not already allocated}
														if editorText <> nil then
															if editorText^ <> nil then
																disposHandle(handle(editorText));
														editorText := ReadMessageByNum(theConf, counter^^[whichOne], qscan, MsgHead, procs);
                                    if editorText<>nil then editorTextLength:=LoWord(GetHandleSize(Handle(editorText)));
                                    OriginalHead:=MsgHead;
														if MsgHead.ReturnRcpt then
															if Msghead.FromUserNum > 0 then
																begin
																	MsgHead.ReturnRcpt := false;
																	GetDateTime(l);
																	IUDateString(l, shortDate, s);
																	IUTimeString(l, true, z);
																	z := concat(s, ' ', z);
																	NotifyUser(Msghead.FromUserNum, concat(MsgHead.ToUserName, ' #', longintString(MsgHead.ToUserNum), ' read your mail - ', z), procs);
																end;
{MyWrapHandle(editorText, theUser.scrnWidth - 1);}
														stage := 17;
													end;
												17:
													begin
														ClearScreen(procs);
														SendANSIString(concat(ANSIToken, 'B', ANSIToken, 'X5Title', ANSIToken, 'P: ', msgHead.title), true, procs);
														if msgHead.anonymous then
															begin
																Security := GetSecurity(theUser.SecLev, procs);
																if Security <> nil then
																	begin
																		if Security^^.canReadAnony then
																			begin
																				s := concat('<<ANONYMOUS>> (', msgHead.fromUserName);
																				if msgHead.fromUserNum > 0 then
																					begin
																						s := concat(s, ' #', longintString(msgHead.fromUserNum));
																						if FindUserByNum(msgHead.fromUserNum, tempUser, procs) then
																							begin
																								IUDateString(tempUser.lastCall, shortDate, z);
																								s := concat(s, ansitoken, 'B   ', ansitoken, 'X5Last on', ansitoken, 'P: ', z);
																							end;
																					end;
																				s := concat(s, ')');
																			end
																		else
																			s := '<<ANONYMOUS>>';
																		releaseResource(handle(Security));
																	end
																else
																	s := '<<ANONYMOUS>>'
															end
														else
															begin
																s := msgHead.fromUserName;
																if msgHead.fromUserNum > 0 then
																	begin
																		s := concat(s, ' #', longintString(msgHead.fromUserNum));
																		if FindUserByNum(msgHead.fromUserNum, tempUser, procs) then
																			begin
																				IUDateString(tempUser.lastCall, shortDate, z);
																				s := concat(s, ansitoken, 'B   ', ansitoken, 'X5Last on', ansitoken, 'P: ', z);
																			end;
																	end
																else if msgHead.fromFido then
																	s := concat(s, ', ', longintString(msgHead.fromFidoZone), ':', longintString(msgHead.fromFidoI), '/', longintString(msgHead.fromFidoII));
															end;
														SendANSIString(concat(CR, LF, ANSIToken, 'B', ANSIToken, 'X5From ', ANSIToken, 'P: ', s), true, procs);
														IUDateString(msgHead.date, abbrevDate, z);
														IUTimeString(msgHead.date, true, s);
														SendANSIString(concat(CR, LF, ANSIToken, 'B', ANSIToken, 'X5Date ', ANSIToken, 'P: ', z, ' ', s, CR, LF), true, procs);
														if MsgHead.FileAttach <> '' then
															SendANSIString(concat(ANSIToken, 'B', ANSIToken, 'X5File ', ANSIToken, 'P: ', MsgHead.FileAttach, CR, LF), true, procs);
														z[0] := chr(theUser.scrnWidth - 1);
														for a := 1 to theUser.scrnWidth - 1 do
															z[a] := '_';
														SendANSIString(concat(ANSIToken, 'P', ANSIToken, 'B', z, ANSIToken, 'P', CR, LF, LF), true, procs);
														HLock(handle(editorText));
														ListTextHandle(handle(EditorText), false, true, procs);
														ShowingMessage := true;
														stage := 1799;
													end;
												1799:
													begin
														if PMCallerFlag(caller,3680) then
															doCR(1, procs);
														z[0] := chr(theUser.scrnWidth - 1);
														for a := 1 to theUser.scrnWidth - 1 do
															z[a] := '_';
														SendANSIString(concat(ANSIToken, 'P', ANSIToken, 'B', z, ANSIToken, 'P'), true, procs);
														stage := 18;
													end;
												18:
													begin
														ShowingMessage := false;
														HUnLock(handle(editorText));
														doCR(1, procs);
														PMInputNumber(concat(ANSIToken, 'PRead command ', ANSIToken, 'P[', ANSIToken, '3?', ANSIToken, 'P=', ANSIToken, '3Help', ANSIToken, 'P/', ANSIToken, '3RETURN', ANSIToken, 'P=', ANSIToken, '3Next', ANSIToken, 'P] : '), '?AQLRDF=-+1234567890', 1, curCount, true, true, procs);
														stage := 19;
													end;
												19:
													begin
														if (myprompt.curPrompt = '') or (myprompt.curPrompt = '+') then
															stage := 20
														else if myprompt.curPrompt = '?' then
															stage := 100
														else if myprompt.curPrompt = 'A' then
															begin
																if MsgHead.FileAttach = '' then
																	begin
																		SendANSIString(concat(CR, LF, LF, 'There is no file attached.'), true, procs);
																		stage := 18;
																	end
																else
																	stage := 300
															end
														else if myprompt.curPrompt = 'F' then
															stage := 200
														else if myprompt.curPrompt = 'L' then
															begin
																DisposHandle(handle(counter));
																counter := nil;
																dummy := SaveMsgQScan(theConf, theUser.userNumber, 0, qScan, procs);
																stage := 1;
															end
														else if myprompt.curPrompt = '-' then
															begin
																whichOne := whichOne - 2;
																if (whichOne = -1) then
																	begin
																		whichOne := 1;
																		SendANSIString(concat(CR, LF, LF, 'Can''t go back, already at #1'), true, procs);
																		stage := 18;
																	end
																else
																	stage := 20;
															end
														else if myprompt.curPrompt = '=' then
															begin
																whichOne := whichOne - 1;
																stage := 20;
															end
														else if myprompt.curPrompt = 'Q' then
															stage := 1000
														else if myprompt.curPrompt = 'D' then
															stage := 21
														else if myprompt.curPrompt = 'R' then
															stage := 24
														else
															begin
																StringToNum(myprompt.curPrompt, l);
																whichOne := loword(l);
																if whichOne <> 0 then
																	begin
																		stage := 16;
																	end
																else
																	stage := 1000;
															end;
													end;
												20:
													begin
														if whichOne = curCount then
															begin
																stage := 2;
																disposHandle(handle(counter));
																counter := nil;
															end
														else
															begin
																whichOne := whichOne + 1;
																stage := 16;
															end;
													end;
												21:
													begin
														if MsgHead.FileAttach <> '' then
															YesOrNo(concat(ANSIToken, '3Are you sure you want to delete this Email and file attachment ', ANSIToken, 'P[', ANSIToken, '3', ANSIToken, 'By', ANSIToken, 'P', '/', ANSIToken, '3', ANSIToken, 'BN', ANSIToken, 'P]? '), false, procs)
														else
															YesOrNo(concat(ANSIToken, '3Are you sure you want to delete this Email ', ANSIToken, 'P[', ANSIToken, '3', ANSIToken, 'By', ANSIToken, 'P', '/', ANSIToken, '3', ANSIToken, 'BN', ANSIToken, 'P]? '), false, procs);
														stage := 2111;
													end;
												2111:
													begin
														if myPrompt.curPrompt = 'Y' then
															stage := 2112
														else
															stage := 18;
													end;
												2112:
													begin
														if (MsgHead.fileAttach <> '') then
															if MsgHead.fileDir.DirID = EmailAttachDir then
																begin
																	err := GetDrive(@MsgHead.fileDir.VolumeName, pb.ioVRefNum, false, procs);
																	checkErr(err, 'Get attachment drive', procs);
																	if (err = NoErr) then
																		if pb.ioVRefNum = AppVRefNum then
																			begin
																				with pb do
																					begin
																						z := MsgHead.fileAttach;
																						ioNamePtr := @z;
																						ioDirID := MsgHead.fileDir.DirID;
																					end;
																				err := PBHDelete(@pb, false);
																				checkErr(err, 'Delete file attachment', procs);
																			end;
																end;
														dummy := ToggleDeleteMsg(theConf, counter^^[whichOne], procs);
														if dummy then
															begin
																SendANSIString(concat(CR, LF, LF, LF, 'Message deleted.'), true, procs);
																if curCount = whichOne then
																	whichOne := whichOne - 1;
																if whichOne < 1 then
																	begin
																		stage := 999;
																	end
																else
																	begin
{SetHandleSize(handle(counter), longint(curCount * sizeOf(longint)));}
																		if counter<>nil then disposHandle(handle(counter));
																		counter := BuildMsgToNumIndex(theConf, 0, theUser.usernumber, curCount, procs);
																		if counter<>nil then begin
 curMesg := counter^^[whichOne];
																		stage := 16 end
 else begin DoCR(1,procs);stage:=999 end;
																	end;
															end
														else
															begin
																SendANSIString(concat(CR, LF, LF, LF, 'Error deleting message.'), true, procs);
																stage := 18;
															end;
													end;

                                24: begin
                                    {Prod asks about deletion before invoking the quoter.}
                                    if MsgHead.FileAttach <> '' then
															YesOrNo(concat(ANSIToken, '3Delete mail and file attachment you are replying to ', ANSIToken, 'P[', ANSIToken, '3', ANSIToken, 'By', ANSIToken, 'P', '/', ANSIToken, '3', ANSIToken, 'BN', ANSIToken, 'P]? '), false, procs)
														else
															YesOrNo(concat(ANSIToken, '3Delete mail you are replying to ', ANSIToken, 'P[', ANSIToken, '3', ANSIToken, 'By', ANSIToken, 'P', '/', ANSIToken, '3', ANSIToken, 'BN', ANSIToken, 'P]? '), false, procs);
														stage := 25;
													end;

                                25: begin
                                    stage:=26;
                                    if myPrompt.curPrompt = 'Y' then
															begin
																if (MsgHead.fileAttach <> '') then
																	if MsgHead.fileDir.DirID = EmailAttachDir then
																		begin
																			err := GetDrive(@MsgHead.fileDir.VolumeName, pb.ioVRefNum, false, procs);
																			checkErr(err, 'Get attachment drive:2', procs);
																			if (err = NoErr) then
																				if pb.ioVRefNum = AppVRefNum then
																					begin
																						with pb do
																							begin
																								z := MsgHead.fileAttach;
																								ioNamePtr := @z;
																								ioDirID := MsgHead.fileDir.DirID;
																							end;
																						err := PBHDelete(@pb, false);
																						checkErr(err, 'Delete file attachment:2', procs);
																					end;
																		end;
																dummy := ToggleDeleteMsg(theConf, counter^^[whichOne], procs);
																if dummy then
																	begin
																		SendANSIString(concat(CR, LF, LF, LF, 'Message deleted.'), true, procs);
																		if curCount = whichOne then
																			whichOne := whichOne - 1;
{curCount := curCount - 1;}
{if whichOne > 0 then}
{SetHandleSize(handle(counter), longint(curCount * sizeOf(longint)));}
																		if counter<>nil then disposHandle(handle(counter));
																		counter := BuildMsgToNumIndex(theConf, 0, theUser.usernumber, curCount, procs);
																		if counter<>nil then curMesg := counter^^[whichOne];
																	end;
															end;

                                end;
                                26: begin
                                    tempEditorText:=editorText;
                                    hasTempText:=tempEditorText<>nil;
                                    quotePacket.header:=OriginalHead;
                                    quotePacket.text:=editorText;
                                    quotePacket.textLength:=editorTextLength;
                                    editorText:=nil;
                                    if quotePacket.text<>nil then
                                      if PMFindModuleByType('QUOT',destinationID,procs) then
                                        SendToModuleByID('QUOT',@quotePacket,0,destinationID,procs);
                                    stage:=265
                                end;
                                265: begin
                                    if hasTempText then begin
                                      if tempEditorText<>nil then
                                        if tempEditorText^<>nil then DisposeHandle(Handle(tempEditorText));
                                      hasTempText:=false
                                    end;
                                    with MySendRec do
															begin
																sendTo := MsgHead.fromUserNum;
																PMCopyString(@MsgHead.fromUserName,@sendToString,61);
																toAnon := MsgHead.Anonymous;
																if pos('RE: ', MsgHead.Title) = 0 then
																	Title := concat('RE: ', MsgHead.Title)
																else
																	PMCopyString(@MsgHead.Title,@Title,51);		{if blank will prompt for one}
																ToFido := MsgHead.FromFido;
																ToFidoZone := MsgHead.FromFidoZone;
																ToFidoI := MsgHead.FromFidoI;
																ToFidoII := MsgHead.FromFidoII;
																AllowAnon := true;
																AllowFile := true;
															end;
														if PMFindModuleByType('SNDM',destinationID,procs) then
                                        SendToModuleByID('SEND',@MySendRec,0,destinationID,procs);
														stage := 27;
													end;
												27:
													begin
														if whichOne < 1 then
															begin
																stage := 999;
															end
														else
															stage := 16;
													end;
												100:
													begin
														doCR(2, procs);
														if theUser.useANSI then
															ListTextFile('EMail Help ANSI', AppVRefNum, filesDir, false, procs)
														else
															ListTextFile('EMail Help ASCII', AppVRefNum, filesDir, false, procs);
														stage := 18;
													end;
												200:
													begin
														DoCR(1, procs);
														InputString(concat(ANSIToken, 'P', ANSIToken, '7Forward Email to whom? : ', ANSIToken, 'P'), '', 40, dontWrap, false, false, false, false, true, chr(0), procs);
														stage := 201;
													end;
												201:
													begin
														if myprompt.curPrompt <> '' then
															begin
																if FindUser(myprompt.curPrompt, tempUser, procs) then
																	begin
																		if tempUser.userNumber = theUser.userNumber then
																			begin
																				SendANSIString(concat(CR, LF, LF, 'You can''t forward Email to yourself.'), true, procs);
																				stage := 18;
																			end
																		else
																			begin
																				if myPrompt.curPrompt <> tempUser.handle then
																					begin
																						z := '';
																						for b := 1 to length(myPrompt.curPrompt) do
																							z := concat(z, chr(BS));
																						z := concat(z, tempUser.handle);
																						b := length(myPrompt.curPrompt) - length(tempUser.Handle);
																						if b > 0 then
																							begin
																								if (TheUser.useANSI) and (b > 2) then
																									z := concat(z, chr(ESC), '[K')
																								else
																									for c := 1 to b do
																										z := concat(z, ' ');
																							end;
																						SendANSIString(z, false, procs);
																						doCR(1, procs);
																					end;
																				z := MsgHead.toUserName;
																				l := MsgHead.toUserNum;
																				MsgHead.toUserNum := tempUser.userNumber;
																				PMCopyString(@tempUser.handle,@MsgHead.toUserName,59);
																				Prefix(concat('Fwded from : ', theUser.handle, ' #', longintString(theUser.UserNumber), CR, LF, LF), editorText);
																				dummy := LoadConf(AppVRefNum, emailDir, theConf, procs);
																				dummy := WriteMsg(theConf, editorText, MsgHead, procs);
																				PMCopyString(@z,@MsgHead.toUserName,59);
																				MsgHead.toUserNum := l;
																				stage := 202;
																			end;
																	end
																else
																	begin
																		SendANSIString(concat(CR, LF, LF, ANSIToken, '4', ansitoken, 'BThat user does not exist.', ANSIToken, 'P', CR, LF), true, procs);
																		stage := 18;
																	end;
															end
														else
															begin
																SendANSIString(concat(CR, LF, LF, 'Aborted.'), true, procs);
																stage := 18;
															end;
													end;
												202:
													begin
														YesOrNo(concat(ANSIToken, '3Delete your copy ', ANSIToken, 'P[', ANSIToken, '3', ANSIToken, 'BY', ANSIToken, 'P', '/', ANSIToken, '3', ANSIToken, 'Bn', ANSIToken, 'P]? '), false, procs);
														stage := 2111;
													end;
												300: {Download file attachment}
													begin
														if PMCallerFlag(caller,854) then
															begin
																SendANSIString(concat(CR, LF, LF, 'Cannot download file attachment locally.'), true, procs);
																stage := 18;
															end
														else
															begin
																SendANSIString(concat(CR, LF, LF, 'Downloading file attachment.'), true, procs);
																MyProtos := PMProtoHand(GetProtos(false, false, NumProtos, procs));
																stage := 302;
															end;
													end;
												301:
													begin
														SendANSIString(concat(CR, LF, LF, 'Q: Abort transfer'), true, procs);
														if NumProtos > 0 then
															for x := 1 to numprotos do
																SendANSIString(concat(CR, LF, MyProtos^^[x].Selector, ': ', MyProtos^^[x].Name), true, procs);
														stage := 302;
													end;

                                302: begin
                                    DoCR(2,procs);ClearPrompt(procs);
                                    with myPrompt do begin
                                      s:=Concat(ANSIToken,'4',ANSIToken,'BProtocol ',ANSIToken,'P(',ANSIToken,'4',ANSIToken,'B?',ANSIToken,'P=',ANSIToken,'4',ANSIToken,'BList',ANSIToken,'P) : ');
                                      PMCopyString(@s,Ptr(LongInt(caller)+908),255);PromptLength:=1;AllowChars:='?Q';PMSetByte(Ptr(caller),1169,-104);
                                      SetPromptType(AutoAccept,procs);Capitalize:=Chr(1);
                                      NumAuto:=NumProtos+2;
                                      {Host owns these clones; globals Quit/List remain reusable.}
                                      AutoAccepts[1]:=AcceptHand(NewHandle(SizeOf(AcceptRec)));
                                      AutoAccepts[1]^^:=Quit^^;
                                      AutoAccepts[2]:=AcceptHand(NewHandle(SizeOf(AcceptRec)));
                                      AutoAccepts[2]^^:=List^^;
                                      for x:=1 to NumProtos do begin
                                        s:=Concat(AllowChars,MyProtos^^[x].Selector);PMCopyString(@s,Ptr(LongInt(caller)+1166),255);
                                        AutoAccepts[x+2]:=AcceptHand(NewHandle(SizeOf(AcceptRec)));
                                        AutoAccepts[x+2]^^.theChar:=MyProtos^^[x].Selector;
                                        PMCopyString(@MyProtos^^[x].Name,@AutoAccepts[x+2]^^.DisplayWord,255);
                                        AutoAccepts[x+2]^^.MakePrompt:=MyProtos^^[x].Selector
                                      end
                                    end;
                                    PromptUser(procs);stage:=303
                                end;
												303:
													begin
														if myPrompt.curPrompt = '' then
															stage := 302
														else if myPrompt.curPrompt = 'Q' then
															stage := 18
														else if myPrompt.curPrompt = '?' then
															stage := 301
														else
															begin
																l:=PMWhichProtocol(myPrompt.curPrompt[1],NumProtos,MyProtos);
                                    if l=0 then stage:=302 else begin
                                    PMCopyString(@MsgHead.FileAttach,@TheFile.FileName,31);
																TheFile.theDir := MsgHead.FileDir;
																TheFile.FileSize := 0;
																TheFile.UseMacBinary := true;
																err := GetDrive(@TheFile.theDir.VolumeName, TheFile.theDir.VRefNum, true, procs);
																checkErr(err, 'Email/GetDriveName', procs);

																ClearProtoInfo(PMTransfer(caller,3718), procs);
																AddFileToQue(TheFile, PMTransfer(caller,3718), false, procs);
																EnterTransfer(false, false, MyProtos^^[l].ProtoID, MyProtos^^[l].SubProtoID, procs);
																disposHandle(handle(MyProtos));
																MyProtos := nil;
																numProtos := 0;
																stage := 304;
															end;
													end;
end;
												304:
													begin
														if PMTransferFailed(caller,3722) then
															SendANSIString(concat(CR, LF, LF, 'Download aborted!', CR, LF, LF), true, procs)
														else
															SendANSIString(concat(CR, LF, LF, 'Download successful...', CR, LF, LF), true, procs);
														stage := 18;
													end;
												999: begin
                                    SendANSIString(Concat(CR,LF,'You have no mail.'),true,procs);
                                    stage:=1000
                                end;
                                1000:
													begin
														if editorText <> nil then
															if editorText^ <> nil then
																begin
																	disposHandle(handle(editorText));
																	editorText := nil;
																end;
														if counter<>nil then begin
 DisposHandle(handle(counter));
														counter := nil end;
														dummy := SaveMsgQScan(theConf, theUser.userNumber, 0, qScan, procs);
														doCR(1, procs);
														stage := 1;
														popModule(procs);
													end;
												otherwise
											end;
										end;
									HUnLock(ModulePrivates^^[ModuleID]);
								end;
                        end;
                        XDisconnect:
							with OnlineUsers^^[ActiveEntry]^^ do
								begin
									HLock(ModulePrivates^^[ModuleID]);
									with UserVarsHand(ModulePrivates^^[ModuleID])^^ do
										begin
											if MyProtos <> nil then
												disposHandle(handle(MyProtos));
											if hasTempText then
												disposHandle(handle(tempEditorText));
											if counter <> nil then
												DisposHandle(handle(counter));
											if showingMessage then
												HUnLock(handle(editorText));
										end;
									HUnLock(ModulePrivates^^[ModuleID]);
									disposHandle(ModulePrivates^^[ModuleID]);
								end;
					end;
				end;

	end;
end.
