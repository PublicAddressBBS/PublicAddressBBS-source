unit PASendMail;
{PA filename: SendMail}
{PA host: v1.0b4d6}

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

const
	mBarHeight = $BAA;
	CurDirStore = $398;
	SFSaveDisk = $214;

type
 SMTPContext=packed record
  {Transport kind comes from SEND byte120 or SMTP address recognition.
   The legacy Fido text parser changes only MsgHead.ToFido, not this byte.}
  kind,active:Char; {382,383: transport selection and terminal alive}
  phase:Integer; {384}
  savedCaller,lastActivity:LongInt; {386,390}
  delivered,padDelivered:Char; {394,395}
  response:Str255; {396}
  lineReady,padReady:Char; {652,653}
 end;
	UserVarsHand = ^UserVarsPtr;
	UserVarsPtr = ^UserVars;
	UserVars = record
			stage: integer;
			MsgHead: MsgHeaderRec;
			MyProtos: PMProtoHand;
			NumProtos: integer;
			TheFile: FilesRec;
			AskAnon: boolean;
			AskFile: boolean;
            smtp:SMTPContext;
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
	SMTPPrefs:Handle;
	Quit: AcceptHand;
	List: AcceptHand;

{Metrowerks string copies preserve bytes beyond the live characters.}
procedure MailString(value:Str255;destination:Ptr;maximum:Integer);
begin PMCopyString(@value,destination,maximum) end;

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

{$I SendMailSMTP.inc}

