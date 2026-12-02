unit PAYesterdayLog;
{PA filename: Show Yesterday Log}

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
		l1: longint;
		aStr: str255;
	begin
		with AllGlobals^ do
			if CompatRef = CompatReference then
				case Message of
					XUserActive:
						begin
							GetDateTime(l1);
							l1 := l1 - 86400;
							IUDateString(l1, shortDate, aStr);
							DoCR(2, procs);
							if FileExists(aStr, AppVRefNum, LogsDir, procs) then
								ListTextFile(aStr, AppVRefNum, LogsDir, false, procs)
							else
								SendANSIString('Log empty', false, procs);
							DoCR(2, procs);
							popModule(procs);
						end;
				end;
	end;

end.