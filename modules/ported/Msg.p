unit PAMsg;
{PA filename: Messages}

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
	BaseHand = ^BasePtr;
	BasePtr = ^BaseInfo;
	BaseInfo = array[1..1] of ConfHand;

	UserVarsHand = ^UserVarsPtr;
	UserVarsPtr = ^UserVars;
	UserVars = record
			stage: integer;
			numbases: integer;
			Bases: BaseHand;
			curBase: longint;
			NumThreads: integer;
			ThreadIndex: ThreadIndexHand;
			curThreadID: integer;
			curThread: integer;		{for the NewScan}
			ThreadName: string[79];
			NumMsgs: longint;
			counter: MsgNumIndexHand;
			curMesg: longint;
			qScan: longint;
			loadedQScan: boolean;
			curCount: longint;		{used when displaying in Repeating mode}
			MsgHead: MsgHeaderRec;
			ShowingMessage: boolean;
			RemoveStuff: MsgNumIndexHand;
			RemoveNum: longint;
			SavedStage: integer;
			tempEditorText: charsHandle;
			hasTempText: boolean;
			NewScan: boolean;
			FoundAnyNew: boolean;
			PostStart: longint;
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

function longintString (i: longint): str255;
	var
		t: str255;
	begin
		NumToString(i, t);
		longintString := t
	end;

function spaceit (what: str255; howMany: integer): str255;
	var
		x: integer;
		z: str255;
	begin
		z := what;
		if howmany > length(what) then
			for x := length(what) + 1 to howMany do
				z[x] := ' ';
		z[0] := chr(howMany);
		spaceIt := z;
	end;