procedure MAIN (AllGlobals: allGlobalsPtr);
	var
        caller:PMCallerPtr;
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
		with PMHostPtr(AllGlobals)^ do
			if CompatRef = $0100B002 then
				begin
					case Message of
                        14,15: SMTPTerminalEvent(PMHostPtr(AllGlobals));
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
                                SMTPPrefs:=Get1Resource('PREF',0);
                                if SMTPPrefs=nil then begin SMTPPrefs:=NewHandleClear(256);AddResource(SMTPPrefs,'PREF',0,'') end;
							end;
						XShutDown:
							begin
								disposhandle(handle(List));
								disposhandle(handle(Quit));
                                if SMTPPrefs<>nil then ReleaseResource(SMTPPrefs);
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
													MailString(SendMailPtr(Incoming)^.sendToString,@MsgHead.toUserName,61);
													MailString(SendMailPtr(Incoming)^.Title,@MsgHead.title,51);
													MsgHead.toAnonymous := SendMailPtr(Incoming)^.toAnon;
													AskAnon := SendMailPtr(Incoming)^.AllowAnon;
													{Original $0ABC/$0AC6 reads AllowAnon for both permissions.}
													AskFile := SendMailPtr(Incoming)^.AllowAnon;
													smtp.kind:=Chr(Ptr(Incoming+120)^);
                                MsgHead.ToFido:=smtp.kind=Chr(1);
													MsgHead.ToFidoZone := SendMailPtr(Incoming)^.ToFidoZone;
													MsgHead.ToFidoI := SendMailPtr(Incoming)^.ToFidoI;
													MsgHead.ToFidoII := SendMailPtr(Incoming)^.ToFidoII;
													if smtp.kind=Chr(0) then
														if MsgHead.toUserNum < 1 then
															if WithinString('@',MsgHead.toUserName) then smtp.kind:=Chr(2)
                                 else if MsgHead.toUserName <> '' then {Pull out FidoNet address}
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
																			MailString(s,@MsgHead.toUserName,61);
																		end;
																end;
													if smtp.kind=Chr(0) then
														begin
															if (MsgHead.toUserNum < 1) and (MsgHead.toUserName = '') then
																begin
																	MsgHead.toUserNum := 1;
																	MailString('SysOp',@MsgHead.toUserName,61);
																	if MsgHead.title <> '' then
																		MailString(concat(' - ', MsgHead.title),@MsgHead.title,51);
																	MailString(concat(ANSIToken, '6Lost Email', ANSIToken, 'P', MsgHead.title),@MsgHead.title,51);
																end;
															if MsgHead.toUserNum < 1 then
																begin
																	if FindUser(MsgHead.toUserName, tempUser, procs) then
																		MsgHead.toUserNum := tempUser.UserNumber
																	else
																		begin
																			MsgHead.toUserNum := 1;
																			MailString('SysOp',@MsgHead.toUserName,61);
																			if MsgHead.title <> '' then
																				MailString(concat(' - ', MsgHead.title),@MsgHead.title,51);
																			MailString(concat(ANSIToken, '6Lost Email', ANSIToken, 'P', MsgHead.title),@MsgHead.title,51);
																		end;
																end;
															if MsgHead.toUserName = '' then
																begin
																	if FindUserByNum(MsgHead.toUserNum, tempUser, procs) then
																		MailString(tempUser.handle,@MsgHead.toUserName,61)
																	else
																		begin
																			MsgHead.toUserNum := 1;
																			MailString('SysOp',@MsgHead.toUserName,61);
																			if MsgHead.title <> '' then
																				MailString(concat(' - ', MsgHead.title),@MsgHead.title,51);
																			MailString(concat(ANSIToken, '6Lost Email', ANSIToken, 'P', MsgHead.title),@MsgHead.title,51);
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
															if smtp.kind<>Chr(0) then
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
														AskAnon := true;
														AskFile := true;
														MsgHead.anonymous := false;
														MsgHead.toAnonymous := false;
														MsgHead.ToFido := false;smtp.kind:=Chr(0);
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
																		MailString(tempUser.handle,@MsgHead.toUserName,61);
																		stage := 3;
																	end
																else
																	begin
																		Valid := false;
																		MailString(myPrompt.curPrompt,@MsgHead.toUserName,61);
																		if WithinString('@',MsgHead.toUserName) then smtp.kind:=Chr(2)
                                 else if MsgHead.toUserName <> '' then {Pull out FidoNet address}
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
																		if smtp.kind=Chr(2) then begin MsgHead.toUserNum:=-1;stage:=3 end
                                  else if (Valid) and (MsgHead.ToFidoI >= 0) and (MsgHead.ToFidoII >= 0) and (SystemPrefs^^.ExternalMailer) then
																			begin
																				stage := 3;
																				MsgHead.ToFido := true;
																				MailString(s,@MsgHead.toUserName,61);
																				MsgHead.toUserNum := -1;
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
														if smtp.kind<>Chr(0) then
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
																MailString(myprompt.curPrompt,@MsgHead.Title,51);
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
																MailString('',@MsgHead.FileAttach,31);
																if smtp.kind<>Chr(0) then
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
														if PMCallerFlag(caller,854) then
															begin
																SetPt(myPt, 40, 40 + PtrToInt(mBarHeight)^);
																SFGetFile(myPt, '', nil, -1, @TL[0], nil, mySFReply);
																if mySFReply.good then
																	begin
																		MailString(mySFReply.FName,@MsgHead.FileAttach,31);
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
																MailString(myPrompt.curPrompt,@TheFile.fileName,31);
																TheFile.FileSize := 0;
																TheFile.UseMacBinary := true;
																TheFile.UseMacBinaryName := false;
																TheFile.TheDir.VRefNum := AppVRefNum;
																TheFile.TheDir.DirID := EMailAttachDir;
																err := GetDrive(@TheFile.theDir.VolumeName, TheFile.theDir.VRefNum, true, procs);
																checkErr(err, 'SendMail/GetDriveName', procs);
																MyProtos := PMProtoHand(GetProtos(true, false, NumProtos, procs));
																stage := 14;
															end;
													end;
												13:
													begin
														SendANSIString(concat(CR, LF, LF, 'Q: Abort transfer'), true, procs);
														if NumProtos > 0 then
															for x := 1 to numprotos do
																SendANSIString(concat(CR, LF, MyProtos^^[x].Selector, ': ', MyProtos^^[x].Name), true, procs);
														stage := 14;
													end;
												14: begin
 DoCR(2,procs);ClearPrompt(procs);
 with myPrompt do begin
  s := concat(ansitoken, '4', ansitoken, 'BProtocol ', ansitoken, 'P(', ansitoken, '4', ansitoken, 'B?', ansitoken, 'P=', ansitoken, '4', ansitoken, 'BList', ansitoken, 'P) : ');
  PMCopyString(@s,Ptr(LongInt(caller)+908),255);PromptLength:=1;s:='?Q';PMCopyString(@s,Ptr(LongInt(caller)+1166),255);SetPromptType(AutoAccept,procs);Capitalize:=Chr(1);
  NumAuto:=NumProtos+2;
  AutoAccepts[1]:=AcceptHand(NewHandle(SizeOf(AcceptRec)));AutoAccepts[1]^^:=Quit^^;
  AutoAccepts[2]:=AcceptHand(NewHandle(SizeOf(AcceptRec)));AutoAccepts[2]^^:=List^^;
  for x:=1 to NumProtos do begin
   s:=Concat(AllowChars,MyProtos^^[x].Selector);PMCopyString(@s,Ptr(LongInt(caller)+1166),255);
   AutoAccepts[x+2]:=AcceptHand(NewHandle(SizeOf(AcceptRec)));
   AutoAccepts[x+2]^^.theChar:=MyProtos^^[x].Selector;
   PMCopyString(@MyProtos^^[x].Name,@AutoAccepts[x+2]^^.DisplayWord,255);
   AutoAccepts[x+2]^^.MakePrompt:=MyProtos^^[x].Selector
  end
 end;
 PromptUser(procs);stage:=15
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
																l:=PMWhichProtocol(myPrompt.curPrompt[1],NumProtos,MyProtos);
 if l=0 then stage:=14 else begin
																ClearProtoInfo(PMTransfer(caller,3722), procs);
																AddFileToQue(TheFile, PMTransfer(caller,3722), false, procs);
																EnterTransfer(true, false, MyProtos^^[l].ProtoID, MyProtos^^[l].SubProtoID, procs);
																disposHandle(handle(MyProtos));
																MyProtos := nil;
																numProtos := 0;
																stage := 16; end;
															end;
													end;
												16:
													begin
														if PMTransferFailed(caller,3722) then
															SendANSIString(concat(CR, LF, LF, 'Upload aborted!', CR, LF, LF), true, procs)
														else
															begin SendANSIString(concat(CR, LF, LF, 'Upload successful...', CR, LF, LF), true, procs);
 PMCopyString(@TheFile.fileName,@MsgHead.FileAttach,31);
 MsgHead.FileDir.DirID:=EMailAttachDir;MsgHead.FileDir.VRefNum:=AppVRefNum;
 err:=GetDrive(@MsgHead.FileDir.VolumeName,MsgHead.FileDir.VRefNum,true,procs);CheckErr(err,'SendMail/GetDriveName2',procs) end;
														stage := 20;
													end;
												20:  {save message}
													begin
														if smtp.kind=Chr(2) then stage:=21 else begin
 MsgHead.ReturnRcpt := true;
														MsgHead.fromUserNum := theUser.UserNumber;
														PMCopyString(@theUser.handle,@MsgHead.fromUserName,41);
														MsgHead.noPurge := true;
														MsgHead.threadID := 0;
 {Host maintenance $1D090-1D0B8 clears this daily count after logging.}
 SystemPrefs^^.emailToday:=SystemPrefs^^.emailToday+1;
														dummy := LoadConf(AppVRefNum, emailDir, theConf, procs);
														dummy := WriteMsg(theConf, editorText, MsgHead, procs);
														disposHandle(handle(editorText));
														editorText := nil;
														if FindUserOnline(MsgHead.toUserNum, c, procs) then
															SendStringToUser(concat(theUser.handle, ' has just written you some EMail...'), c, procs);
														stage := 1000; end;
													end;
												21: begin
 smtp.active:=Chr(0);PMCopyString(SMTPPrefs^,@s,255);
 if s='' then begin
  b:=1;while (MsgHead.toUserName[b]<>'@') and (b<Length(MsgHead.toUserName)) do b:=b+1;
  b:=b+1;if b<Length(MsgHead.toUserName) then s:=Copy(MsgHead.toUserName,b,Length(MsgHead.toUserName)-b+1)
 end;
 if s<>'' then if SMTPOpen(s,25,false,false,false,false,procs) then begin
  smtp.phase:=0;smtp.active:=Chr(1);
  PMHandlePtr(SMTPAt(SMTPTerminal(PMHostPtr(AllGlobals),NumTerms)^,98))^:=ModulePrivates^^[ModuleID];
  smtp.response:='';smtp.lineReady:=Chr(0);smtp.delivered:=Chr(0);
  smtp.savedCaller:=ActiveEntry;smtp.lastActivity:=TickCount
 end;
 stage:=22
end;
22: if smtp.active=Chr(0) then begin
 if smtp.delivered=Chr(0) then SendANSIString(Concat(CR,LF,'Sorry, your message was not delivered.',CR,LF),true,procs);
 stage:=1000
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
