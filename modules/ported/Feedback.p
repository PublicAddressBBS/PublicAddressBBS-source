unit PAFeedback;
{PA host: v1.0b4d6}
{PA filename: Feedback}

{Copyright ©1992-1994, Colen Garoutte-Carson}
{All Rights Reserved.}

{This source code may be modified and distributed freely, but only for use with}
{Public Address BBS Software}

interface
uses
	ClassicSDK, BBSHeaders;

procedure MAIN (AllGlobals: allGlobalsPtr);

implementation

{$I ProdMailABI.inc}

const
	ListBox = 1;
	Add = 2;
	Edit = 3;
	Delete = 4;

	DefaultItem = 3;
	UserNum = 5;
	Notes = 7;

type
	FeedbackUserHand = ^FeedbackUserPtr;
	FeedbackUserPtr = ^FeedbackUserArr;
	FeedbackUserRec = record
			TheUserNum: longint;
			Notes: string[40];
		end;
	FeedbackUserArr = array[1..9999] of FeedbackUserRec;

	UserVarsHand = ^UserVarsPtr;
	UserVarsPtr = ^UserVars;
	UserVars = record
			stage: integer;
			FeedbackTo: longint;
			theTitle: string[40];
		end;

{'SEND' IMC}
	SendMailPtr = ^SendMailRec;
	SendMailRec = record
			sendTo: longint; {if zero use string to find number}
			sendToString: string[61];	{if blank, name found with sendTo number}
			toAnon: boolean;
			Title: string[51];		{if blank will prompt for one}
			ToFido: boolean;
			ToFidoZone: integer;
			ToFidoI: integer;
			ToFidoII: integer;
			AllowAnon: boolean;
			AllowFile: boolean;
		end;

var
	FeedbackUsers: FeedbackUserHand;
	NumUsers: integer;
	visDlg: boolean;
	prefsDialog: dialogPtr;
	LastClick: longint;
	lastClickItem: integer;
	TheList: ListHandle;
	tempAllGlobals: PMHostPtr;

