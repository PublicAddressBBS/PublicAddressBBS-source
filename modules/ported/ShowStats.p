unit PAShowStats;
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
	var
		x: integer;
		z, s: str255;

	procedure Print (what: str255);
		begin
			with AllGlobals^ do
				begin
					doCR(1, procs);
					SendANSIString(what, true, procs);
				end;
		end; {print}

	begin
		with AllGlobals^ do
			if CompatRef = $0100B002 then
				case Message of
					XUserActive:
						with OnlineUsers^^[ActiveEntry]^^ do
							begin
								ClearScreen(procs);
								Print('Your Current Statistics:');
								doCR(1, procs);
								Print(concat('You Are   : ', theUser.handle));
								Print(concat('From      : ', theUser.cityState));
								print(concat('Phone     : ', theUser.phone));
								NumToString(longint(theUser.secLev), s);
								print(concat('SL        : ', s));
								NumToString(theUser.Credits, s);
								print(concat('Credits   : ', s));
								IUDateString(theUser.firstCall, shortDate, s);
								if theUser.lastCall <> 0 then
									IUDateString(theUser.lastCall, shortDate, z)
								else
									z := 'NEVER';
								print(concat('First On  : ', s, ' - Last On   : ', z));
								NumToString(longint(theUser.totCalls), s);
								NumToString(longint(theUser.callsToday), z);
								print(concat('Tot. Calls: ', s, ' - Calls Today: ', z));
								NumToString(theUser.totTimeOnline, s);
								MakeTimeString(theUser.totTimeOnline, false, @s, procs);
								if theUser.totCalls > 0 then
									MakeTimeString(theUser.totTimeOnline div theUser.totCalls, false, @z, procs)
								else
									z := '0';
								print(concat('Time On   : ', s, ' - Avg Time Per Call: ', z));

								doCR(1, procs);
								print('Flags:');
								for x := 1 to 48 do
									if theUser.flags[x] then
										print(concat(' ', allFlags^^[x]));

								doCR(2, procs);
								popModule(procs);
							end;
				end;
	end;

end.