procedure MAIN (AllGlobals: allGlobalsPtr);
	var
		dummy: boolean;
		MyFolder: FolderInfoHand;
		err: OSErr;
		l, l2: longint;
		theThread: ThreadInfoRec;
		tempUser: UserRec;
		s, z: str255;
		a, b: integer;
		TempMsgHead: MsgHeaderRec;
		aHand: handle;
		Security: SecLevHand;
		MySendRec: SendMailRec;
	begin
		with AllGlobals^ do
			if CompatRef = CompatReference then
				begin
					case Message of
						XReceive:
							begin
								if IncomingType = 'NEWM' then
									with onlineUsers^^[ActiveEntry]^^ do
										begin
											pushModule(procs);
											curModule := ModuleID;
											HLock(ModulePrivates^^[ModuleID]);
											with UserVarsHand(ModulePrivates^^[ModuleID])^^ do
												begin
													SendANSIString(concat(CR, LF, LF, 'Scanning for new messages...', CR, LF), true, procs);
													stage := 3000;
													Bases := BaseHand(NewHandle(0));
													MoveHHi(handle(Bases));
													NewScan := true;
													curThread := 0;
													curThreadID := 0;
													numThreads := 0;
													numBases := 0;
													curBase := 0;
													FoundAnyNew := false;
													MyFolder := FolderInfoList;
													while (FindFolderInfoByType('MESG', MyFolder, procs)) do
														begin
															dummy := true;
															if ConfHand(MyFolder^^.FolderVars)^^.AccessSec <= theUser.seclev then
																if (ConfHand(MyFolder^^.FolderVars)^^.AccessFlag = 0) or (theUser.flags[ConfHand(MyFolder^^.FolderVars)^^.AccessFlag]) then
																	if ConfHand(MyFolder^^.FolderVars)^^.minAge <= age(theUser.born, procs) then
																		begin
																			numBases := numBases + 1;
																			SetHandleSize(handle(bases), sizeOf(ConfHand) * numBases);
																			bases^^[numBases] := ConfHand(MyFolder^^.FolderVars);
																		end;
															MyFolder := MyFolder^^.NextFolder;
														end;
												end;
											HUnLock(ModulePrivates^^[ModuleID]);
										end;
							end;
						XUserActive:
							with OnlineUsers^^[ActiveEntry]^^ do
								begin
									HLock(ModulePrivates^^[ModuleID]);
									with UserVarsHand(ModulePrivates^^[ModuleID])^^ do
										begin
											case stage of
												1: 	{Setup to display bases}
													begin
														Bases := BaseHand(NewHandle(0));
														MoveHHi(handle(Bases));
														stage := 2;
													end;
												2: 	{Build message base index}
													begin
														numBases := 0;
														MyFolder := FolderInfoList;
														while (FindFolderInfoByType('MESG', MyFolder, procs)) do
															begin
																dummy := true;
																if ConfHand(MyFolder^^.FolderVars)^^.AccessSec <= theUser.seclev then
																	if (ConfHand(MyFolder^^.FolderVars)^^.AccessFlag = 0) or (theUser.flags[ConfHand(MyFolder^^.FolderVars)^^.AccessFlag]) then
																		if ConfHand(MyFolder^^.FolderVars)^^.minAge <= age(theUser.born, procs) then
																			begin
																				numBases := numBases + 1;
																				SetHandleSize(handle(bases), sizeOf(ConfHand) * numBases);
																				bases^^[numBases] := ConfHand(MyFolder^^.FolderVars);
																			end;
																MyFolder := MyFolder^^.NextFolder;
															end;
														if (theUser.sysop) then
															begin
																MyFolder := FolderInfoList;
																while (FindFolderInfoByType('MAIL', MyFolder, procs)) do
																	begin
																		dummy := true;
																		numBases := numBases + 1;
																		SetHandleSize(handle(bases), sizeOf(ConfHand) * numBases);
																		bases^^[numBases] := ConfHand(MyFolder^^.FolderVars);
																		MyFolder := MyFolder^^.NextFolder;
																	end;
															end;
														doCR(1, procs);
														if numBases < 1 then
															begin
																SendANSIString(concat(CR, LF, 'No message bases available...'), true, procs);
																stage := 2000;
															end
														else
															stage := 3;
													end;
												3: 		{List bases}
													begin
														UserAction := Repeating;
														curCount := 0;
														aborted := false;
														stage := 4;
													end;
												4:
													begin
														if aborted then
															stage := 5
														else
															begin
																curCount := curCount + 1;
																SendANSIString(concat(CR, LF, spaceit(concat(longintString(curCount), '.'), 4), Bases^^[curcount]^^.MyFolderInfo^^.Folder.FolderName), true, procs);
																if curCount = numBases then
																	begin
																		UserAction := None;
																		stage := 5;
																	end;
															end;
													end;
												5: 	{Prompt which base}
													begin
														doCR(2, procs);
														InputNumber(concat('Select Message base [', ANSIToken, '3', ANSIToken, 'BL', ANSIToken, 'P)', ANSIToken, '3ist', ANSIToken, 'P/', ANSIToken, '3', ANSIToken, 'BQ', ANSIToken, 'P)', ANSIToken, '3uit', ANSIToken, 'P] : '), 'QL', 1, numBases, false, false, procs);
														stage := 6;
													end;
												6:
													begin
														if (myPrompt.curPrompt = '') or (myPrompt.curPrompt = 'Q') then
															stage := 2000
														else if (myPrompt.curPrompt = 'L') then
															begin
																doCR(1, procs);
																stage := 3;
															end
														else
															begin
																StringToNum(myPrompt.curPrompt, l);
																curBase := loWord(l);
																if Bases^^[curBase]^^.AllowThreads then
																	stage := 7
																else
																	begin
																		curThreadID := 0;
																		QScan := LoadMsgQScan(Bases^^[curBase], theUser.userNumber, 0, procs);
																		loadedQScan := true;
																		stage := 30;
																	end;
															end;
													end;
												7: 		{build thread index}
													begin
														if ThreadIndex <> nil then
															disposHandle(handle(ThreadIndex));
														ThreadIndex := IndexThreadInfo(Bases^^[curBase], NumThreads, procs);
														stage := 8;
													end;
												8: 	{List Threads}
													begin
														DoCR(1, procs);
														curCount := 0;
														UserAction := Repeating;
														aborted := false;
														stage := 9;
													end;
												9:
													begin
														if threadIndex <> nil then
															begin
																if aborted then
																	stage := 20
																else
																	begin
																		curCount := curCount + 1;
																		if ((Bases^^[curBase]^^.ConfOp = theUser.UserNumber) or (TheUser.SysOp)) and (ThreadIndex^^[curCount].noPurge) then
																			SendANSIString(concat(CR, LF, spaceit(concat(longintString(curCount), '.'), 4), spaceit(ThreadIndex^^[curCount].ThreadName, 59), ' ', ANSIToken, '2nonPurge', ANSIToken, 'P'), true, procs)
																		else
																			SendANSIString(concat(CR, LF, spaceit(concat(longintString(curCount), '.'), 4), ThreadIndex^^[curCount].ThreadName), true, procs);
																		if curCount = numThreads then
																			stage := 20;
																	end;
															end
														else
															begin
																SendANSIString(concat(CR, LF, LF, 'No threads available.', CR, LF), true, procs);
																if (Bases^^[curBase]^^.MakeThreadSec <= theUser.seclev) and ((Bases^^[curBase]^^.MakeThreadFlag = 0) or (theUser.flags[Bases^^[curBase]^^.MakeThreadFlag])) then
																	begin
																		YesOrNo(concat(ANSIToken, '3Add one now ', ansitoken, 'P[', ansitoken, '3', ansitoken, 'By', ansitoken, 'P/', ansitoken, '3', ansitoken, 'BN', ansitoken, 'P]? '), false, procs);
																		stage := 10;
																	end
																else
																	stage := 5;
															end;
													end;
												10: 	{Add one now?}
													begin
														if myPrompt.curPrompt = 'N' then
															stage := 5
														else
															stage := 11;
													end;
												11: 	{New thread name}
													begin
														doCR(1, procs);
														InputBGColorString(concat('Thread Name: ', ansitoken, 'B'), '', 60, dontWrap, false, false, false, false, true, chr(0), 5, procs);
														stage := 12;
													end;
												12:
													begin
														if myPrompt.curPrompt = '' then
															begin
																if threadIndex = nil then
																	stage := 5
																else
																	stage := 20;
															end
														else
															begin
																theThread.threadName := myPrompt.curPrompt;
																theThread.noPurge := false;
																dummy := NewThread(Bases^^[curBase], theThread, procs);
																curThreadID := theThread.threadID;
																ThreadName := theThread.threadName;
																if ThreadIndex <> nil then
																	begin
																		disposHandle(handle(ThreadIndex));
																		ThreadIndex := nil;
																	end;
																QScan := LoadMsgQScan(Bases^^[curBase], theUser.userNumber, curThreadID, procs);
																loadedQScan := true;
																stage := 30;
															end;
													end;
												20: 		{Prompt for which Thread}
													begin
														doCR(2, procs);
														z := concat('Select Message Thread [', ansitoken, '3', ansitoken, 'B');
														s := concat('L', ansitoken, 'P)', ansitoken, '3ist', ansitoken, 'P/', ansitoken, '3', ansitoken, 'BQ', ansitoken, 'P)', ansitoken, '3uit', ansitoken, 'P]: ');
														if (Bases^^[curBase]^^.ConfOp = theUser.UserNumber) or (TheUser.SysOp) then
															InputNumber(concat(z, 'A', ansitoken, 'P)', ansitoken, '3dd', ansitoken, 'P/', ansitoken, '3', ansitoken, 'BD', ansitoken, 'P)', ansitoken, '3elete', ansitoken, 'P/', ansitoken, '3', ansitoken, 'BN', ansitoken, 'P)', ansitoken, '3onPuragable', ansitoken, 'P/', ansitoken, '3', ansitoken, 'B', s), ' LNQAD ', 1, NumThreads, false, false, procs)
														else if (Bases^^[curBase]^^.MakeThreadSec <= theUser.seclev) and ((Bases^^[curBase]^^.MakeThreadFlag = 0) or (theUser.flags[Bases^^[curBase]^^.MakeThreadFlag])) then
															InputNumber(concat(z, 'A', ansitoken, 'P)', ansitoken, '3dd', ansitoken, 'P/', ansitoken, '3', ansitoken, 'B', s), 'QLA', 1, NumThreads, false, false, procs)
														else
															InputNumber(concat(z, s), 'LQ', 1, NumThreads, false, false, procs);
														stage := 21;
													end;
												21:
													begin
														if (myPrompt.curPrompt = '') or (myPrompt.curPrompt = 'Q') then
															stage := 5
														else if myPrompt.curPrompt = 'L' then
															stage := 8
														else if myPrompt.curPrompt = 'A' then
															stage := 11
														else if myPrompt.curPrompt = 'D' then
															stage := 22
														else if myPrompt.curPrompt = 'N' then
															stage := 25
														else
															begin
																StringToNum(myPrompt.curPrompt, l);
																curThreadID := ThreadIndex^^[loWord(l)].ThreadID;
																ThreadName := ThreadIndex^^[loWord(l)].threadName;
																QScan := LoadMsgQScan(Bases^^[curBase], theUser.userNumber, curThreadID, procs);
																loadedQScan := true;
																stage := 30;
															end;
													end;
												22: 	{Delete a Thread}
													begin
														doCR(2, procs);
														InputNumber('Delete which Thread? ', 'Q', 1, NumThreads, false, false, procs);
														stage := 23;
													end;
												23:
													begin
														if (myPrompt.curPrompt = '') or (myPrompt.curPrompt = 'Q') then
															stage := 20
														else
															begin
																StringToNum(myPrompt.curPrompt, l);
																curThreadID := ThreadIndex^^[loWord(l)].threadID;
																YesOrNo(concat(ansitoken, '3Are you sure you want to delete Thread #', longintString(l), ' and all messages within it ', ansitoken, 'P[', ansitoken, '3', ansitoken, 'By', ansitoken, 'P/', ansitoken, '3', ansitoken, 'BN', ansitoken, 'P]? '), false, procs);
																stage := 24;
															end;
													end;
												24:
													begin
														if myPrompt.curPrompt = 'Y' then
															begin
																DeleteThread(bases^^[curBase], curThreadID, procs);
																stage := 7;
															end
														else
															stage := 20;
													end;
												25: 	{Toggle Non-puragable}
													begin
														doCR(2, procs);
														InputNumber('Toggle purgability of what thread? ', 'Q', 1, NumThreads, false, false, procs);
														stage := 26;
													end;
												26:
													begin
														if (myPrompt.curPrompt = '') or (myPrompt.curPrompt = 'Q') then
															stage := 20
														else
															begin
																StringToNum(myPrompt.curPrompt, l);
																curThreadID := ThreadIndex^^[l].threadID;
																dummy := ToggleNoPurgeThread(bases^^[curBase], curThreadID, procs);
																stage := 7;
															end;
													end;
												30: 	{Build message index}
													begin
														if counter <> nil then
															disposHandle(handle(counter));
														counter := BuildMsgNumIndex(Bases^^[curBase], curThreadID, NumMsgs, procs);
														if curMesg > NumMsgs then
															curMesg := NumMsgs;
														stage := 31;
													end;
												31: 	{Main message prompt}
													begin
														curMesg := 0;
														z := 's';
														if numMsgs = 1 then
															z := '';
														SendANSIString(concat(CR, LF, LF, ansitoken, '4', ansitoken, 'BBase  : ', ansitoken, 'P', bases^^[curBase]^^.MyFolderInfo^^.Folder.Foldername), true, procs);
														if curThreadID > 0 then
															SendANSIString(concat(CR, LF, ansitoken, '4', ansitoken, 'BThread: ', ansitoken, 'P', ThreadName), true, procs);
														SendANSIString(concat(ansitoken, '6 [', longintString(numMsgs), ' Msg', z, ']', CR, LF), true, procs);
														if curThreadID > 0 then
															InputNumber(concat(ansitoken, 'PMessage base command [', ansitoken, '3?', ansitoken, 'P=', ansitoken, '3Help', ansitoken, 'P] : '), 'LAQNDPT?', 1, NumMsgs, false, false, procs)
														else
															InputNumber(concat(ansitoken, 'PMessage base command [', ansitoken, '3?', ansitoken, 'P=', ansitoken, '3Help', ansitoken, 'P] : '), 'LAQNDP?', 1, NumMsgs, false, false, procs);
														stage := 32;
													end;
												32:
													begin
														if myPrompt.curPrompt = '' then
															stage := 31
														else if myPrompt.curPrompt = 'Q' then
															stage := 2000
														else if myPrompt.curPrompt = 'A' then
															begin
																dummy := SaveMsgQScan(Bases^^[curBase], theUser.userNumber, curThreadID, qScan, procs);
																loadedQScan := false;
																doCR(1, procs);
																stage := 3;
															end
														else if myPrompt.curPrompt = 'T' then
															stage := 7
														else if myPrompt.curPrompt = 'N' then
															stage := 33
														else if myPrompt.curPrompt = 'L' then
															stage := 36
														else if myPrompt.curPrompt = '?' then
															begin
																doCR(2, procs);
																if theUser.useANSI then
																	begin
																		if FileExists('Message Base Help ANSI', AppVRefNum, filesDir, procs) then
																			ListTextFile('Message Base Help ANSI', AppVRefNum, filesDir, false, procs)
																		else
																			ListTextFile('Message Base Help ASCII', AppVRefNum, filesDir, false, procs);
																	end
																else
																	ListTextFile('Message Base Help ASCII', AppVRefNum, filesDir, false, procs);
																stage := 31;
															end
														else if myPrompt.curPrompt = 'D' then
															stage := 34
														else if myPrompt.curPrompt = 'P' then
															begin
																SavedStage := 31;
																stage := 100;
															end
														else
															begin
																StringToNum(myPrompt.curPrompt, l);
																curMesg := l;
																stage := 40;
															end;
													end;
												33: 	{New messages}
													begin
														l := 0;
														dummy := false;
														if HasNextNewMsg(Bases^^[curBase], curThreadID, l, QScan, procs) then
															begin
																if counter = nil then
																	counter := BuildMsgNumIndex(Bases^^[curBase], curThreadID, NumMsgs, procs);
																l2 := 1;
																while (dummy = false) and (l2 <= NumMsgs) do
																	begin
																		if (counter^^[l2] = l) then
																			begin
																				curMesg := l2;
																				dummy := true;
																			end;
																		l2 := l2 + 1;
																	end;
															end;
														if dummy then
															stage := 40
														else
															begin
																if NewScan then
																	stage := 3000
																else
																	begin
																		SendANSIString(concat(CR, LF, LF, 'No new messages...'), true, procs);
																		stage := 31;
																	end;
															end;
													end;
												34: 	{Remove message you posted}
													begin
														RemoveStuff := BuildMsgFromNumIndex(Bases^^[curBase], curThreadID, theUser.UserNumber, RemoveNum, procs);
														if (RemoveNum = 0) or (RemoveStuff = nil) then
															begin
																if RemoveStuff <> nil then
																	begin
																		disposHandle(handle(RemoveStuff));
																		RemoveStuff := nil;
																	end;
																SendANSIString(concat(CR, LF, LF, 'You have no messages posted here...', CR, LF), true, procs);
																stage := 31;
															end
														else
															begin
																doCR(1, procs);
																for a := 1 to RemoveNum do
																	begin
																		charsHandle(aHand) := ReadMessageByNum(Bases^^[curBase], RemoveStuff^^[a], l, TempMsgHead, procs);
																		if aHand <> nil then
																			begin
																				disposHandle(aHand);
																				aHand := nil;
																			end;
																		SendANSIString(concat(CR, LF, '[', longintString(a), '] - ', TempMsgHead.title), true, procs);
																	end;
																doCR(2, procs);
																InputNumber('Which message to delete? ', 'Q', 1, RemoveNum, false, false, procs);
																stage := 35;
															end;
													end;
												35:
													begin
														if (myPrompt.curPrompt = '') or (myPrompt.curPrompt = 'Q') then
															begin
																disposHandle(handle(RemoveStuff));
																RemoveStuff := nil;
																stage := 31;
															end
														else
															begin
																StringToNum(myPrompt.curPrompt, l);
																dummy := ToggleDeleteMsg(Bases^^[curBase], RemoveStuff^^[l], procs);
																disposHandle(handle(RemoveStuff));
																RemoveStuff := nil;
																SendANSIString(concat(CR, LF, LF, 'Message deleted...', CR, LF), true, procs);
																stage := 30;
															end;
													end;
												36:
													begin
														if curMesg < NumMsgs then
															begin
																a := curMesg + 7;
																if a > NumMsgs then
																	a := NumMsgs;
																DoCR(1, procs);
																z := '                ';
																for b := curMesg + 1 to a do
																	if ReadMsgHeaderByNum(Bases^^[curBase], counter^^[b], MsgHead, procs) then
																		begin
																			s := longintString(b);
																			z[0] := chr(length(s) + 6);
																			SendANSIString(concat(CR, LF, ' [', s, '] - Subj: ', MsgHead.Title, CR, LF, z, 'From: ', MsgHead.FromUserName, CR, LF, z, 'To  : ', MsgHead.toUserName), true, procs);
																		end;
																curMesg := a;
																if editorText <> nil then
																	disposHandle(handle(editorText));
																editorText := ReadMessageByNum(Bases^^[curBase], counter^^[curMesg], QScan, MsgHead, procs);
																stage := 42;
															end
														else
															begin
																if NumMsgs = 0 then
																	stage := 31
																else
																	stage := 42;
															end;
													end;
												40: 	{Display current message}
													begin
														FoundAnyNew := true;
														if editorText <> nil then
															disposHandle(handle(editorText));
														editorText := ReadMessageByNum(Bases^^[curBase], counter^^[curMesg], qscan, MsgHead, procs);
														if editorText = nil then
															begin
																SendANSIString(concat(CR, LF, LF, 'Error loading message!', CR, LF), true, procs);
																stage := 42;
															end
														else
															begin
																ClearScreen(procs);
																SendANSIString(concat(ansitoken, 'B', ansitoken, 'X5Title', ansitoken, 'P: ', msgHead.title), true, procs);
																if msgHead.anonymous then
																	begin
																		s := '<<ANONYMOUS>>';
																		if (theUser.sysop) or (Bases^^[curBase]^^.ConfOp = theUser.UserNumber) then
																			begin
																				NumToString(longint(msgHead.fromUserNum), z);
																				s := concat(s, ' [', msgHead.fromUsername, ' #', z, ']');
																			end;
																	end
																else
																	begin
																		s := msgHead.fromUserName;
																		if msgHead.fromUserNum > 0 then
																			begin
																				NumToString(longint(msgHead.fromUserNum), z);
																				s := concat(s, ' #', z);
																				if FindUserByNum(msgHead.fromUserNum, tempUser, procs) then
																					begin
																						IUDateString(tempUser.lastCall, shortDate, z);
																						s := concat(s, ansitoken, 'B   ', ansitoken, 'X5Last on', ansitoken, 'P: ', z);
																					end;
																			end;
																	end;
																SendANSIString(concat(CR, LF, ansitoken, 'B', ansitoken, 'X5From ', ansitoken, 'P: ', s), true, procs);
																if msgHead.Toanonymous then
																	begin
																		s := '<<ANONYMOUS>>';
																		if (theUser.sysop) or (Bases^^[curBase]^^.ConfOp = theUser.UserNumber) then
																			begin
																				NumToString(longint(msgHead.toUserNum), z);
																				s := concat(s, ' [', msgHead.toUsername, ' #', z, ']');
																			end;
																	end
																else
																	begin
																		s := msgHead.toUserName;
																		if s = '' then
																			s := 'All';
																		if msgHead.toUserNum > 0 then
																			begin
																				NumToString(msgHead.toUserNum, z);
																				s := concat(s, ' #', z);
																				if FindUserByNum(msgHead.toUserNum, tempUser, procs) then
																					begin
																						IUDateString(tempUser.lastCall, shortDate, z);
																						s := concat(s, ansitoken, 'B   ', ansitoken, 'X5Last on', ansitoken, 'P: ', z);
																					end;
																			end;
																	end;
																SendANSIString(concat(CR, LF, ansitoken, 'B', ansitoken, 'X5To   ', ansitoken, 'P: ', s), true, procs);
																IUDateString(msgHead.date, abbrevDate, z);
																IUTimeString(msgHead.date, true, s);
																SendANSIString(concat(CR, LF, concat(ansitoken, 'B', ansitoken, 'X5Date ', ansitoken, 'P: ', z, ' ', s)), true, procs);
																z[0] := chr(theUser.scrnWidth - 1);
																for a := 1 to theUser.scrnWidth - 1 do
																	z[a] := '_';
																SendANSIString(concat(CR, LF, ansitoken, 'B', z, ansitoken, 'P', CR, LF, LF), true, procs);
																HLock(handle(editorText));
																ListTextHandle(handle(editorText), false, true, procs);
																ShowingMessage := true;
																stage := 41;
															end;
													end;
												41:
													begin
														if aborted then
															doCR(1, procs);
														ShowingMessage := false;
														HUnLock(handle(editorText));
														z[0] := chr(theUser.scrnWidth - 1);
														for a := 1 to theUser.scrnWidth - 1 do
															z[a] := '_';
														SendANSIString(concat(ansitoken, 'P', ansitoken, 'B', z, ansitoken, 'P'), true, procs);
														stage := 42;
													end;
												42: 	{1 Message prompt}
													begin
														SendANSIString(concat(CR, LF, LF, ansitoken, '4', ansitoken, 'BBase  : ', ansitoken, 'P', Bases^^[curBase]^^.MyFolderInfo^^.Folder.Foldername, CR, LF), true, procs);
														if curThreadID > 0 then
															SendANSIString(concat(ansitoken, '4', ansitoken, 'BThread: ', ansitoken, 'P', ThreadName, CR, LF), true, procs);

														z := concat(ansitoken, '4', ansitoken, 'B------- ', ansitoken, 'P[', ansitoken, '3', ansitoken, 'B', longintString(curMesg), ansitoken, 'P of ', ansitoken, '3', ansitoken, 'B', longintString(NumMsgs), ansitoken, 'P], [', ansitoken, '3?', ansitoken, 'P=', ansitoken, '3Help', ansitoken, 'P/', ansitoken, '3RETURN', ansitoken, 'P=', ansitoken, '3Next Message', ansitoken, 'P] : ');
														s := '?RLPQ=+-';
														if (Bases^^[curBase]^^.ConfOp = theUser.UserNumber) or (TheUser.SysOp) then
															s := concat(s, 'DN')
														else if MsgHead.fromUserNum = theUser.UserNumber then
															s := concat(s, 'D');
														if not MsgHead.fromFido then
															s := concat(s, 'E');
														InputNumber(z, s, 1, NumMsgs, false, false, procs);
														stage := 43;
													end;
												43:
													begin
														if (myPrompt.curPrompt = '') or (myPrompt.curPrompt = '+') then
															begin
																curMesg := curMesg + 1;
																if curMesg <= NumMsgs then
																	stage := 40
																else
																	begin
																		if NewScan then
																			begin
																				doCR(2, procs);
																				stage := 3000;
																			end
																		else
																			stage := 31;
																	end;
															end
														else if (myPrompt.curPrompt = '-') then
															begin
																curMesg := curMesg - 1;
																if curMesg >= 1 then
																	stage := 40
																else
																	begin
																		curMesg := curMesg + 1;
																		SendANSIString(concat(CR, LF, LF, 'Can''t go back, already at #1'), true, procs);
																		stage := 42;
																	end;
															end
														else if (myPrompt.curPrompt = '=') then
															stage := 40
														else if (myPrompt.curPrompt = 'Q') then
															begin
																if NewScan then
																	stage := 2000
																else
																	stage := 31;
															end
														else if myPrompt.curPrompt = 'P' then
															begin
																SavedStage := 113;
																stage := 100;
															end
														else if myPrompt.curPrompt = 'N' then
															begin
																if MsgHead.noPurge = false then
																	SendANSIString(concat(CR, LF, LF, 'This message now cannot be purged.'), true, procs)
																else
																	SendANSIString(concat(CR, LF, LF, 'This message can now be purged.'), true, procs);
																MsgHead.noPurge := not MsgHead.noPurge;
																dummy := ToggleNoPurgeMsg(Bases^^[curBase], counter^^[curMesg], procs);
																stage := 42;
															end
														else if myPrompt.curPrompt = 'R' then
															stage := 108
														else if myPrompt.curPrompt = 'L' then
															stage := 36
														else if myPrompt.curPrompt = 'E' then
															stage := 110
														else if myPrompt.curPrompt = 'D' then
															stage := 111
														else if myPrompt.curPrompt = '?' then
															begin
																doCR(2, procs);
																if theUser.useANSI then
																	ListTextFile('Single Message Help ANSI', AppVRefNum, filesDir, false, procs)
																else
																	ListTextFile('Single Message Help ASCII', AppVRefNum, filesDir, false, procs);
																stage := 42;
															end
														else
															begin
																StringToNum(myPrompt.curPrompt, curMesg);
																stage := 40;
															end;
													end;
												100: 	{Post a message.  To reply, go to 104  /Save stage before going here}
													if (Bases^^[curBase]^^.PostSec <= theUser.seclev) and ((Bases^^[curBase]^^.PostFlag = 0) or (theUser.flags[Bases^^[curBase]^^.PostFlag])) then
														begin
															if editorText <> nil then
																begin
																	disposHandle(handle(editorText));
																	editorText := nil;
																end;
															msgHead.anonymous := false;
															msgHead.toAnonymous := false;
															doCR(1, procs);
															InputString(concat(ansitoken, '7Address message to whom? ', ansitoken, 'P[', ansitoken, '7RETURN', ansitoken, 'P=', ansitoken, '7All', ansitoken, 'P] : '), '', 40, dontWrap, false, false, false, false, true, chr(0), procs);
															stage := 101;
														end
													else
														begin
															SendANSIString(concat(ANSIToken, 'P', CR, LF, LF, ANSIToken, '2', ANSIToken, 'BSorry, you do not have access to post in this message base.', ansitoken, 'P'), true, procs);
															stage := savedStage;
														end;
												101:
													begin
														if myPrompt.curPrompt = '' then
															begin
																SendANSIString('All', false, procs);
																MsgHead.ToUserNum := 0;
																MsgHead.ToUserName := 'All';
															end
														else
															begin
																if FindUser(myPrompt.curPrompt, tempUser, procs) then
																	begin
																		if myPrompt.curPrompt <> tempUser.handle then
																			begin
																				z := '';
																				for a := 1 to length(myPrompt.curPrompt) do
																					z := concat(z, chr(BS));
																				z := concat(z, tempUser.handle);
																				a := length(myPrompt.curPrompt) - length(tempUser.Handle);
																				if a > 0 then
																					begin
																						if (TheUser.useANSI) and (a > 2) then
																							z := concat(z, chr(ESC), '[K')
																						else
																							for b := 1 to a do
																								z := concat(z, ' ');
																					end;
																				myPrompt.curPrompt := tempUser.handle;
																				SendANSIString(z, false, procs);
																			end;
																		MsgHead.ToUserNum := tempUser.UserNumber;
																	end
																else
																	MsgHead.ToUserNum := -1;
																MsgHead.ToUserName := myPrompt.curPrompt;
															end;
														stage := 102;
													end;
												102:
													begin
														doCR(1, procs);
														InputBGColorString(concat('Title: ', ansitoken, 'B'), '', 50, dontWrap, false, false, false, false, true, chr(0), 5, procs);
														stage := 103;
													end;
												103:
													begin
														if myPrompt.curPrompt = '' then
															stage := SavedStage
														else
															begin
																msgHead.title := myPrompt.curPrompt;
																stage := 104;
															end;
													end;
												104:
													begin
														GetDateTime(PostStart);
														EnterEditor(procs);
														stage := 105;
													end;
												105:
													begin
														GetDateTime(l);
														if editorText = nil then
															stage := savedStage
														else
															begin
																stage := 107;
																Security := GetSecurity(theUser.SecLev, procs);
																if Security <> nil then
																	begin
																		if Security^^.enforcePostCreditSystem then
																			GiveCredits((((l - PostStart) * Security^^.CreditsPerMinPost) div 60), theUser.UserNumber, procs);
																		if (Bases^^[curBase]^^.allowAnon) and (Bases^^[curBase]^^.IsECHO = false) then
																			begin
																				if Security^^.canPostAnony then
																					begin
																						YesOrNo(concat(ansitoken, '3Anonymous ', ansitoken, 'P[', ansitoken, '3', ansitoken, 'By', ansitoken, 'P/', ansitoken, '3', ansitoken, 'BN', ansitoken, 'P]? '), false, procs);
																						stage := 106;
																					end;
																			end;
																		ReleaseResource(handle(Security));
																	end;
															end;
													end;
												106:
													begin
														if myPrompt.curPrompt = 'Y' then
															MsgHead.anonymous := true;
														stage := 107;
													end;
												107:
													begin
														MsgHead.Deleted := false;
														MsgHead.fromUserNum := theUser.UserNumber;
														MsgHead.fromUserName := theUser.handle;
														MsgHead.noPurge := false;
														MsgHead.threadID := curThreadID;
														MsgHead.ReturnRcpt := false;
														MsgHead.FileAttach := '';
														msgHead.fromFido := false;

														dummy := WriteMsg(Bases^^[curBase], editorText, MsgHead, procs);
														disposHandle(handle(editorText));
														editorText := nil;
														if counter <> nil then
															disposHandle(handle(counter));
														counter := BuildMsgNumIndex(Bases^^[curBase], curThreadID, NumMsgs, procs);
														if curMesg > NumMsgs then
															curMesg := NumMsgs;
														stage := SavedStage;
													end;
												108:
													if (Bases^^[curBase]^^.PostSec <= theUser.seclev) and ((Bases^^[curBase]^^.PostFlag = 0) or (theUser.flags[Bases^^[curBase]^^.PostFlag])) then
														begin
															if msgHead.anonymous then
																msgHead.toAnonymous := true
															else
																msgHead.toAnonymous := false;
															msgHead.anonymous := false;
															MsgHead.toUserName := MsgHead.fromUserName;
															MsgHead.toUserNum := MsgHead.fromUserNum;
															if IUCompString(copy(msgHead.title, 1, 4), 'RE: ') <> 0 then
																msgHead.title := concat('RE: ', msgHead.title);
															tempEditorText := editorText;
															hasTempText := true;
															editorText := nil;	{Could hook a quoter here}
															if tempEditorText <> nil then
																SendToModule('QUOT', tempEditorText, editorTextLength, 'QUOT', procs);
															stage := 109;
														end
													else
														begin
															SendANSIString(concat(ANSIToken, 'P', CR, LF, LF, ANSIToken, '2', ANSIToken, 'BSorry, you do not have access to post in this message base.', ansitoken, 'P'), true, procs);
															stage := 42;
														end;
												109:
													begin
														if tempEditorText <> nil then
															begin
																disposeHandle(handle(tempEditorText));
																hasTempText := false;
															end;
														SavedStage := 42;
														stage := 104;
													end;
												110:
													with MySendRec do
														begin
															SendANSIString(concat(CR, LF, LF, 'Sending EMail to ', msghead.fromUserName, ' # ', longintString(MsgHead.fromUserNum), CR, LF), true, procs);
															sendTo := MsgHead.fromUserNum;
															sendToString := MsgHead.fromUserName;	{if blank, name found with sendTo number}
															toAnon := MsgHead.anonymous;
															title := msgHead.title;
															if IUCompString(copy(title, 1, 4), 'RE: ') <> 0 then
																title := concat('RE: ', title);
															ToFido := false;
															AllowAnon := true;
															AllowFile := true;
															SendToModule('SEND', @MySendRec, sizeOf(SendMailRec), 'SNDM', procs);
															stage := 42;
														end;
												111:
													begin
														doCR(1, procs);
														YesOrNo(concat(ansitoken, '3Are you sure you want to delete this message ', ansitoken, 'P[', ansitoken, '3', ansitoken, 'By', ansitoken, 'P/', ansitoken, '3', ansitoken, 'BN', ansitoken, 'P]? '), false, procs);
														stage := 112;
													end;
												112:
													begin
														stage := 42;
														if myPrompt.curPrompt = 'Y' then
															begin
																dummy := ToggleDeleteMsg(Bases^^[curBase], counter^^[curMesg], procs);
																SendANSIString(concat(CR, LF, LF, 'Message deleted...', CR, LF), true, procs);
																if counter <> nil then
																	disposHandle(handle(counter));
																counter := BuildMsgNumIndex(Bases^^[curBase], curThreadID, NumMsgs, procs);
																if curMesg > NumMsgs then
																	curMesg := NumMsgs;
																if NumMsgs = 0 then
																	begin
																		if NewScan then
																			stage := 3000
																		else
																			stage := 31;
																	end;
															end;
													end;
												113: 	{Coming out of a post while reading messages... Must reload current into editorText}
													begin
														if curMesg > NumMsgs then
															curMesg := NumMsgs;
														editorText := ReadMessageByNum(Bases^^[curBase], counter^^[curMesg], qscan, MsgHead, procs);
														stage := 42;
													end;
												2000:
													begin
														if loadedQScan then
															dummy := SaveMsgQScan(Bases^^[curBase], theUser.userNumber, curThreadID, qScan, procs);
														loadedQScan := false;
														if editorText <> nil then
															begin
																disposHandle(handle(EditorText));
																editorText := nil;
															end;
														if counter <> nil then
															begin
																DisposHandle(handle(counter));
																counter := nil;
															end;
														if ThreadIndex <> nil then
															begin
																DisposHandle(handle(ThreadIndex));
																ThreadIndex := nil;
															end;
														if bases <> nil then
															begin
																DisposHandle(handle(bases));
																bases := nil;
															end;
														doCR(1, procs);
														stage := 1;
														if NewScan then
															begin
																NewScan := false;
																if not FoundAnyNew then
																	SendANSIString(concat('No new messages found...', CR, LF, LF), true, procs);
															end;
														FoundAnyNew := false;
														popModule(procs);
													end;
												3000:	{NewScan processing stage}
													begin
														if curThread = numThreads then
															begin
																if (curBase = numBases) then
																	stage := 2000
																else
																	stage := 3002;
															end
														else
															stage := 3001;
													end;
												3001:
													begin
														if counter <> nil then
															begin
																disposHandle(handle(counter));
																counter := nil;
															end;
														if loadedQScan then
															dummy := SaveMsgQScan(Bases^^[curBase], theUser.userNumber, curThreadID, qScan, procs)
														else
															loadedQScan := true;
														curThread := curThread + 1;
														ThreadName := ThreadIndex^^[curThread].threadName;
														curThreadID := ThreadIndex^^[curThread].threadID;
														QScan := LoadMsgQScan(Bases^^[curBase], theUser.userNumber, curThreadID, procs);
														if Qscan < ThreadIndex^^[curThread].QPointer then
															stage := 33
														else
															stage := 3000;
													end;
												3002:
													begin
														if counter <> nil then
															begin
																disposHandle(handle(counter));
																counter := nil;
															end;
														if loadedQScan then
															begin
																dummy := SaveMsgQScan(Bases^^[curBase], theUser.userNumber, curThreadID, qScan, procs);
																loadedQScan := false;
															end;
														curBase := curBase + 1;
														curThread := 0;
														curThreadID := 0;
														if Bases^^[curBase]^^.allowThreads then
															begin
																if ThreadIndex <> nil then
																	disposHandle(handle(ThreadIndex));
																ThreadIndex := IndexThreadInfo(Bases^^[curBase], NumThreads, procs);
																if curThread <> numThreads then
																	stage := 3001
																else if (curBase = numBases) then
																	stage := 2000;
															end
														else
															begin
																QScan := LoadMsgQScan(Bases^^[curBase], theUser.userNumber, 0, procs);
																loadedQScan := true;
																if Qscan < Bases^^[curBase]^^.QScanMainRef then
																	stage := 33
																else
																	stage := 3000;
															end;
													end;
												otherwise
											end;
										end;
									HUnLock(ModulePrivates^^[ModuleID]);
								end;
						XConnect:
							begin
								OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID] := NewHandleClear(sizeOf(UserVars));
								CheckErr(Memerror, 'AllocVars', procs);
								MoveHHi(OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID]);
								UserVarsHand(OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID])^^.stage := 1;
							end;
						XDisconnect:
							with OnlineUsers^^[ActiveEntry]^^ do
								begin
									if UserVarsHand(ModulePrivates^^[ModuleID])^^.hasTempText then
										DisposHandle(handle(UserVarsHand(ModulePrivates^^[ModuleID])^^.tempEditorText));
									if UserVarsHand(ModulePrivates^^[ModuleID])^^.showingMessage then
										HUnLock(handle(editorText));
									if UserVarsHand(ModulePrivates^^[ModuleID])^^.counter <> nil then
										DisposHandle(handle(UserVarsHand(ModulePrivates^^[ModuleID])^^.counter));
									if UserVarsHand(ModulePrivates^^[ModuleID])^^.bases <> nil then
										DisposHandle(handle(UserVarsHand(ModulePrivates^^[ModuleID])^^.bases));
									disposHandle(handle(UserVarsHand(ModulePrivates^^[ModuleID])));
								end;
						otherwise
					end;
				end;
	end;
end.