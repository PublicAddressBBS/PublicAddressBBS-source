unit PAPageSysop;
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

type
	ChatPrefsHand = ^ChatPrefsPtr;
	ChatPrefsPtr = ^ChatPrefsRec;
	ChatPrefsRec = record
			ResNum: integer;
			NumTimes: integer;
			UseBeep: boolean;
		end;

var
	visPref: boolean;
	PrefDlg: dialogPtr;
	NumItems: integer;
	myList: ListHandle;
	tempAllGlobals: PDHostPtr;

procedure clobber (theDialog: DialogPtr);
	var
		ThePrefs: ChatPrefsHand;
		TheRes: handle;
		theID, dataLen: integer;
		TheType: ResType;
		s: str255;
		myPt: point;
	begin

		handle(ThePrefs) := GetResource('snd*', 0);
		ThePrefs^^.NumTimes := GetEBVal(theDialog, 3, tempAllGlobals^.procs);
		if ThePrefs^^.NumTimes < 1 then
			ThePrefs^^.NumTimes := 1
		else if ThePrefs^^.NumTimes > 99 then
			ThePrefs^^.NumTimes := 99;
		SetPt(myPt, 0, 0);
		if LGetSelect(true, myPt, myList) then
			begin
				dataLen := 256;
				LGetCell(@s[1], dataLen, myPt, myList);
				s[0] := chr(dataLen);
				ThePrefs^^.UseBeep := s = 'Simple Beep';
				TheRes := GetNamedResource('snd ', s);
				GetResInfo(TheRes, theId, theType, s);
				ThePrefs^^.ResNum := theID;
			end;
		ChangedResource(handle(ThePrefs));
		WriteResource(handle(ThePrefs));
		visPref := false;
		UnlockModule(tempAllGlobals^.procs);
		LDispose(myList);
		disposeDialog(theDialog);

	end;

procedure close (theDialog: DialogPtr);
	begin

		BBSRmveDlog(theDialog, tempAllGlobals^.procs);

	end;

procedure event (item: integer; theEvent: EventRecord; theDialog: DialogPtr);
	var
		dummy: boolean;
		myPt, thePt: point;
		dataLen: integer;
		s: str255;
		h: Handle;
	begin

		case item of
			1: 	{Chat sound list.}
				begin
					thePt := theEvent.where;
					GlobalToLocal(thePt);
					dummy := LClick(thePt, 0, myList);
				end;
			4: 	{Test play}
				begin
					SetPt(myPt, 0, 0);
					if LGetSelect(true, myPt, myList) then
						begin
							dataLen := 256;
							LGetCell(@s[1], dataLen, myPt, myList);
							s[0] := chr(dataLen);
							if s = 'Simple Beep' then
								SysBeep(1)
							else
								begin
									h := GetNamedResource('snd ', s);
									if h <> nil then
										begin
											DetachResource(h);
											dummy := PlayAsyncSound(h, 1, tempAllGlobals^.procs);
										end;
								end;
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

		GetDItem(theDialog, 1, itemType, item, box);
		myRegion := NewRgn;
		box.top := box.top - 1;
		box.bottom := box.bottom + 1;
		box.left := box.left - 1;
		RectRgn(myRegion, box);
		LUpdate(myRegion, myList);
		DisposeRgn(myRegion);
		FrameRect(box);

	end;

