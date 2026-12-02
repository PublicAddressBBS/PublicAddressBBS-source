unit PAMainMenu;
{PA filename: Main Menu}

{Copyright ©1992-1994, Colen Garoutte-Carson}
{All Rights Reserved.}

{This source code may be modified and distributed freely, but only for use with}
{Public Address BBS Software}

interface
uses
	ClassicSDK, BBSHeaders;

procedure MAIN (AllGlobals: allGlobalsPtr);

implementation

const
	EditB = 5;
	AddB = 6;
	DeleteB = 7;
	MenuItemList = 8;
	ANSIName = 2;
	ASCIIName = 3;

	DefaultItem = 3;
	Key = 5;
	Displayed = 7;
	ModKeyword = 9;
	KeySL = 11;
	FlagPU = 12;

type
	MenuKeyHand = ^MenuKeyPtr;		{Starts with same data as AcceptHand, so is interchangable}
	MenuKeyPtr = ^MenuKeyRec;
	MenuKeyRec = record
			TheChar: char;
			DisplayWord: str255;
			ModuleKeyword: str255;
			KeySecLev: integer;
			KeyFlag: integer;
		end;

	myMenuIndexHand = ^myMenuIndexPtr;
	myMenuIndexPtr = ^myMenuIndexArr;
	myMenuIndexArr = array[1..99999] of MenuKeyRec;

	myAutosHand = ^myAutosPtr;
	myAutosPtr = ^myAutos;
	myAutos = array[1..99999] of AcceptHand;

var
	NumItems: integer;
	Items: myAutosHand;
	TheMenuHand: myMenuIndexHand;
	QuestionMark: AcceptHand;
	visPref: boolean;
	PrefDlg: DialogPtr;
	ItemList: ListHandle;
	LastClickItem: integer;
	LastClick: longint;
	tempAllGlobals: AllGlobalsPtr;

procedure ChangeMNUKItem (theItem: MenuKeyRec; WhichOne: integer);
	begin
		TheMenuHand^^[whichOne] := theItem;
		ChangedResource(handle(TheMenuHand));
		WriteResource(handle(TheMenuHand));
		Items^^[whichOne]^^.TheChar := theItem.theChar;
		Items^^[whichOne]^^.DisplayWord := theItem.DisplayWord;
		Items^^[whichOne]^^.makePrompt := theItem.ModuleKeyword;
	end;

procedure AddMNUKItem (theItem: MenuKeyRec);
	begin
		NumItems := NumItems + 1;
		sethandleSize(handle(TheMenuHand), NumItems * sizeOf(MenuKeyRec));
		TheMenuHand^^[NumItems] := theItem;
		ChangedResource(handle(TheMenuHand));
		WriteResource(handle(TheMenuHand));
		SetHandleSize(handle(items), NumItems * 4);
		Items^^[NumItems] := AcceptHand(NewHandle(sizeOf(AcceptRec)));
		Items^^[NumItems]^^.TheChar := theItem.theChar;
		Items^^[NumItems]^^.DisplayWord := theItem.DisplayWord;
		Items^^[NumItems]^^.makePrompt := theItem.ModuleKeyword;
	end;

procedure DeleteMNUKItem (whichOne: integer);
	var
		x: integer;
	begin
		disposHandle(handle(Items^^[whichOne]));
		Items^^[whichOne]^ := nil;
		if whichOne < NumItems then
			begin
				BlockMove(@Items^^[whichOne + 1], @Items^^[whichOne], 4 * (NumItems - whichOne));
				BlockMove(@TheMenuHand^^[whichOne + 1], @TheMenuHand^^[whichOne], sizeOf(MenuKeyRec) * (NumItems - whichOne));
			end;
		NumItems := NumItems - 1;
		SetHandleSize(handle(Items), NumItems * 4);
		SetHandleSize(handle(TheMenuHand), NumItems * sizeOf(MenuKeyRec));
		ChangedResource(handle(TheMenuHand));
		WriteResource(handle(TheMenuHand));
	end;

function longcstr (i: longint): str255;				{convert integer to string}
	var
		t: str255;
	begin
		NumToString(i, t);
		longcstr := t;
	end;

function cstr (i: integer): str255;				{convert integer to string}
	var
		t: str255;
	begin
		NumToString(i, t);
		cstr := t;
	end;

