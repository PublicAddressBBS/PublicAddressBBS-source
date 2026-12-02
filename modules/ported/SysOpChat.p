unit PASysOpChat;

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
						with onLineUsers^^[ActiveEntry]^^ do
							case longint(ModulePrivates^^[ModuleID]) of
								0:
									begin
										SendANSIString(concat(ANSIToken, 'P'), true, procs);
										ClearScreen(procs);
										SendANSIString(concat('The ', ANSIToken, 'BSysOp', ANSIToken, 'P is here...', CR, LF), true, procs);
										longint(ModulePrivates^^[ModuleID]) := 1;
									end;
								1:
									begin
										ClearPrompt(procs);
										myPrompt.promptLength := TheUser.scrnWidth - 1;
										SetPromptType(NormalPrompt, procs);
										myPrompt.wrap := atWord;
										DoCR(1, procs);
										PromptUser(procs);
										longint(ModulePrivates^^[ModuleID]) := 2;
									end;
								2:
									begin
										DoCR(1, procs);
										myPrompt.curPrompt := myPrompt.excess;
										myPrompt.excess := '';
										ReprintPrompt(procs);
									end;
								otherwise
							end;
					XExitSysOpChat:
						begin
							longint(OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID]) := 0;
							if OnlineUsers^^[ActiveEntry]^^.inSysOpChat then
								SendANSIString(concat(CR, LF, LF, ANSIToken, 'PExiting ', ANSIToken, 'BSysOp', ANSIToken, 'P chat...', CR, LF, LF), true, procs);
						end;
				end;
	end;

end.