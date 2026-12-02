unit PAWriteNews;
{PA filename: Write News}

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
			theConf: ConfHand;
		end;

procedure MAIN (AllGlobals: allGlobalsPtr);
	var
		x, y: integer;
		s, z: str255;
		err: OSErr;
		dummy: boolean;
		l: longint;
		tempUser: UserRec;
		newsFolder: longint;
		msgHead: MsgHeaderRec;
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
									case stage of
										1:
											begin
												SendANSIString(concat(CR, LF, LF, LF, 'Enter new news now.'), true, procs);
												stage := 2;
												EnterEditor(procs);
											end;
										2:
											begin
												err := GetDirID('News', appVRefNum, filesDir, newsFolder, procs);
												if err = noErr then
													if editorText <> nil then
														begin
															MsgHead.title := '';
															MsgHead.fromUserNum := theUser.UserNumber;
															MsgHead.fromUserName := theUser.handle;
															MsgHead.toUserNum := 0;
															MsgHead.toUserName := 'System News';
															MsgHead.anonymous := false;
															MsgHead.toAnonymous := false;
															MsgHead.noPurge := false;
															MsgHead.threadID := 0;
															MsgHead.ReturnRcpt := false;
															MsgHead.FileAttach := '';

															if LoadConf(AppVRefNum, newsFolder, theConf, procs) = false then
																begin
																	with theConf^^ do
																		begin
																			MaxMsgs := 10;
																			ConfOp := 1;
																			AccessSec := 1;
																			MessageLife := 60;	{Sticks around for 60 days}
																		end;
																	AddFolder(newsFolder, appVRefNum, 'MAIL', false, 0, procs);
																end;
															dummy := WriteMsg(theConf, editorText, MsgHead, procs);
															disposHandle(handle(editorText));
															editorText := nil;
														end
													else
														SendANSIString(concat(CR, LF, LF, LF, 'No News Saved.'), true, procs);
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
								HUnLock(ModulePrivates^^[ModuleID]);
							end;
					XDisconnect:
						disposHandle(OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID]);
				end;
	end;

end.