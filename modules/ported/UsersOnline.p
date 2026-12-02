unit PAUsersOnline;
{PA filename: OnlineUsers}

{Copyright ©1992-1994, Colen Garoutte-Carson}
{All Rights Reserved.}

{This source code may be modified and distributed freely, but only for use with}
{Public Address BBS Software}

interface
uses
	ClassicSDK, BBSHeaders;

procedure MAIN (AllGlobals: allGlobalsPtr);

implementation

function longintString (i: longint): string;				{convert integer to string}
	var
		t: str255;
	begin
		NumToString(i, t);
		longintString := t
	end;

function space_it (it: string; how_long: integer; inFront, shorten: boolean): str255;
{make sure a string is a certain length, appending spaces if it isn't}
	var
		temp: string;
		int: integer;
	begin
		temp := it;
		if byte(temp[0]) < how_long then
			begin
				if inFront then
					begin
						if byte(temp[0]) > 0 then
							for int := 1 to byte(temp[0]) do
								temp[int + (how_long - byte(temp[0]))] := temp[int];
						for int := 1 to how_long - byte(temp[0]) do
							temp[int] := ' ';
					end
				else
					for int := (byte(temp[0]) + 1) to how_long do
						temp[int] := ' ';
				temp[0] := chr(how_long);
			end
		else if shorten then
			temp[0] := chr(how_long);
		space_it := temp
	end;

procedure MAIN (AllGlobals: allGlobalsPtr);
	var
		x, y, l: longint;
		aStr: str255;
	begin
		with AllGlobals^ do
			if CompatRef = CompatReference then
				case Message of
					XUserActive:
						begin
							x := 0;		{Gotta find out how many users are really online, excluding the current one}
							for l := 1 to numUsersOnline do
								if OnlineUsers^^[l] <> nil then
									x := x + 1;
							if x > 0 then
								begin
									DoCR(2, procs);
									SendANSIString(concat(ANSIToken, 'PUser                                    Age Sex Module', CR, LF), true, procs);
									y := OnlineUsers^^[ActiveEntry]^^.theUser.scrnWidth;
									if y > 70 then
										y := 70;
									aStr[0] := chr(y - 1);
									for l := 1 to y - 1 do
										aStr[l] := '_';
									aStr := concat(ANSIToken, 'B', aStr, ANSIToken, 'P', CR, LF);
									SendANSIString(aStr, true, procs);
									for l := 1 to numUsersOnline do
										if OnlineUsers^^[l] <> nil then
											begin
												if not OnlineUsers^^[l]^^.LoggedOn then
													aStr := '<Login>                                         '
												else
													begin
														aStr := space_it(concat(OnlineUsers^^[l]^^.theUser.handle, ' #', longintString(OnlineUsers^^[l]^^.theUser.UserNumber)), 40, false, true);
														aStr := concat(aStr, space_it(longintString(age(OnlineUsers^^[l]^^.theUser.born, procs)), 5, false, true));
														if OnlineUsers^^[l]^^.theUser.gender then
															aStr := concat(aStr, 'M  ')
														else
															aStr := concat(aStr, 'F  ');
													end;
												aStr := concat(aStr, ModuleIndex^^[OnlineUsers^^[l]^^.curModule], CR, LF);
												SendANSIString(aStr, true, procs);
											end;
									DoCR(1, procs);
								end;
							popModule(procs);
						end;
				end;
	end;

end.