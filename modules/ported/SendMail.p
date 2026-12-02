unit PASendMail;
{PA filename: Send Mail}

{Copyright ©1992-1994, Colen Garoutte-Carson}
{All Rights Reserved.}

{This source code may be modified and distributed freely, but only for use with}
{Public Address BBS Software}

interface
uses
	ClassicSDK, BBSHeaders;

procedure MAIN (AllGlobals: allGlobalsPtr);

implementation

const
	mBarHeight = $BAA;
	CurDirStore = $398;
	SFSaveDisk = $214;

type
	UserVarsHand = ^UserVarsPtr;
	UserVarsPtr = ^UserVars;
	UserVars = record
			stage: integer;
			MsgHead: MsgHeaderRec;
			MyProtos: ProtoIndexHand;
			NumProtos: integer;
			TheFile: FilesRec;
			AskAnon: boolean;
			AskFile: boolean;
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

var
	Quit: AcceptHand;
	List: AcceptHand;

function cstr (i: integer): str255;				{convert integer to string}
	var
		t: str255;
	begin
		NumToString(i, t);
		cstr := t
	end;

function WithinString (it: char; ref: string): boolean;
	var
		tmp: boolean;
		count: integer;
	begin
		tmp := false;
		if length(ref) > 0 then
			begin
				count := 0;
				repeat
					begin
						count := count + 1;
						tmp := it = ref[count];
					end
				until (tmp) or (count = length(ref));
			end;
		WithinString := tmp;
	end;