procedure MAIN (AllGlobals: PDHostPtr);
	var
		s: str255;
		err: OSErr;
		l, l1: longint;
		theID, x, y, z: integer;
		dummy: boolean;
		theType: ResType;
		soundHandle: handle;
		itemType: integer;
		box, box2: rect;
		item: handle;
		cSize: point;
	begin
		with AllGlobals^ do
			if CompatRef = $0100B002 then
				case Message of
					XInitialize:
						tempallGlobals := allglobals;
					XPref:
						begin
							if visPref then
								SelectWindow(PrefDlg)
							else
								begin
									LockModule(procs);
									visPref := true;
									PrefDlg := GetNewDialog(128, nil, pointer(-1));
									dummy := BBSDialog(PrefDlg, @event, @close, @clobber, false, procs);
									SetPort(PrefDlg);
									GetFNum('Geneva', x);
									SetDlgFont(x, 9, procs);
									SetEBVal(PrefDlg, 3, ChatPrefsHand(GetResource('snd*', 0))^^.NumTimes, procs);
									GetDItem(PrefDlg, 1, itemType, item, box);
									SetDItem(PrefDlg, 1, itemType, @updateItemList, box);
									box.right := box.right - SBarWidth;
									SetRect(box2, 0, 0, 1, 0);
									SetPt(cSize, 0, 0);
									MyList := LNew(box, box2, cSize, 0, PrefDlg, false, false, false, true);
									NumItems := CountResources('snd ');
									x := 0;
									if NumItems > 0 then
										for y := 1 to NumItems do
											begin
												soundHandle := GetIndResource('snd ', y);
												if soundHandle <> nil then
													begin
														GetResInfo(soundHandle, theId, theType, s);
														if s <> '' then
															begin
																x := x + 1;
																z := LAddRow(1, (x - 1), MyList);
																SetPt(cSize, 0, (x - 1));
																LAddToCell(@s[1], length(s), cSize, myList);
															end;
													end;
											end; {for}
									soundHandle := GetResource('snd ', ChatPrefsHand(GetResource('snd*', 0))^^.ResNum);
									GetResInfo(soundHandle, theId, theType, s);
									SetPt(cSize, 0, 0);
									if LSearch(@s[1], length(s), nil, cSize, myList) then
										LSetSelect(true, cSize, myList);
									LDoDraw(true, myList);
									ShowWindow(PrefDlg);
								end;
						end;
					XUserActive:
						with OnlineUsers^^[ActiveEntry]^^ do
							begin
								case longint(ModulePrivates^^[ModuleID]) of
									0:
										begin
											if chatCallOn then
												begin
													SendANSIString(concat(CR, LF, LF, 'Chat call turned off.', CR, LF), true, procs);
													ChatCallOn := false;
													longint(ModulePrivates^^[ModuleID]) := 0;
													popModule(procs);
												end
											else
												begin
													if SystemPrefs^^.SysOpavailable then
														longint(ModulePrivates^^[ModuleID]) := 1
													else
														begin
															SendANSIString(concat(CR, LF, LF, 'Sysop not available...', CR, LF), true, procs);
															longint(ModulePrivates^^[ModuleID]) := 0;
															popModule(procs);
														end;
												end;
										end;
									1:
										begin
											doCR(1, procs);
											InputString('Reason: ', '', 40, dontwrap, false, false, false, false, true, chr(0), procs);
											longint(ModulePrivates^^[ModuleID]) := 2;
										end;
									2:
										begin
											if PDInput(AllGlobals)^ <> '' then
												begin
													SendANSIString(concat(CR, LF, LF, 'Paging...', CR, LF), true, procs);
													chatCallOn := true;
													if ChatPrefsHand(GetResource('snd*', 0))^^.UseBeep then
														for x := 1 to ChatPrefsHand(GetResource('snd*', 0))^^.NumTimes do
															SysBeep(1)
													else
														begin
															soundHandle := GetResource('snd ', ChatPrefsHand(GetResource('snd*', 0))^^.ResNum);
															if soundHandle <> nil then
																begin
																	DetachResource(soundHandle);
																	if Ord(PlayAsyncSound(SoundHandle, ChatPrefsHand(GetResource('snd*', 0))^^.NumTimes, procs)) <> 1 then
																		for x := 1 to ChatPrefsHand(GetResource('snd*', 0))^^.NumTimes do
																			SysBeep(1);
																end
															else
																for x := 1 to ChatPrefsHand(GetResource('snd*', 0))^^.NumTimes do
																	SysBeep(1);
														end;
													LogText(concat('  Paged: ', PDInput(AllGlobals)^), false, procs);
												end
											else
												doCR(1, procs);
											longint(ModulePrivates^^[ModuleID]) := 0;
											popModule(procs);
										end;
									otherwise
								end;
							end;
				end;

	end;
end.