unit PAPause;
{PA host: v1.0b4d6}

{Copyright ©1992-1994, Colen Garoutte-Carson}
{All Rights Reserved.}

{This source code may be modified and distributed freely, but only for use with}
{Public Address BBS Software}

interface
uses
	ClassicSDK, BBSHeaders;

{$I ProdDisplayTypes.inc}

procedure MAIN (AllGlobals: PDHostPtr);

implementation
{$I ProdDisplayABI.inc}

procedure MAIN (AllGlobals: PDHostPtr);
	begin
		with AllGlobals^ do
			if CompatRef = $0100B002 then
				case Message of
					XUserActive:
						begin
							if PDWordPtr(PDAt(PDUser(AllGlobals),3686))^ <> -1 then	{This is done so two pauses do get printed on the same line}
								PausePrompt(concat(ANSIToken, 'P', ANSIToken, '6[PAUSE]'), procs);
							popModule(procs);
						end;
				end;
	end;

end.
