unit PAQuit;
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
						begin
							{Prod leaves one parent frame; Dev popped twice.}
							popModule(procs);
						end;
				end;
	end;

end.
