unit PAEditor;
{PA host: v1.0b4d6}
{PA filename: Editor}

{Copyright ©1992-1994, Colen Garoutte-Carson}
{All Rights Reserved.}

{This source code may be modified and distributed freely, but only for use with}
{Public Address BBS Software}

interface
uses
	ClassicSDK, BBSHeaders;

{$I ProdEditorTypes.inc}

procedure MAIN (AllGlobals: PEHostPtr);

implementation

{$I ProdEditorABI.inc}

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
	UserVars = packed record
			stage: integer;
			reservedDummy: Char;pad3:Char;
			curLine: longint;
			curPos: longint;
			theMessage: theMsgHand;
			ReplaceLine: longint;
			lineStartColors: lineColorHand;
            appendText:Char;pad25:Char;uploadName:Str255;
            uploadDir:LongInt;uploadVol:Integer;uploadDrive:Str31;
            protocolCount:Integer;protocolList:PEProtoHand;
            queuedFile:FilesRec;wrapText:Char;pad413:Char;
		end;

var
	ANSIHelp: charsHandle;
	theHelp: charsHandle;
 quitTemplate,helpTemplate:PEAcceptHand;

procedure GrowHandle (theHandle: handle; howMuch: longint);
	begin
		SetHandleSize(handle(theHandle), GetHandleSize(handle(theHandle)) + howMuch);
	end;

