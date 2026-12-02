unit PAPause;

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
				case Message of
					XUserActive:
						begin
							if OnlineUsers^^[ActiveEntry]^^.PauseCRs <> -1 then	{This is done so two pauses do get printed on the same line}
								PausePrompt(concat(ANSIToken, 'P', ANSIToken, '6[PAUSE]'), procs);
							popModule(procs);
						end;
				end;
	end;

end.
