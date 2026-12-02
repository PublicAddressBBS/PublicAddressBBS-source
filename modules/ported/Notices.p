unit PANotices;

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
			index: longint;
		end;

procedure MAIN (AllGlobals: allGlobalsPtr);
	var
		myStr: str255;
		MyANSI: ANSIChar;
	begin
		with AllGlobals^ do
			if CompatRef = CompatReference then
				case Message of
					XConnect:
						OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID] := NewHandleClear(SizeOf(UserVars));
					XDisconnect:
						disposHandle(OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID]);
					XUserActive:
						with OnlineUsers^^[ActiveEntry]^^ do
							begin
								HLock(ModulePrivates^^[ModuleID]);
								with UserVarsHand(ModulePrivates^^[ModuleID])^^ do
									case stage of
										0:
											begin
												doCR(1, procs);
												aborted := false;
												UserAction := Repeating;
												stage := 1;
											end;
										1:
											begin
												if aborted then
													begin
														index := 0;
														stage := 0;
														popModule(procs);
													end
												else if ReadNextNotice(theUser.UserNumber, index, @myStr, procs) then
													begin
														SendANSIString(concat(myStr, CR, LF), true, procs);
														SetANSIToDefault(procs);
													end
												else
													begin
														index := 0;
														stage := 0;
														UserAction := None;
														popModule(procs);
													end;
											end;
									end;
								HUnLock(ModulePrivates^^[ModuleID]);
							end;
				end;
	end;

end.