procedure clobber (theDialog: DialogPtr);
	begin

		if theDialog = PrefDlg then
			begin
				visPref := false;
				LDispose(ItemList);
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
		theItem: MenuKeyRec;
		cSize: point;
		s: str255;
	begin

		with tempAllGlobals^ do
			case item of
				OK:
					begin
						GetEB(theDialog, Key, @s, procs);
						theItem.TheChar := s[1];
						GetEB(theDialog, Displayed, @theItem.DisplayWord, procs);
						GetEB(theDialog, ModKeyword, @theItem.ModuleKeyword, procs);
						theItem.KeySecLev := GetEBVal(theDialog, KeySL, procs);
						theItem.KeyFlag := GetCtlVal(theDialog, FlagPU, procs) - 1;
						ChangeMNUKItem(theItem, lastClickItem + 1);
						SetPt(cSize, 0, lastClickItem);
						s := concat(TheMenuHand^^[lastClickItem + 1].TheChar, '/', TheMenuHand^^[lastClickItem + 1].DisplayWord, '/', TheMenuHand^^[lastClickItem + 1].ModuleKeyWord, '/', cstr(TheMenuHand^^[lastClickItem + 1].KeySecLev), ' ');
						LSetCell(@s[1], length(s), cSize, ItemList);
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
		itemType: integer;
		item: handle;
		box: rect;
	begin
		EditDlg := GetNewDialog(129, nil, pointer(-1));
		with tempAllGlobals^ do
			begin
				dummy := BBSDialog(EditDlg, @Edit1event, @close, @clobber, true, procs);
				QuasiModal(EditDlg, true, procs);
				GetDItem(EditDlg, DefaultItem, itemType, item, box);
				SetDItem(EditDlg, DefaultItem, itemType, handle(procs[DefaultUserItemProc]), box);
				SetEB(EditDlg, Key, TheMenuHand^^[WhichItem].theChar, procs);
				SetEB(EditDlg, Displayed, TheMenuHand^^[WhichItem].DisplayWord, procs);
				SetEB(EditDlg, ModKeyword, TheMenuHand^^[WhichItem].ModuleKeyword, procs);
				SetEBVal(EditDlg, KeySL, TheMenuHand^^[WhichItem].KeySecLev, procs);
				SetCtlVal(EditDlg, FlagPU, TheMenuHand^^[WhichItem].KeyFlag + 1, procs);
			end;
		ShowWindow(EditDlg);
	end;

procedure Add1event (item: integer; theEvent: EventRecord; theDialog: DialogPtr);
	var
		x: integer;
		theItem: MenuKeyRec;
		cSize: point;
		s: str255;
	begin

		with tempAllGlobals^ do
			case item of
				OK:
					begin
						GetEB(theDialog, Key, @s, procs);
						theItem.TheChar := s[1];
						GetEB(theDialog, Displayed, @theItem.DisplayWord, procs);
						GetEB(theDialog, ModKeyword, @theItem.ModuleKeyword, procs);
						theItem.KeySecLev := GetEBVal(theDialog, KeySL, procs);
						theItem.KeyFlag := GetCtlVal(theDialog, FlagPU, procs) - 1;
						if theItem.TheChar <> chr(0) then
							if theItem.ModuleKeyword <> '' then
								begin
									AddMNUKItem(theItem);

									x := LAddRow(1, (numItems - 1), ItemList);
									SetPt(cSize, 0, (numItems - 1));
									s := concat(TheMenuHand^^[numItems].TheChar, '/', TheMenuHand^^[numItems].DisplayWord, '/', TheMenuHand^^[numItems].ModuleKeyWord, '/', cstr(TheMenuHand^^[numItems].KeySecLev), ' ');
									LSetCell(@s[1], length(s), cSize, ItemList);
								end;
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
		itemType: integer;
		item: handle;
		box: rect;
	begin
		EditDlg := GetNewDialog(129, nil, pointer(-1));
		dummy := BBSDialog(EditDlg, @Add1event, @close, @clobber, true, tempAllGlobals^.procs);
		QuasiModal(EditDlg, true, tempAllGlobals^.procs);
		GetDItem(EditDlg, DefaultItem, itemType, item, box);
		SetDItem(EditDlg, DefaultItem, itemType, handle(tempAllGlobals^.procs[DefaultUserItemProc]), box);
		ShowWIndow(EditDlg);
	end;

