unit PADisconnect;

{Copyright ©1992-1994, Colen Garoutte-Carson}
{All Rights Reserved.}

{This source code may be modified and distributed freely, but only for use with}
{Public Address BBS Software}

interface
uses
	ClassicSDK, BBSHeaders;

procedure MAIN (AllGlobals: allGlobalsPtr);

implementation

procedure MAIN (AllGlobals: allGlobalsPtr);
	var
		x, y: integer;
		s1, s2: str255;
		l, l1: longint;
	begin
		with AllGlobals^ do
			if CompatRef = CompatReference then
				case Message of
					XUserActive:
						with OnlineUsers^^[ActiveEntry]^^ do
							begin
								case longint(ModulePrivates^^[ModuleID]) of
									0:
										begin
											doCR(1, procs);
											YesOrNo(concat(ansitoken, '3Disconnect now ', ansitoken, 'P[', ansitoken, '3', ansitoken, 'By', ansitoken, 'P/', ansitoken, '3', ansitoken, 'BN', ansitoken, 'P]? '), false, procs);
											longint(ModulePrivates^^[ModuleID]) := 1;
										end;
									1:
										begin
											if myprompt.curPrompt = 'Y' then
												begin
													doCR(2, procs);
													ListTextFile('Disconnect', AppVRefNum, filesDir, false, procs);
													longint(ModulePrivates^^[ModuleID]) := 2;
												end
											else
												begin
													longint(ModulePrivates^^[ModuleID]) := 0;
													doCR(1, procs);
													popModule(procs);
												end;
										end;
									2:
										begin
											GetDateTime(l);
											l1 := l - loginTime;
											l := l1 div 60;
											x := l1 mod 60;
											NumToString(l, s1);
											NumToString(longint(x), s2);
											SendANSIString(concat('You were connected ', s1, ' minutes, ', s2, ' seconds.'), true, procs);
											Disconnect(procs);
										end;
									otherwise
								end;
							end;
				end;
	end;

end.