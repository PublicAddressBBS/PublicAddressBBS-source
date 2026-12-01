unit Pause;

{$ifndef PA_CROSS}{$mode macpas}{$endif}
{Copyright ©1992-1994, Colen Garoutte-Carson}
{All Rights Reserved.}

{This source code may be modified and distributed freely, but only for use with}
{Public Address BBS Software}

interface
uses
	BBSHeaders;

procedure MAIN (AllGlobals: allGlobalsPtr);
{$ifdef PA_CROSS}cdecl;{$endif}

implementation

procedure MAIN (AllGlobals: allGlobalsPtr);
{$ifdef PA_CROSS}cdecl; public name 'pa_module_main';{$endif}
	begin
		with AllGlobals^ do
			if CompatRef = CompatReference then
				case Message of
					XUserActive:
						begin
							if OnlineUsers^^[ActiveEntry]^^.PauseCRs <> -1 then	{This is done so two pauses do get printed on the same line}
								PausePrompt(concat(ANSIToken, 'P', ANSIToken, '6[PAUSE WIN-DEV]'), procs);
							popModule(procs);
						end;
				end;
	end;

end.