procedure MAIN (AllGlobals: allGlobalsPtr);
	var
		dummy, Valid, foundFirst, foundComma: boolean;
		s, z: str255;
		err: OSErr;
		b, c, x: integer;
		l: longint;
		tempUser: UserRec;
		theConf: ConfHand;
		Security: SecLevHand;
		mySFReply: SFReply;
		myPt: point;
		TL: SFTypeList;
	begin
		with AllGlobals^ do
			if CompatRef = CompatReference then
				begin
					case Message of
						XInitialize:
							begin
								Quit := AcceptHand(NewHandle(sizeOf(AcceptRec)));
								MoveHHi(handle(Quit));
								Quit^^.TheChar := 'Q';
								Quit^^.DisplayWord := 'Quit';
								Quit^^.MakePrompt := 'Q';
								List := AcceptHand(NewHandle(sizeOf(AcceptRec)));
								MoveHHi(handle(List));
								List^^.TheChar := '?';
								List^^.DisplayWord := 'List';
								List^^.MakePrompt := '?';
							end;
						XShutDown:
							begin
								disposhandle(handle(List));
								disposhandle(handle(Quit));
							end;
						XConnect:
							begin
								OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID] := NewHandleClear(sizeOf(UserVars));
								MoveHHi(OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID]);
								UserVarsHand(OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID])^^.stage := 1;
							end;
						XReceive:
							if IncomingType = 'SEND' then
								begin
									with onlineUsers^^[ActiveEntry]^^ do
										begin
											HLock(ModulePrivates^^[ModuleID]);
											with UserVarsHand(ModulePrivates^^[ModuleID])^^ do
												begin
													MsgHead.anonymous := false;
													MsgHead.toUserNum := SendMailPtr(Incoming)^.sendTo;
													MsgHead.toUserName := SendMailPtr(Incoming)^.sendToString;
													MsgHead.title := SendMailPtr(Incoming)^.Title;
													MsgHead.toAnonymous := SendMailPtr(Incoming)^.toAnon;
													AskAnon := SendMailPtr(Incoming)^.AllowAnon;
													AskFile := SendMailPtr(Incoming)^.AllowAnon;
													MsgHead.ToFido := SendMailPtr(Incoming)^.ToFido;
													MsgHead.ToFidoZone := SendMailPtr(Incoming)^.ToFidoZone;
													MsgHead.ToFidoI := SendMailPtr(Incoming)^.ToFidoI;
													MsgHead.ToFidoII := SendMailPtr(Incoming)^.ToFidoII;
													if MsgHead.ToFido = false then
														if MsgHead.toUserNum < 1 then
															if MsgHead.toUserName <> '' then		{Pull out FidoNet address}
																begin
																	b := 1;
																	foundComma := false;
																	FoundFirst := false;
																	Valid := false;
																	MsgHead.ToFidoI := 0;
																	MsgHead.ToFidoII := 0;
																	MsgHead.ToFidoZone := 1;
																	s := '';
																	while b <= length(MsgHead.toUserName) do
																		begin
																			if not foundComma then
																				begin
																					if MsgHead.toUserName[b] = ',' then
																						foundComma := true
																					else
																						s := concat(s, MsgHead.toUserName[b]);
																				end
																			else
																				begin
																					if not foundFirst then
																						begin
																							if MsgHead.toUserName[b] = ':' then
																								begin
																									MsgHead.ToFidoZone := MsgHead.ToFidoI;
																									MsgHead.ToFidoI := 0;
																								end
																							else if MsgHead.toUserName[b] = '/' then
																								foundFirst := true
																							else if MsgHead.toUserName[b] in ['0'..'9'] then
																								MsgHead.ToFidoI := (MsgHead.ToFidoI * 10) + (byte(MsgHead.toUserName[b]) - 48);
																						end
																					else
																						begin
																							if MsgHead.toUserName[b] in ['0'..'9'] then
																								MsgHead.ToFidoII := (MsgHead.ToFidoII * 10) + (byte(MsgHead.toUserName[b]) - 48);
																							Valid := true;
																						end;
																				end;
																			b := b + 1;
																		end;
																	if (Valid) and (SystemPrefs^^.ExternalMailer) then
																		begin
																			MsgHead.ToFido := true;
																			MsgHead.toUserName := s;
																		end;
																end;
													if MsgHead.ToFido = false then
														begin
															if (MsgHead.toUserNum < 1) and (MsgHead.toUserName = '') then
																begin
																	MsgHead.toUserNum := 1;
																	MsgHead.toUserName := 'SysOp';
																	if MsgHead.title <> '' then
																		MsgHead.title := concat(' - ', MsgHead.title);
																	MsgHead.title := concat(ANSIToken, '6Lost Email', ANSIToken, 'P', MsgHead.title);
																end;
															if MsgHead.toUserNum < 1 then
																begin
																	if FindUser(MsgHead.toUserName, tempUser, procs) then
																		MsgHead.toUserNum := tempUser.UserNumber
																	else
																		begin
																			MsgHead.toUserNum := 1;
																			MsgHead.toUserName := 'SysOp';
																			if MsgHead.title <> '' then
																				MsgHead.title := concat(' - ', MsgHead.title);
																			MsgHead.title := concat(ANSIToken, '6Lost Email', ANSIToken, 'P', MsgHead.title);
																		end;
																end;
															if MsgHead.toUserName = '' then
																begin
																	if FindUserByNum(MsgHead.toUserNum, tempUser, procs) then
																		MsgHead.toUserName := tempUser.handle
																	else
																		begin
																			MsgHead.toUserNum := 1;
																			MsgHead.toUserName := 'SysOp';
																			if MsgHead.title <> '' then
																				MsgHead.title := concat(' - ', MsgHead.title);
																			MsgHead.title := concat(ANSIToken, '6Lost Email', ANSIToken, 'P', MsgHead.title);
																		end;
																end;
														end;
													pushModule(procs);
													curModule := ModuleID;
													if MsgHead.title = '' then
														stage := 3
													else
														begin
															dummy := true;
															if MsgHead.toFido then
																begin
																	dummy := false;
																	Security := GetSecurity(theUser.SecLev, procs);
																	if Security <> nil then
																		begin
																			dummy := Security^^.CanFidoNetmail;
																			releaseResource(handle(Security));
																		end;
																	if not dummy then
																		begin
																			SendANSIString(concat(CR, LF, LF, ANSIToken, '2', ANSIToken, 'BSorry, you cannot send netmail.', ANSIToken, 'P'), true, procs);
																			stage := 1000;
																		end;
																end;
															if dummy then
																begin
																	EnterEditor(procs);
																	stage := 5;
																end;
														end;
												end;
											HUnLock(ModulePrivates^^[ModuleID]);
										end;
								end;
						XUserActive:
							with onlineUsers^^[ActiveEntry]^^ do
								begin
									HLock(ModulePrivates^^[ModuleID]);
									with UserVarsHand(ModulePrivates^^[ModuleID])^^ do
										begin
											case stage of
												1:
													begin
														AskAnon := true;
														AskFile := true;
														MsgHead.anonymous := false;
														MsgHead.toAnonymous := false;
														MsgHead.ToFido := false;
														DoCR(2, procs);
														InputString(concat(ansitoken, 'P', ansitoken, '7Address Email to whom? : ', ansitoken, 'P'), '', 40, dontWrap, false, false, false, false, true, chr(0), procs);
														stage := 2;
													end;
												2:
													begin
														if myprompt.curPrompt <> '' then
															begin
																if FindUser(myprompt.curPrompt, tempUser, procs) then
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
{myPrompt.curPrompt := tempUser.handle;}
																				SendANSIString(z, false, procs);
																			end;
																		MsgHead.toUserNum := tempUser.userNumber;
																		MsgHead.toUserName := tempUser.handle;
																		stage := 3;
																	end
																else
																	begin
																		Valid := false;
																		MsgHead.toUserName := myPrompt.curPrompt;
																		if MsgHead.toUserName <> '' then		{Pull out FidoNet address}
																			begin
																				b := 1;
																				foundComma := false;
																				FoundFirst := false;
																				MsgHead.ToFidoI := 0;
																				MsgHead.ToFidoII := 0;
																				MsgHead.ToFidoZone := 1;
																				s := '';
																				while b <= length(MsgHead.toUserName) do
																					begin
																						if not foundComma then
																							begin
																								if MsgHead.toUserName[b] = ',' then
																									foundComma := true
																								else
																									s := concat(s, MsgHead.toUserName[b]);
																							end
																						else
																							begin
																								if not foundFirst then
																									begin
																										if MsgHead.toUserName[b] = ':' then
																											begin
																												MsgHead.ToFidoZone := MsgHead.ToFidoI;
																												MsgHead.ToFidoI := 0;
																											end
																										else if MsgHead.toUserName[b] = '/' then
																											foundFirst := true
																										else if MsgHead.toUserName[b] in ['0'..'9'] then
																											MsgHead.ToFidoI := (MsgHead.ToFidoI * 10) + (byte(MsgHead.toUserName[b]) - 48);
																									end
																								else
																									begin
																										if MsgHead.toUserName[b] in ['0'..'9'] then
																											MsgHead.ToFidoII := (MsgHead.ToFidoII * 10) + (byte(MsgHead.toUserName[b]) - 48);
																										Valid := true;
																									end;
																							end;
																						b := b + 1;
																					end;
																			end;
																		if (Valid) and (MsgHead.ToFidoI >= 0) and (MsgHead.ToFidoII >= 0) and (SystemPrefs^^.ExternalMailer) then
																			begin
																				stage := 3;
																				MsgHead.ToFido := true;
																				MsgHead.toUserName := s;
																				MsgHead.toUserNum := 0;
																			end
																		else
																			begin
																				SendANSIString(concat(CR, LF, LF, 'That user does not exist.', CR, LF), true, procs);
																				stage := 1000;
																			end;
																	end;
															end
														else
															begin
																SendANSIString(concat(CR, LF, LF, 'Aborted.'), true, procs);
																stage := 1000;
															end;
													end;
												3:
													begin
														dummy := true;
														if MsgHead.toFido then
															begin
																dummy := false;
																Security := GetSecurity(theUser.SecLev, procs);
																if Security <> nil then
																	begin
																		dummy := Security^^.CanFidoNetmail;
																		releaseResource(handle(Security));
																	end;
																if not dummy then
																	begin
																		SendANSIString(concat(CR, LF, LF, ANSIToken, '2', ANSIToken, 'BSorry, you cannot send netmail.', ANSIToken, 'P'), true, procs);
																		stage := 1000;
																	end;
															end;
														if dummy then
															begin
																doCR(2, procs);
																InputBGColorString(concat(ansitoken, 'PTitle: ', ansitoken, 'B'), '', 40, dontwrap, false, false, false, true, false, chr(0), 5, procs);
																stage := 4;
															end;
													end;
												4:
													begin
														if myprompt.curPrompt = '' then
															begin
																SendANSIString(concat(CR, LF, LF, 'Aborted.'), true, procs);
																stage := 1000;
															end
														else
															begin
																MsgHead.Title := myprompt.curPrompt;
																EnterEditor(procs);
																stage := 5;
															end;
													end;
												5:
													begin
														if editorText = nil then
															stage := 1000
														else
															begin
																MsgHead.FileAttach := '';
																if (MsgHead.ToFido) then
																	stage := 20
																else
																	begin
																		dummy := false;
																		if AskAnon then
																			begin
																				Security := GetSecurity(theUser.SecLev, procs);
																				if Security <> nil then
																					begin
																						if Security^^.canPostAnony then
																							begin
																								YesOrNo(concat(ansitoken, '3Anonymous ', ansitoken, 'P[', ansitoken, '3', ansitoken, 'By', ansitoken, 'P/', ansitoken, '3', ansitoken, 'BN', ansitoken, 'P]? '), false, procs);
																								dummy := true;
																								stage := 6;
																							end;
																						releaseResource(handle(Security));
																					end;
																			end;
																		if dummy = false then
																			stage := 7;
																	end;
															end;
													end;
												6:
													begin
														if myPrompt.curPrompt = 'Y' then
															MsgHead.anonymous := true
														else
															MsgHead.anonymous := false;
														stage := 7;
													end;
												7:
													begin
														dummy := false;
														if AskFile then
															begin
																Security := GetSecurity(theUser.SecLev, procs);
																if Security <> nil then
																	begin
																		if Security^^.canAttachToEMail then
																			begin
																				YesOrNo(concat(ansitoken, '3Attach a file ', ansitoken, 'P[', ansitoken, '3', ansitoken, 'By', ansitoken, 'P/', ansitoken, '3', ansitoken, 'BN', ansitoken, 'P]? '), false, procs);
																				dummy := true;
																				stage := 8;
																			end;
																	end;
															end;
														if dummy = false then
															stage := 20;
													end;
												8:
													begin
														if myPrompt.curPrompt = 'Y' then
															stage := 10
														else
															stage := 20;
													end;
												10: 	{attach file}
													begin
														SendANSIString(concat(CR, LF, LF, 'Note: Only one file can be attached per EMail.', CR, LF, LF), true, procs);
														if LocalLogon then
															begin
																SetPt(myPt, 40, 40 + PtrToInt(mBarHeight)^);
																SFGetFile(myPt, '', nil, -1, @TL[0], nil, mySFReply);
																if mySFReply.good then
																	begin
																		MsgHead.FileAttach := mySFReply.FName;
																		MsgHead.FileDir.DirID := PtrToLong(CurDirStore)^;
																		MsgHead.FileDir.VRefNum := -(PtrToInt(SFSaveDisk)^);
																		err := GetDrive(@MsgHead.FileDir.VolumeName, MsgHead.FileDir.VRefNum, true, procs);
																		checkErr(err, 'SendMail/GetDriveName/Local', procs);
																	end;
																stage := 20;
															end
														else
															stage := 11;
													end;
												11:
													begin
														InputBGColorString(concat(ANSIToken, 'PFileName: ', ANSIToken, 'B'), '', 31, DontWrap, false, false, false, true, true, chr(0), 5, procs);
														stage := 12;
													end;
												12:
													begin
														if myPrompt.curPrompt = '' then
															stage := 20
														else if (WithinString('/', myprompt.curPrompt)) or (WithinString(':', myprompt.curPrompt)) then
															begin
																SendANSIString(concat(CR, LF, LF, 'Illegal character in file name!', CR, LF), false, procs);
																stage := 10;
															end
														else if FileExists(myPrompt.curPrompt, AppVRefNum, EMailAttachDir, procs) then
															begin
																SendANSIString(concat(CR, LF, LF, '"', myPrompt.curPrompt, '" - file already exists in file attachment folder!', CR, LF), false, procs);
																stage := 10;
															end
														else
															begin
																TheFile.fileName := myPrompt.curPrompt;
																TheFile.FileSize := 0;
																TheFile.UseMacBinary := true;
																TheFile.UseMacBinaryName := false;
																TheFile.TheDir.VRefNum := AppVRefNum;
																TheFile.TheDir.DirID := EMailAttachDir;
																err := GetDrive(@TheFile.theDir.VolumeName, TheFile.theDir.VRefNum, true, procs);
																checkErr(err, 'SendMail/GetDriveName', procs);
																MyProtos := GetProtos(true, false, NumProtos, procs);
																stage := 14;
															end;
													end;
												13:
													begin
														SendANSIString(concat(CR, LF, LF, 'Q: Abort transfer'), true, procs);
														if NumProtos > 0 then
															for x := 1 to numprotos do
																SendANSIString(concat(CR, LF, cstr(x), ': ', MyProtos^^[x].Name), true, procs);
														stage := 14;
													end;
												14:
													begin
														doCR(2, procs);
														ClearPrompt(procs);
														with myprompt do
															begin
																Promptline := concat(ansitoken, '4', ansitoken, 'BProtocol ', ansitoken, 'P(', ansitoken, '4', ansitoken, 'B?', ansitoken, 'P=', ansitoken, '4', ansitoken, 'BList', ansitoken, 'P) : ');
																PromptLength := 1;
																AllowChars := '?Q';
																SetPromptType(AutoAccept, procs);
																Capitalize := true;
																LockAutos := true;
																preserveANSIonCR := true;
																NumberPrompt := true;
																HighNum := numProtos;
																if numProtos > 0 then
																	lowNum := 1
																else
																	lowNum := -1;
																numAuto := 2;
																autoAccepts[1] := Quit;
																autoAccepts[2] := List;
															end;
														promptUser(procs);
														stage := 15;
													end;
												15:
													begin
														if myPrompt.curPrompt = '' then
															stage := 14
														else if myPrompt.curPrompt = 'Q' then
															stage := 20
														else if myPrompt.curPrompt = '?' then
															stage := 13
														else
															begin
																StringToNum(myPrompt.curPrompt, l);
																ClearProtoInfo(UploadProtoInfoHand, procs);
																AddFileToQue(TheFile, UploadProtoInfoHand, false, procs);
																EnterTransfer(true, false, MyProtos^^[l].ProtoID, MyProtos^^[l].SubProtoID, procs);
																disposHandle(handle(MyProtos));
																MyProtos := nil;
																numProtos := 0;
																stage := 16;
															end;
													end;
												16:
													begin
														if UploadProtoInfoHand^^.TransFailed then
															SendANSIString(concat(CR, LF, LF, 'Upload aborted!', CR, LF, LF), true, procs)
														else
															SendANSIString(concat(CR, LF, LF, 'Upload successful...', CR, LF, LF), true, procs);
														stage := 20;
													end;
												20:  {save message}
													begin
														MsgHead.ReturnRcpt := true;
														MsgHead.fromUserNum := theUser.UserNumber;
														MsgHead.fromUserName := theUser.handle;
														MsgHead.noPurge := true;
														MsgHead.threadID := 0;
														dummy := LoadConf(AppVRefNum, emailDir, theConf, procs);
														dummy := WriteMsg(theConf, editorText, MsgHead, procs);
														disposHandle(handle(editorText));
														editorText := nil;
														if FindUserOnline(MsgHead.toUserNum, c, procs) then
															SendStringToUser(concat(theUser.handle, ' has just written you some EMail...'), c, procs);
														stage := 1000;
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
							begin
								if (UserVarsHand(OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID])^^.myProtos <> nil) then
									disposHandle(handle(UserVarsHand(OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID])^^.myProtos));
								disposHandle(OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID]);
							end;
					end;
				end;

	end;
end.