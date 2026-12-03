unit PAWriteNews;
{PA host: v1.0b4d6}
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

{$I ProdMailABI.inc}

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
		with PMHostPtr(AllGlobals)^ do
			if CompatRef = $0100B002 then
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
												err := PMGetDirID('News', appVRefNum, filesDir, newsFolder, procs);
												if (err = noErr) and (editorText <> nil) then
														begin
															{Preserve Prod's incomplete header initialization: unused string
                                     tails AND FromFido/address/FileDir fields retain stack residue.
                                     SystemNews reads date/body. For normal local news, false
                                     IsECHO and ToFido bypass network export; empty FileAttach
                                     bypasses directory lookup. These are real fields elsewhere,
                                     not padding or safe default values.
                                     See docs/prod-news-header-storage-trace.md.}
                                    MsgHead.ToFido := false;
                                    MsgHead.title := '';
															MsgHead.fromUserNum := theUser.UserNumber;
															{THINK copies length+characters only; MPW assignment copies tail bytes.}
                                    PMCopyString(@theUser.handle,@MsgHead.fromUserName,59);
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
																	PMNewsDefaults(theConf);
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