procedure MAIN (AllGlobals: PEHostPtr);
	var
		x, a, b: longint;
 caller:PEUserPtr;statePtr:UserVarsPtr;err:OSErr;ref:Integer;raw,wrappedText:charsPtr;fileLength:LongInt;
 where:Point;types:SFTypeList;reply:SFReply;proto:Integer;promptTail:Ptr;
		dummy: boolean;
		z, s: str255;
		l: longint;
		aLine: OneLine;
		aColor: ANSIChar;
	begin
		with AllGlobals^ do
			if CompatRef = $0100B002 then
				begin
					case Message of
						XInitialize:
							begin
								handle(theHelp) := GetResource('TEXT', 0);
								handle(ANSIHelp) := GetResource('TEXT', 1);
 quitTemplate:=PEAcceptHand(NewHandle(514));MoveHHi(Handle(quitTemplate));
 quitTemplate^^.key:=Ord('Q');quitTemplate^^.display:='Quit';quitTemplate^^.makePrompt:='Q';
 {Original eight-byte literal copy includes the archived alignment byte.}
 quitTemplate^^.display[5]:=Chr(152);
 helpTemplate:=PEAcceptHand(NewHandle(514));MoveHHi(Handle(helpTemplate));
 helpTemplate^^.key:=Ord('?');helpTemplate^^.display:='List';helpTemplate^^.makePrompt:='?';
 helpTemplate^^.display[5]:=Chr(152);
 helpTemplate^^.display[6]:=Chr(4);helpTemplate^^.display[7]:='Q';
							end;
						XShutDown:
							begin
								releaseResource(handle(theHelp));
								releaseResource(handle(theHelp));
 DisposHandle(Handle(helpTemplate));DisposHandle(Handle(quitTemplate));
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
                                caller:=OnlineUsers^^[ActiveEntry]^;
								with caller^ do
									begin
										HLock(ModulePrivates^^[ModuleID]);
										statePtr:=UserVarsHand(ModulePrivates^^[ModuleID])^;
										with statePtr^ do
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
																				aColor := PECurrentANSI(terminal,procs);	{should be plain}
																				while x < editorTextLength do
																					begin
																						if editorText^^[x] = CR then
																							begin
																								GrowHandle(handle(theMessage), sizeOf(OneLine));
																								GrowHandle(handle(lineStartColors), sizeOf(ANSIChar));
																								lineStartColors^^[curLine] := aColor;
																								aColor := PEFixColor(aColor,aLine,terminal,procs);
																								PECopy(@aLine,@theMessage^^[curLine],160);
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
															InputString('', '', theUser.scrnWidth-1, atWord, false, false, false, false, false, chr(0), procs);
															PESetFlag(caller,2622);
															PECopy(@aLine,@myPrompt.curPrompt,255);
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
																	lineStartColors^^[curLine] := PEANSIptr(LongInt(caller)+2638)^;
																	PECopy(@myprompt.curPrompt,@theMessage^^[curLine],160);
{theMessage^^[curLine] := concat(myprompt.curPrompt, CR, LF);}
																	curLine := curLine + 1;
																	if myprompt.excess <> '' then
																		begin
																			PECopy(@myprompt.excess,@myPrompt.curPrompt,255);
																			myprompt.excess := '';
																		end
																	else
																		myprompt.curPrompt := '';
																	doCR(1, procs);
																	PESetFlag(caller,2640);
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
															else if (z='/U') or (z='/UPLOAD') then
 stage:=200
 else if (z = '/RL') then
																stage := 110
															else if (z[2] = 'R') then
																stage := 90
															else if (z[2] = 'D') then
																stage := 100
															else if (z[2] = 'C') and (z[3] = ':') then
																begin
																	z := copy(myprompt.curPrompt, 4, length(myprompt.curPrompt) - 3);
																	x := (theUser.ScrnWidth - PECountChars(@z[1],0,Length(z),Ptr(LongInt(statePtr)+2),procs)) div 2;
																	if x > 0 then
																		for a := 1 to x do
																			z := concat(' ', z);
																	PECopy(@z,@myPrompt.curPrompt,255);
																	stage := 4;
																end
															else
																begin
																	SaveANSI(procs);
																	SendANSIString(concat(CR, LF, ANSIToken, 'P', ANSIToken, '7Command not recognized.', CR, LF), true, procs);
																	RestoreANSI(procs);
																	myprompt.curPrompt := '';
																	PESetFlag(caller,2640);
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
																			PEDiffANSI(aColor, lineStartColors^^[x], @s, terminal,procs);
																			z:=concat(s,theMessage^^[x],CR,LF);PECopy(@z,@theMessage^^[x],160);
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
															PESetFlag(caller,2640);
															ReprintPrompt(procs);
														end;
													40: {HELP}
														begin
															SaveANSI(procs);
															SendANSIHandle(theHelp, 0, GetHandleSize(handle(theHelp)), true, procs);
															SendANSIString(concat(CR, LF, LF, ANSIToken, '7Continue...', CR, LF), true, procs);
															myprompt.curPrompt := '';
															RestoreANSI(procs);
															PESetFlag(caller,2640);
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
															PESetFlag(caller,2640);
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
																			PEDiffANSI(PECurrentANSI(terminal,procs), lineStartColors^^[x], @s, terminal,procs);
																			SendANSIString(concat(CR, LF, s, theMessage^^[x]), true, procs);
																		end;
																	SendANSIString(concat(CR, LF, ANSIToken, 'P', ANSIToken, '7Continue...', CR, LF), true, procs);
																end
															else
																SendANSIString(concat(CR, LF, ANSIToken, '7The message is blank...', CR, LF), true, procs);
															RestoreANSI(procs);
															myprompt.curPrompt := '';
															PESetFlag(caller,2640);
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
																			PEDiffANSI(PECurrentANSI(terminal,procs), lineStartColors^^[x], @s, terminal,procs);
																			SendANSIString(concat(CR, LF, ANSIToken, 'P', z, ':', CR, LF, s, theMessage^^[x]), true, procs);
																		end;
																	SendANSIString(concat(CR, LF, ANSIToken, 'P', ANSIToken, '7Continue...', CR, LF), true, procs);
																end
															else
																SendANSIString(concat(CR, LF, ANSIToken, '7The message is blank...', CR, LF), true, procs);
															RestoreANSI(procs);
															myprompt.curPrompt := '';
															PESetFlag(caller,2640);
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
																			PESetFlag(caller,2640);
																			ReprintPrompt(procs);
																			stage := 4;
																		end
																	else
																		begin
																			SaveANSI(procs);
																			PEDiffANSI(PECurrentANSI(terminal,procs), lineStartColors^^[l], @s, terminal,procs);
																			SendANSIString(concat(CR, LF, ANSIToken, 'P', ANSIToken, '7Replacing line ', z, ':', ANSIToken, 'P', CR, LF, s), true, procs);
																			PESetFlag(caller,2640);
																			InputString('', '', theUser.scrnWidth-1, atWord, false, false, false, false, false, chr(0), procs);
																			stage := 91;
																		end;
																end;
														end;
													91:
														begin
															PECopy(@myprompt.curPrompt,@theMessage^^[ReplaceLine],160);
															SendANSIString(concat(CR, LF, ANSIToken, 'P', ANSIToken, '7Continuing from last line...', CR, LF), true, procs);
															RestoreANSI(procs);
															InputString('', '', theUser.scrnWidth-1, atWord, false, false, false, false, false, chr(0), procs);
															PESetFlag(caller,2622);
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
																				PECopy(@theMessage^^[x+1],@theMessage^^[x],160);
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
															PESetFlag(caller,2640);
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
															PESetFlag(caller,2640);
															ReprintPrompt(procs);
															stage := 4;
														end;

                            {Upload is a host-driven continuation: protocol selection and
                             transfer yield between stages, retaining per-caller state.}
                            200: begin
                             SaveANSI(procs);DoCR(1,procs);appendText:=Chr(0);
                             if curLine=1 then stage:=202 else begin
                              YesOrNo(concat(ANSIToken,'3Append to existing message? ',ANSIToken,'P[',ANSIToken,'3',ANSIToken,'By',ANSIToken,'P/',ANSIToken,'3',ANSIToken,'BN',ANSIToken,'P]? '),false,procs);
                              stage:=201
                             end
                            end;
                            201:begin appendText:=Chr(Ord(myPrompt.curPrompt='Y'));stage:=202 end;
                            202:begin
                             YesOrNo(concat(ANSIToken,'3Wrap uploaded message to screen width? ',ANSIToken,'P[',ANSIToken,'3',ANSIToken,'By',ANSIToken,'P/',ANSIToken,'3',ANSIToken,'BN',ANSIToken,'P]? '),false,procs);
                             stage:=203
                            end;
                            203:begin
                             wrapText:=Chr(Ord(myPrompt.curPrompt='Y'));DoCR(1,procs);
                             if isLocal<>Chr(0) then begin
                              SetPt(where,40,PEWordPtr($BAA)^+40);types[0]:='TEXT';
                              SFGetFile(where,'',nil,1,@types,nil,reply);
                              if reply.good then begin
                               PECopy(@reply.fName,StringPtr(LongInt(statePtr)+26),255);uploadDir:=PELongPtr($398)^;
                               uploadVol:=-PEWordPtr($214)^;
                               err:=PEGetDrive(StringPtr(LongInt(statePtr)+288),Ptr(LongInt(statePtr)+286),true,procs);
                               CheckErr(err,'Editor/GetDriveName/Local2',procs);stage:=210
                              end else stage:=222
                             end else stage:=204
                            end;
                            204:begin
                             NumToString(ActiveEntry,s);z:=concat('EditorTemp @',s);PECopy(@z,StringPtr(LongInt(statePtr)+26),255);
                             DeleteFile(uploadName,AppVRefNum,filesDir,procs);
                             uploadDir:=filesDir;uploadVol:=AppVRefNum;
                             err:=PEGetDrive(StringPtr(LongInt(statePtr)+288),Ptr(LongInt(statePtr)+286),true,procs);
                             CheckErr(err,'Editor/GetDriveName/Local3',procs);stage:=205
                            end;
                            205:begin
                             PECopy(StringPtr(LongInt(statePtr)+26),@queuedFile.fileName,31);queuedFile.FileSize:=0;
                             queuedFile.UseMacBinary:=true;queuedFile.UseMacBinaryName:=false;
                             queuedFile.TheDir.DirID:=filesDir;queuedFile.TheDir.VRefNum:=AppVRefNum;
                             err:=PEGetDrive(@queuedFile.TheDir.VolumeName,@queuedFile.TheDir.VRefNum,true,procs);
                             CheckErr(err,'Editor/GetDriveName',procs);
                             protocolList:=PEGetProtos(true,false,Ptr(LongInt(statePtr)+320),procs);stage:=206
                            end;
                            206:begin
                             SendANSIString(concat(CR,LF,LF,'Q: Abort transfer'),true,procs);
                             for x:=1 to protocolCount do
                              SendANSIString(concat(CR,LF,protocolList^^[x].selector,': ',protocolList^^[x].name),true,procs);
                             stage:=207
                            end;
                            207:begin
                             DoCR(2,procs);ClearPrompt(procs);
                             s:=concat(ANSIToken,'4',ANSIToken,'BProtocol ',ANSIToken,'P(',ANSIToken,'4',ANSIToken,'B?',ANSIToken,'P=',ANSIToken,'4',ANSIToken,'BList',ANSIToken,'P) : ');
                             PECopy(@s,StringPtr(LongInt(caller)+908),255);
                             myPrompt.PromptLength:=1;s:='?Q';
                             PECopy(@s,StringPtr(LongInt(caller)+1166),255);
                             {Original $1F2C copies four literal bytes. The last
                              byte is outside the live string but survives in
                              the host's saved prompt until selectors replace it.}
                             promptTail:=Ptr(LongInt(caller)+1169);promptTail^:=-104;
                             SetPromptType(1,procs);myPrompt.Capitalize:=Chr(1);
                             myPrompt.numAuto:=protocolCount+2;
                             myPrompt.AutoAccepts[1]:=PEAcceptHand(NewHandle(514));
                             BlockMove(quitTemplate^,myPrompt.AutoAccepts[1]^,514);
                             myPrompt.AutoAccepts[2]:=PEAcceptHand(NewHandle(514));
                             BlockMove(helpTemplate^,myPrompt.AutoAccepts[2]^,514);
                             for x:=1 to protocolCount do begin
                              s:=concat(myPrompt.AllowChars,protocolList^^[x].selector);
                              PECopy(@s,StringPtr(LongInt(caller)+1166),255);
                              myPrompt.AutoAccepts[x+2]:=PEAcceptHand(NewHandle(514));
                              with myPrompt.AutoAccepts[x+2]^^ do begin
                               key:=Ord(protocolList^^[x].selector);
                               PECopy(@protocolList^^[x].name,@display,255);
                               makePrompt:=protocolList^^[x].selector
                              end
                             end;
                             PromptUser(procs);stage:=208
                            end;
                            208:begin
                             if myPrompt.curPrompt='' then stage:=207
                             else if myPrompt.curPrompt='Q' then stage:=222
                             else if myPrompt.curPrompt='?' then stage:=206
                             else begin
                              {The final match wins if two protocols share a selector.}
                              proto:=0;
                              for x:=1 to protocolCount do
                               if protocolList^^[x].selector=myPrompt.curPrompt[1] then proto:=x;
                              if proto=0 then stage:=207 else begin
                               ClearProtoInfo(uploadInfo,procs);
                               AddFileToQue(queuedFile,uploadInfo,false,procs);
                               EnterTransfer(true,false,protocolList^^[proto].id,protocolList^^[proto].subid,procs);
                               DisposHandle(Handle(protocolList));protocolList:=nil;protocolCount:=0;stage:=209
                              end
                             end
                            end;
                            209:begin
                             if Ptr(LongInt(uploadInfo^)+152)^<>0 then begin
                              SendANSIString(concat(CR,LF,LF,'Upload aborted!',CR,LF),true,procs);stage:=222
                             end else begin
                              SendANSIString(concat(CR,LF,LF,'Upload successful...',CR,LF),true,procs);stage:=210
                             end
                            end;
                            210:begin
                             {Replacement clears existing lines before opening. The original
                              reports inclusion even on an I/O failure; retain that behavior.}
                             if appendText<>Chr(1) then begin
                              curLine:=1;SetHandleSize(Handle(theMessage),0);
                              SetHandleSize(Handle(lineStartColors),0);curPos:=0
                             end;
                             err:=PEGetDrive(StringPtr(LongInt(statePtr)+288),Ptr(LongInt(statePtr)+286),false,procs);
                             CheckErr(err,'AttachUpload1',procs);
                             if err=noErr then begin
                              err:=PEOpenFile(uploadName,uploadVol,uploadDir,ref,1,procs);
                              CheckErr(err,'AttachUpload2',procs);
                              if err=noErr then begin
                               err:=GetEOF(ref,fileLength);CheckErr(err,'AttachUpload3',procs);
                               if err=noErr then begin
                                raw:=charsPtr(NewPtr(fileLength));
                                if raw=nil then CheckErr(MemError,'AttachUpload4',procs)
                                else begin
                                 err:=FSRead(ref,fileLength,raw);
                                 CheckErr(MemError,'AttachUpload5',procs);
                                 if err<>noErr then DisposPtr(Ptr(raw)) else begin
                                  if wrapText<>Chr(0) then begin
                                   wrappedText:=PEWordWrap(raw,fileLength,theUser.scrnWidth,procs);
                                   DisposPtr(Ptr(raw))
                                  end else wrappedText:=raw;
                                  if wrappedText<>nil then begin
                                   editorText:=charsHandle(NewHandle(0));MoveHHi(Handle(editorText));curPos:=0;
                                   aColor:=lineStartColors^^[1];
                                   for x:=1 to curLine-1 do begin
                                    PEDiffANSI(aColor,lineStartColors^^[x],@s,terminal,procs);
                                    z:=concat(s,theMessage^^[x],CR,LF);PECopy(@z,@theMessage^^[x],160);
                                    aColor:=lineStartColors^^[x];
                                    GrowHandle(Handle(editorText),Length(theMessage^^[x]));
                                    BlockMove(@theMessage^^[x][1],@editorText^^[curPos],Length(theMessage^^[x]));
                                    curPos:=curPos+Length(theMessage^^[x])
                                   end;
                                   GrowHandle(Handle(editorText),GetPtrSize(Ptr(wrappedText)));
                                   BlockMove(wrappedText,@editorText^^[curPos],GetPtrSize(Ptr(wrappedText)));
                                   editorTextLength:=curPos+GetPtrSize(Ptr(wrappedText));
                                   DisposPtr(Ptr(wrappedText))
                                  end
                                 end
                                end
                               end;
                               CloseFile(ref,procs)
                              end
                             end;
                             SendANSIString(concat(CR,LF,ANSIToken,'P',ANSIToken,'B',ANSIToken,'2Text included.',CR,LF),true,procs);
                             NumToString(ActiveEntry,s);s:=concat('EditorTemp @',s);
                             DeleteFile(s,AppVRefNum,filesDir,procs);stage:=999
                            end;
                            222:begin
                             NumToString(ActiveEntry,s);s:=concat('EditorTemp @',s);
                             DeleteFile(s,AppVRefNum,filesDir,procs);
                             SendANSIString(concat(CR,LF,ANSIToken,'P',ANSIToken,'7Continuing from last line...',CR,LF),true,procs);
                             RestoreANSI(procs);
                             InputString('','',theUser.scrnWidth-1,atWord,false,false,false,false,false,Chr(0),procs);
                             PESetFlag(caller,2622);stage:=4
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
										HUnLock(caller^.ModulePrivates^^[ModuleID]);
									end;
							end;
						XDisconnect:
							disposHandle(OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID]);
					end;
				end;

	end;
end.