{THINK $02A8/$0316 builds a 256-bit set from the low words.
 IDs above255 are unknown, except when their low word wraps into1..255.
 The full ID is still used for the subsequent short-user-list lookup.
 The original set constructor can overrun its scratch buffer for upper>255;
 this helper preserves its membership result without reproducing corruption
 of compiler-specific local scratch storage.
 Keep this historical predicate rather than MPW's optimized LongInt range.}
function FeedbackUserInSet(userNumber,total:LongInt):Boolean;
var candidate:Integer;upper:LongInt;
begin
 candidate:=LoWord(userNumber);upper:=LoWord(total);
 if upper<0 then upper:=upper+65536;
 FeedbackUserInSet:=(candidate>=1) and (candidate<=255) and (candidate<=upper)
end;

procedure ChangeFDBKItem (theItem: FeedbackUserRec; WhichOne: integer);
	begin
		FeedbackUsers^^[whichOne] := theItem;
		ChangedResource(handle(FeedbackUsers));
		WriteResource(handle(FeedbackUsers));
	end;

procedure AddFDBKItem (theItem: FeedbackUserRec);
	begin
		NumUsers := NumUsers + 1;
		sethandleSize(handle(FeedbackUsers), NumUsers * sizeOf(FeedbackUserRec));
		FeedbackUsers^^[NumUsers] := theItem;
		ChangedResource(handle(FeedbackUsers));
		WriteResource(handle(FeedbackUsers));
	end;

procedure DeleteFDBKItem (whichOne: integer);
	var
		x: integer;
	begin
		if whichOne < NumUsers then
			BlockMove(@FeedbackUsers^^[whichOne + 1], @FeedbackUsers^^[whichOne], sizeOf(FeedbackUserRec) * (NumUsers - whichOne));
		NumUsers := NumUsers - 1;
		SetHandleSize(handle(FeedbackUsers), NumUsers * sizeOf(FeedbackUserRec));
		ChangedResource(handle(FeedbackUsers));
		WriteResource(handle(FeedbackUsers));
	end;

function longcstr (i: longint): str255;				{convert integer to string}
	var
		t: str255;
	begin
		NumToString(i, t);
		longcstr := t;
	end;

procedure updateList (theDialog: dialogPtr; itemNo: integer);
	var
		itemType: integer;
		item: handle;
		box: rect;
		myRegion: RgnHandle;
	begin

		GetDItem(theDialog, itemNo, itemType, item, box);
		myRegion := NewRgn;
		box.top := box.top - 1;
		box.bottom := box.bottom + 1;
		box.left := box.left - 1;
		RectRgn(myRegion, box);
		LUpdate(myRegion, TheList);
		DisposeRgn(myRegion);
		FrameRect(box);

	end;

procedure clobber (theDialog: DialogPtr);
	begin

		if theDialog = PrefsDialog then
			begin
				visDlg := false;
				LDispose(TheList);
				UnlockModule(tempAllGlobals^.procs);
			end;
		disposeDialog(theDialog);

	end;

procedure close (theDialog: DialogPtr);
	begin

		BBSRmveDlog(theDialog, tempAllGlobals^.procs);

	end;

procedure Edit1event (item: integer; theEvent: EventRecord; theDialog: DialogPtr);
	var
		x: integer;
		theItem: FeedbackUserRec;
		cSize: point;
		s: str255;
	begin

		with tempAllGlobals^ do
			case item of
				OK:
					begin
						GetEB(theDialog, Notes, @s, procs);
						theItem.Notes := s;
						theItem.TheUserNum := GetEBVal(theDialog, UserNum, procs);
						ChangeFDBKItem(theItem, lastClickItem + 1);
						SetPt(cSize, 0, lastClickItem);
						if FeedbackUserInSet(theItem.TheUserNum,totalUsers) then
							s := shortUserList^^[theItem.TheUserNum].handle
						else
							s := '>>UNKNOWN<<';
						s := concat(s, ' #', longcstr(theitem.theUserNum), '/', theItem.Notes);
						LSetCell(@s[1], length(s), cSize, TheList);
						BBSRmveDlog(theDialog, procs);
					end;
				Cancel:
					BBSRmveDlog(theDialog, procs);
				otherwise
			end;

	end;

procedure DoEdit1Item (WhichItem: integer);
	var
		EditDlg: dialogPtr;
		dummy: boolean;
		itemType, x: integer;
		item: handle;
		box: rect;
	begin
		EditDlg := GetNewDialog(129, nil, pointer(-1));
		with tempAllGlobals^ do
			begin
				dummy := BBSDialog(EditDlg, @Edit1event, @close, @clobber, true, procs);
				GetFNum('Geneva', x);
				SetDlgFont(x, 9, procs);
				QuasiModal(EditDlg, true, procs);
				GetDItem(EditDlg, DefaultItem, itemType, item, box);
				SetDItem(EditDlg, DefaultItem, itemType, handle(procs[DefaultUserItemProc]), box);
				SetEB(EditDlg, Notes, FeedbackUsers^^[WhichItem].Notes, procs);
				SetEBVal(EditDlg, UserNum, FeedbackUsers^^[WhichItem].TheUserNum, procs);
			end;
		ShowWindow(EditDlg);
	end;

procedure Add1event (item: integer; theEvent: EventRecord; theDialog: DialogPtr);
	var
		x: integer;
		theItem: FeedbackUserRec;
		cSize: point;
		s: str255;
	begin

		with tempAllGlobals^ do
			case item of
				OK:
					begin
						GetEB(theDialog, Notes, @s, procs);
						theItem.Notes := s;
						theItem.TheUserNum := GetEBVal(theDialog, UserNum, procs);
						AddFDBKItem(theItem);
{NumUsers := NumUsers + 1;}
						x := LAddRow(1, (NumUsers - 1), TheList);
						SetPt(cSize, 0, (NumUsers - 1));
						if FeedbackUserInSet(theItem.TheUserNum,totalUsers) then
							s := shortUserList^^[theItem.TheUserNum].handle
						else
							s := '>>UNKNOWN<<';
						s := concat(s, ' #', longcstr(theitem.theUserNum), '/', theItem.Notes);
						LSetCell(@s[1], length(s), cSize, TheList);
						BBSRmveDlog(theDialog, procs);
					end;
				Cancel:
					BBSRmveDlog(theDialog, procs);
				otherwise
			end;

	end;

procedure DoAdd1Item (WhichItem: integer);
	var
		EditDlg: dialogPtr;
		dummy: boolean;
		itemType, x: integer;
		item: handle;
		box: rect;
	begin
		EditDlg := GetNewDialog(129, nil, pointer(-1));
		dummy := BBSDialog(EditDlg, @Add1event, @close, @clobber, true, tempAllGlobals^.procs);
		GetFNum('Geneva', x);
		SetDlgFont(x, 9, tempAllGlobals^.procs);
		QuasiModal(EditDlg, true, tempAllGlobals^.procs);
		GetDItem(EditDlg, DefaultItem, itemType, item, box);
		SetDItem(EditDlg, DefaultItem, itemType, handle(tempAllGlobals^.procs[DefaultUserItemProc]), box);
		ShowWindow(EditDlg);
	end;

procedure DoDelete1Item (WhichItem: integer);
	begin
		DeleteFDBKItem(WhichItem);
		LDelRow(1, WhichItem - 1, TheList);
	end;

procedure event (item: integer; theEvent: EventRecord; theDialog: DialogPtr);
	var
		dummy: boolean;
		myPt, thePt: point;
		now: longint;
	begin

		case item of
			Edit:
				begin
					SetPt(myPt, 0, 0);
					if LGetSelect(true, myPt, TheList) then
						begin
							LastClickItem := myPt.v;
							DoEdit1Item(myPt.v + 1)
						end
					else
						SysBeep(1);
				end;
			Add:
				begin
					if NumUsers < 8 then
						DoAdd1Item(myPt.v + 1)
					else
						BetterAlertUser('Sorry, there is a maximum of 8 feedback addresses', tempAllGlobals^.procs);
				end;
			Delete:
				begin
					SetPt(myPt, 0, 0);
					if LGetSelect(true, myPt, TheList) then
						DoDelete1Item(myPt.v + 1)
					else
						SysBeep(1);
				end;
			ListBox:
				begin
					thePt := theEvent.where;
					GlobalToLocal(thePt);
					dummy := LClick(thePt, 0, TheList);
					SetPt(myPt, 0, 0);
					if LGetSelect(true, myPt, TheList) then
						begin
							now := tickCount;
							if LastClickItem = myPt.v then
								begin
									if LastClick + GetDblTime >= now then
										DoEdit1Item(LastClickItem + 1)
									else
										LastClick := now;
								end
							else
								begin
									LastClickItem := myPt.v;
									LastClick := now;
								end;
						end
					else
						begin
							LastClick := 0;
							LastClickItem := -1;
						end;
				end;
			otherwise
		end;

	end;

function GetIndStr (theID, index: Integer): Str255;
	var
		theString: Str255;
	begin
		GetIndString(theString, theID, index);
		GetIndStr := theString;
	end;  { of func GetIndStr }

procedure MAIN (AllGlobals: allGlobalsPtr);
	var
		x, y: integer;
		dummy: boolean;
		s, z: str255;
		box, box2: rect;
		itemType: integer;
		item: handle;
		err: OSErr;
		l: longint;
		MySendRec: SendMailRec;
        destinationID: Integer;
		cSize: point;
	begin
		with PMHostPtr(AllGlobals)^ do
			if CompatRef = $0100B002 then
				begin
					case Message of
						XPref:
							begin
								if visDlg then
									SelectWindow(prefsDialog)
								else
									begin
										visDlg := true;
										prefsDialog := GetNewDialog(128, nil, pointer(-1));
										SetWTitle(PrefsDialog, Modules^^[ModuleID]^^.name);
										LockModule(procs);
										dummy := BBSDialog(PrefsDialog, @event, @close, @clobber, false, procs);
										GetFNum('Geneva', x);
										SetDlgFont(x, 9, procs);
										LastClick := 0;
										LastClickItem := -1;
										GetDItem(PrefsDialog, ListBox, itemType, item, box);
										SetDItem(PrefsDialog, ListBox, itemType, @updateList, box);
										box.right := box.right - SBarWidth;
										SetRect(box2, 0, 0, 1, 0);
										SetPt(cSize, 0, 0);
										TheList := LNew(box, box2, cSize, 0, PrefsDialog, false, false, false, true);
										if NumUsers > 0 then
											for y := 1 to NumUsers do
												begin
													x := LAddRow(1, (y - 1), TheList);
													SetPt(cSize, 0, (y - 1));
													if FeedbackUserInSet(FeedbackUsers^^[y].theUserNum,totalUsers) then
														s := shortUserList^^[FeedbackUsers^^[y].theUserNum].handle
													else
														s := '>>UNKNOWN<<';
													s := concat(s, ' #', longcstr(FeedbackUsers^^[y].theUserNum), '/', FeedbackUsers^^[y].Notes);
													LSetCell(@s[1], length(s), cSize, TheList);
												end; {for}
										LDoDraw(true, TheList);
										ShowWindow(PrefsDialog);
									end;
							end;
						XInitialize:
							begin
								tempAllGlobals := PMHostPtr(AllGlobals);
								FeedbackUsers := FeedbackUserHand(Get1Resource('FDBK', 0));
								NumUsers := GetHandleSize(handle(FeedbackUsers)) div sizeOf(FeedbackUserRec);
								if NumUsers > 8 then
									NumUsers := 8;
							end;
						XConnect:
							begin
								OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID] := NewHandleClear(sizeOf(UserVars));
								CheckErr(Memerror, 'AllocVars', procs);
								MoveHHi(OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID]);
								UserVarsHand(OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID])^^.stage := 1;
							end;
						XUserActive:
							with OnlineUsers^^[ActiveEntry]^^ do
								begin
									HLock(ModulePrivates^^[ModuleID]);
									with UserVarsHand(ModulePrivates^^[ModuleID])^^ do
										begin
											case stage of
												1:
													if NumUsers <= 0 then
														begin
															if TotalUsers > 0 then
																z := shortUserList^^[1].handle
															else
																z := 'SysOp';
															SendANSIString(concat(CR, LF, LF, LF, 'Sending feedback to ', z, ' #1', CR, LF), true, procs);
															with MySendRec do
																begin
																	sendTo := 1; {if zero use string to find number}
																	sendToString := '';	{if blank, name found with sendTo number}
																	toAnon := false;
																	Title := '';		{if blank will prompt for one}
																	ToFido := false;
																	AllowAnon := true;
																	AllowFile := true;
																end;
															{The original v1 lookup selects the first enabled SNDM module.}
                                    if PMFindModuleByType('SNDM',destinationID,procs) then
                                        SendToModuleByID('SEND',@MySendRec,130,destinationID,procs);
															stage := 1000;
														end
													else
														begin
															for x := 1 to NumUsers do
																begin
																	myPrompt.autoAccepts[x] := acceptHand(NewHandleClear(SizeOf(acceptRec)));
																	MoveHHi(handle(myPrompt.autoAccepts[x]));
																	NumToString(longint(x + 1), s);
																	myPrompt.autoAccepts[x]^^.theChar := s[1];
																	if FeedbackUserInSet(FeedbackUsers^^[x].TheUserNum,totalUsers) then
																		myPrompt.autoAccepts[x]^^.DisplayWord := shortUserList^^[FeedbackUsers^^[x].TheUserNum].handle
																	else
																		myPrompt.autoAccepts[x]^^.DisplayWord := '>>UNKNOWN<<';
																	myPrompt.autoAccepts[x]^^.MakePrompt := s[1];
																end;
															x := NumUsers + 1;
															myPrompt.autoAccepts[x] := acceptHand(NewHandleClear(SizeOf(acceptRec)));
															MoveHHi(handle(myPrompt.autoAccepts[x]));
															myPrompt.autoAccepts[x]^^.theChar := CR;
															if TotalUsers > 0 then
																z := shortUserList^^[1].handle
															else
																z := 'SysOp';
															myPrompt.autoAccepts[x]^^.DisplayWord := z;
															myPrompt.autoAccepts[x]^^.MakePrompt := '1';

															x := NumUsers + 2;
															myPrompt.autoAccepts[x] := acceptHand(NewHandleClear(SizeOf(acceptRec)));
															MoveHHi(handle(myPrompt.autoAccepts[x]));
															myPrompt.autoAccepts[x]^^.theChar := '1';
															if TotalUsers > 0 then
																z := shortUserList^^[1].handle
															else
																z := 'SysOp';
															myPrompt.autoAccepts[x]^^.DisplayWord := z;
															myPrompt.autoAccepts[x]^^.MakePrompt := '1';

															x := NumUsers + 3;
															myPrompt.autoAccepts[x] := AcceptHand(NewHandle(SizeOf(AcceptRec)));
															MoveHHi(handle(myPrompt.autoAccepts[x]));
															myPrompt.autoAccepts[x]^^.theChar := 'Q';
															myPrompt.autoAccepts[x]^^.DisplayWord := 'Quit';
															myPrompt.autoAccepts[x]^^.makePrompt := 'Q';

															SendANSIString(concat(CR, LF, LF, LF, 'Send feedback to who:', CR, LF), true, procs);

															if TotalUsers > 0 then
																s := concat(shortUserList^^[1].handle, ' (System Operator)')
															else
																s := 'System Operator';
															SendANSIString(concat(CR, LF, '[1] ', s), true, procs);
															if NumUsers > 0 then
																for x := 1 to NumUsers do
																	begin
																		NumToString(longint(x + 1), s);

																		if FeedbackUserInSet(FeedbackUsers^^[x].TheUserNum,totalUsers) then
																			z := shortUserList^^[FeedbackUsers^^[x].TheUserNum].handle
																		else
																			z := '>>UNKNOWN<<';
																		SendANSIString(concat(CR, LF, '[', s, '] ', z, ' (', FeedbackUsers^^[x].Notes, ')'), true, procs);
																	end;
															doCR(2, procs);
															ClearPrompt(procs);
															myPrompt.promptLine := concat('Send feedback to [1]? ', ANSIToken, '7');
															myPrompt.promptLength := 1;
															myPrompt.allowChars := '1Q';
															if NumUsers > 0 then
																for l := 1 to NumUsers do
																	myPrompt.allowChars := concat(myPrompt.allowChars, longcstr(l + 1));
															myPrompt.filterInput := Chr(1);
															SetPromptType(AutoAccept, procs);
															myPrompt.capitalize := Chr(1);
															myPrompt.numAuto := NumUsers + 3;
															PromptUser(procs);
															stage := 2;
														end;
												2:
													begin
														if myprompt.curPrompt = '' then
															myprompt.curPrompt := '1';
														case myprompt.curPrompt[1] of
															'Q':
																FeedbackTo := 0;
															'1':
																FeedbackTo := 1;
															otherwise
																begin
																	StringToNum(myPrompt.curPrompt, l);
																	FeedbackTo := FeedbackUsers^^[loWord(l) - 1].TheUserNum
																end;
														end; {case}
														if FeedbackTo = 0 then
															begin
																doCR(1, procs);
																stage := 1;
																popModule(procs);
															end
														else
															begin
																with MySendRec do
																	begin
																		sendTo := FeedbackTo; {if zero use string to find number}
																		sendToString := '';	{if blank, name found with sendTo number}
																		toAnon := false;
																		Title := '';		{if blank will prompt for one}
																		ToFido := false;
																		AllowAnon := true;
																		AllowFile := true;
																	end;
																{The original v1 lookup selects the first enabled SNDM module.}
                                    if PMFindModuleByType('SNDM',destinationID,procs) then
                                        SendToModuleByID('SEND',@MySendRec,130,destinationID,procs);
																stage := 1000;
															end;
													end;
												1000:
													begin
														doCR(1, procs);
														stage := 1;
														popModule(procs);
													end;
												otherwise
											end;
										end;
									HUnLock(ModulePrivates^^[ModuleID]);
								end;
						XDisconnect:
							disposHandle(OnlineUsers^^[ActiveEntry]^^.ModulePrivates^^[ModuleID]);
						XShutDown:
							ReleaseResource(handle(FeedbackUsers));
					end;
				end;

	end;
end.