procedure DoDelete1Item (WhichItem: integer);
	begin
		DeleteMNUKItem(WhichItem);
		LDelRow(1, WhichItem - 1, ItemList);
	end;

procedure event (item: integer; theEvent: EventRecord; theDialog: DialogPtr);
	var
		dummy: boolean;
		myPt, thePt: point;
		now: longint;
	begin

		case item of
			EditB:
				begin
					SetPt(myPt, 0, 0);
					if LGetSelect(true, myPt, ItemList) then
						begin
							LastClickItem := myPt.v;
							DoEdit1Item(myPt.v + 1)
						end
					else
						SysBeep(1);
				end;
			AddB:
				begin
					DoAdd1Item(myPt.v + 1)
				end;
			DeleteB:
				begin
					SetPt(myPt, 0, 0);
					if LGetSelect(true, myPt, ItemList) then
						DoDelete1Item(myPt.v + 1)
					else
						SysBeep(1);
				end;
			MenuItemList:
				begin
					thePt := theEvent.where;
					GlobalToLocal(thePt);
					dummy := LClick(thePt, 0, ItemList);
					SetPt(myPt, 0, 0);
					if LGetSelect(true, myPt, ItemList) then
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

procedure updateItemList (theDialog: dialogPtr; itemNo: integer);
	var
		itemType: integer;
		item: handle;
		box: rect;
		myRegion: RgnHandle;
	begin

		GetDItem(theDialog, MenuItemList, itemType, item, box);
		myRegion := NewRgn;
		box.top := box.top - 1;
		box.bottom := box.bottom + 1;
		box.left := box.left - 1;
		RectRgn(myRegion, box);
		LUpdate(myRegion, ItemList);
		DisposeRgn(myRegion);
		FrameRect(box);

	end;

