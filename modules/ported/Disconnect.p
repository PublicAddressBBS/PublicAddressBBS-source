unit PADisconnect;
{PA host: v1.0b4d6}

{Copyright ©1992-1994, Colen Garoutte-Carson}
{All Rights Reserved.}

{This source code may be modified and distributed freely, but only for use with}
{Public Address BBS Software}

interface
uses
	ClassicSDK, BBSHeaders;

{$I ProdNavigationTypes.inc}

procedure MAIN (AllGlobals: PNGlobalsPtr);

implementation

procedure MAIN (AllGlobals: PNGlobalsPtr);
	begin
		with AllGlobals^ do
			if CompatRef = $0100B002 then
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
											{Prod delegates the final disconnect without Dev duration output.}
											Disconnect(procs);
										end;
									otherwise
								end;
							end;
				end;
	end;

end.
