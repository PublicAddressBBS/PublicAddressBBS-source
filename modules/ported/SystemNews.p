unit PASystemNews;
{PA host: v1.0b4d6}
{PA filename: System News}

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
			curMesg: longint;
			qScan: longint;
			MsgHead: MsgHeaderRec;
			ShowingMessage: boolean;
			theConf: ConfHand;
		end;

procedure MAIN (AllGlobals: allGlobalsPtr);
	var
		s, z: str255;
		err: OSErr;
		dummy: boolean;
		newsFolder: longint;
	begin
		with PMHostPtr(AllGlobals)^ do
			if CompatRef = $0100B002 then
				case Message of
					XInitialize:
						begin
							err := PMGetDirID('News', appVRefNum, filesDir, newsFolder, procs);
							CheckErr(err, 'Get News Dir', procs);
							if err = NoErr then
								longint(Modules^^[ModuleID]^^.privates) := newsFolder;
						end;
					XConnect:
						begin
							OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID] := NewHandleClear(sizeOf(UserVars));
							CheckErr(Memerror, 'AllocVars', procs);
							MoveHHi(OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID]);
							UserVarsHand(OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID])^^.stage := 1;
						end;
					XUserActive:
						with OnlineUsers^^[ActiveEntry]^^ do
							begin
								HLock(OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID]);
								with UserVarsHand(OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID])^^ do
									begin
										case stage of
											1:
												begin
													if Modules^^[ModuleID]^^.privates = nil then
														stage := 1000
													else
														stage := 2;
												end;
											2:
												begin
													curMesg := 0;
													if LoadConf(AppVRefNum, longint(Modules^^[ModuleID]^^.privates), theConf, procs) = false then
														begin
															HLock(handle(theConf));
															PMNewsDefaults(theConf);
															HUnLock(handle(theConf));
															AddFolder(longint(Modules^^[ModuleID]^^.privates), appVRefNum, 'MAIL', false, 0, procs);
														end;
													qscan := LoadMsgQScan(theConf, theUser.userNumber, 0, procs);
													stage := 3;
												end;
											3:
												begin
													if HasNextNewMsg(theConf, 0, curMesg, QScan, procs) then
														stage := 4
													else
														stage := 1000;
												end;
											4:
												begin
													ClearScreen(procs);
													SendANSIString(concat(CR, LF, ANSIToken, 'U', ANSIToken, '3SYSTEM NEWS: ', ansitoken, 'P', CR, LF), true, procs);
													curMesg := 0;
													stage := 5;
												end;
											5:
												begin
													dummy := ReadNextNewMsgHead(theConf, 0, curMesg, qscan, msgHead, procs);
													if dummy then
														begin
															IUDateString(msgHead.date, abbrevDate, s);
															IUTimeString(msgHead.date, true, z);
															SendANSIString(concat('DATE: ', s, ' ', z), true, procs);
															doCR(2, procs);
															editorText := ReadMessageByNum(theConf, curMesg, qscan, MsgHead, procs);
															HLock(handle(editorText));
															ListTextHandle(handle(editorText), false, false, procs);
															ShowingMessage := true;
															stage := 6;
														end
													else
														stage := 10;
												end;
											6:
												begin
													ShowingMessage := false;
													SendANSIString(concat(ansitoken, 'P', CR, LF, '-------------------------------------------------------------------------------', CR, LF), true, procs);
													HUnLock(handle(editorText));
                                                {Prod$04A4 disposes the completed display before pausing.}
                                                DisposeHandle(Handle(editorText));
                                                editorText:=nil;
													PausePrompt('[PAUSED]', procs);
													stage := 5;
												end;
											10:
												begin
													doCR(2, procs);
													dummy := SaveMsgQScan(theConf, theUser.userNumber, 0, qScan, procs);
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
								HUnLock(OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID]);
							end;
					XDisconnect:
						begin
							if UserVarsHand(OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID])^^.showingMessage then
								HUnLock(handle(OnlineUsers^^[ActiveEntry]^^.editorText));
							disposHandle(OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID]);
						end;
				end;
	end;

end.