procedure MAIN (AllGlobals: allGlobalsPtr);
	var
		x, y, itemType: integer;
		l1: longint;
		dummy: boolean;
		item: handle;
		box, box2: rect;
		cSize: point;
		s: str255;
	begin
		with AllGlobals^ do
			if CompatRef = CompatReference then
				begin
					case Message of
						XInitialize:
							begin
								tempAllGlobals := allglobals;
								handle(TheMenuHand) := GetResource('MNUK', 0);
								if TheMenuHand = nil then
									begin
										handle(TheMenuHand) := NewHandle(0);
										AddResource(handle(TheMenuHand), 'MNUK', 0, '');
									end;
								NumItems := GetHandleSize(handle(TheMenuHand)) div sizeOf(MenuKeyRec);
								handle(Items) := NewHandle(NumItems * 4);
								MoveHHi(handle(Items));
								if NumItems > 0 then
									for x := 1 to NumItems do
										begin
											handle(Items^^[x]) := NewHandle(SizeOf(acceptRec));
											MoveHHi(handle(handle(Items^^[x])));
											Items^^[x]^^.TheChar := TheMenuHand^^[x].TheChar;
											Items^^[x]^^.DisplayWord := TheMenuHand^^[x].DisplayWord;
											Items^^[x]^^.MakePrompt := TheMenuHand^^[x].ModuleKeyword;
										end;
								QuestionMark := AcceptHand(NewHandle(sizeOf(acceptRec)));
								MoveHHi(handle(QuestionMark));
								QuestionMark^^.TheChar := '?';
								QuestionMark^^.DisplayWord := '?';
								QuestionMark^^.MakePrompt := '?';
							end;
						XPref:
							begin
								if visPref then
									SelectWindow(PrefDlg)
								else
									begin
										visPref := true;
										PrefDlg := GetNewDialog(128, nil, pointer(-1));
										SetWTitle(PrefDlg, Modules^^[ModuleID]^^.name);
										LockModule(procs);
										dummy := BBSDialog(PrefDlg, @event, @close, @clobber, false, procs);
										SetEB(PrefDlg, ANSIName, concat(Modules^^[ModuleID]^^.name, ' ANSI'), procs);
										SetEB(PrefDlg, ASCIIName, concat(Modules^^[ModuleID]^^.name, ' ASCII'), procs);
										GetFNum('Geneva', x);
										SetDlgFont(x, 9, procs);
										LastClick := 0;
										LastClickItem := -1;
										GetDItem(PrefDlg, MenuItemList, itemType, item, box);
										SetDItem(PrefDlg, MenuItemList, itemType, @updateItemList, box);
										box.right := box.right - SBarWidth;
										SetRect(box2, 0, 0, 1, 0);
										SetPt(cSize, 0, 0);
										ItemList := LNew(box, box2, cSize, 0, PrefDlg, false, false, false, true);
										if NumItems > 0 then
											for y := 1 to NumItems do
												begin
													x := LAddRow(1, (y - 1), ItemList);
													SetPt(cSize, 0, (y - 1));
													s := concat(TheMenuHand^^[y].TheChar, '/', TheMenuHand^^[y].DisplayWord, '/', TheMenuHand^^[y].ModuleKeyWord, '/', cstr(TheMenuHand^^[y].KeySecLev), ' ');
													LSetCell(@s[1], length(s), cSize, ItemList);
												end; {for}
										LDoDraw(true, ItemList);
										ShowWindow(PrefDlg);
									end;
							end;
						XUserActive:
							with OnlineUsers^^[ActiveEntry]^^ do
								begin
									case longint(ModulePrivates^^[ModuleID]) of
										0:
											begin
												if theUser.useANSI then
													begin
														if FileExists(concat(Modules^^[ModuleID]^^.name, ' ANSI'), AppVRefNum, filesDir, procs) then
															ListTextFile(concat(Modules^^[ModuleID]^^.name, ' ANSI'), AppVRefNum, filesDir, false, procs)
														else
															ListTextFile(concat(Modules^^[ModuleID]^^.name, ' ASCII'), AppVRefNum, filesDir, false, procs);
													end
												else
													ListTextFile(concat(Modules^^[ModuleID]^^.name, ' ASCII'), AppVRefNum, filesDir, false, procs);
												longint(ModulePrivates^^[ModuleID]) := 1;
											end;
										1:
											begin
												doCR(1, procs);
												ClearPrompt(procs);
												with myprompt do
													begin
														y := 1;
														if NumItems > 0 then
															for x := 1 to NumItems do
																if TheMenuHand^^[x].KeySecLev <= theUser.seclev then
																	if (TheMenuHand^^[x].KeyFlag = 0) or (theUser.flags[TheMenuHand^^[x].KeyFlag]) then
																		begin
																			autoAccepts[y] := Items^^[x];
																			y := y + 1;
																		end;
														autoAccepts[y] := QuestionMark;
														LockAutos := true;
														numAuto := y;
														promptLine := concat('[', ANSIToken, '6', Modules^^[ModuleID]^^.name, ANSIToken, 'P] Command: ');
														promptLength := 1;
														for x := 1 to numAuto do
															allowChars := concat(allowChars, autoAccepts[x]^^.TheChar);
														filterInput := true;
														SetPromptType(AutoAccept, procs);
														capitalize := true;
													end;
												PromptUser(procs);
												longint(ModulePrivates^^[ModuleID]) := 2;
											end;
										2:
											begin
												if myprompt.curPrompt = '' then
													begin
														doCR(1, procs);
														longint(ModulePrivates^^[ModuleID]) := 1;
													end
												else if myprompt.curPrompt = '?' then
													begin
														if theUser.useANSI then
															ListTextFile(concat(Modules^^[ModuleID]^^.name, ' ANSI'), AppVRefNum, filesDir, false, procs)
														else
															ListTextFile(concat(Modules^^[ModuleID]^^.name, ' ASCII'), AppVRefNum, filesDir, false, procs);
														longint(ModulePrivates^^[ModuleID]) := 1;
													end
												else
													begin
														longint(ModulePrivates^^[ModuleID]) := 1;
														pushModule(procs);
														if LinkByKeyword(myprompt.curPrompt, procs) <> noErr then
															begin
																SendANSIString(concat(CR, LF, LF, 'There was an error linking.', CR, LF), true, procs);
																popModule(procs);
															end;
													end;
											end;
										otherwise
									end;
								end;
						XShutDown:
							begin
								for x := 1 to numItems do
									DisposHandle(handle(items^^[x]));
								ReleaseResource(handle(TheMenuHand));
								DisposHandle(handle(items));
								disposHandle(handle(QuestionMark));
							end;
					end;
				end;

	end;
end.