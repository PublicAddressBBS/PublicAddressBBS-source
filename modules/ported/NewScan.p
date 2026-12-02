unit PANewScan;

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
	begin
		with AllGlobals^ do
			if CompatRef = CompatReference then
				with OnlineUsers^^[ActiveEntry]^^ do
					case Message of
						XUserActive:
							case longint(ModulePrivates^^[ModuleID]) of
								0:
									begin
										longint(ModulePrivates^^[ModuleID]) := 1;
										SendToModule('NEWM', nil, 0, 'MSGS', procs);
									end;
								1:
									begin
										longint(ModulePrivates^^[ModuleID]) := 0;
										popModule(procs);
										SendToModule('NEWF', nil, 0, 'TRNS', procs);
									end;
							end;
					end;
	end;
end.