unit PASysOpChat;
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
										PDWordPtr(PDAt(PDUser(AllGlobals),1164))^ := TheUser.scrnWidth - 1;
										SetPromptType(NormalPrompt, procs);
										PDAt(PDUser(AllGlobals),1698)^ := 0;
										DoCR(1, procs);
										PromptUser(procs);
										longint(ModulePrivates^^[ModuleID]) := 2;
									end;
								2:
									begin
										DoCR(1, procs);
										{Original bounded string helper writes length+1, preserving unused tail.}
BlockMove(PDAt(PDUser(AllGlobals),2366),PDInput(AllGlobals),
          Length(PDStringPtr(PDAt(PDUser(AllGlobals),2366))^)+1);
										PDStringPtr(PDAt(PDUser(AllGlobals),2366))^ := '';
										ReprintPrompt(procs);
									end;
								otherwise
							end;
					XExitSysOpChat:
						begin
							longint(OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID]) := 0;
							if PDAt(PDUser(AllGlobals),2727)^ <> 0 then
								SendANSIString(concat(CR, LF, LF, ANSIToken, 'PExiting ', ANSIToken, 'BSysOp', ANSIToken, 'P chat...', CR, LF, LF), true, procs);
							{The host owns chat-window and suspended-session cleanup.}
							PDExitSysOpChat(procs);
						end;
				end;
	end;

end.