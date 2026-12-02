unit PAShowFile;
{PA filename: ShowText}

{Copyright ©1992-1994, Colen Garoutte-Carson}
{All Rights Reserved.}

{This source code may be modified and distributed freely, but only for use with}
{Public Address BBS Software}

interface
uses
	ClassicSDK, BBSHeaders;

var
	visDlg: boolean;
	prefsDialog: dialogPtr;
	tempAllGlobals: allGlobalsPtr;

procedure MAIN (AllGlobals: allGlobalsPtr);

implementation

function getStr (theID: integer): str255;
	var
		aHand: handle;
		value: str255;
		size, count: longint;
	begin
		value := '';
		aHand := GetResource('STR ', theID);
		if aHand <> nil then
			begin
				size := GetHandleSize(aHand);
				if size > 0 then
					begin
						count := ord(StringHandle(aHand)^^[0]) + 1;
						if count <= size then
							BlockMove(aHand^, @value, count);
					end;
			end;
		getStr := value;
	end;

procedure setStr (theID: integer; theString: string);
	var
		aHand: handle;
		count: longint;
	begin
		count := length(theString) + 1;
		aHand := GetResource('STR ', theID);
		if aHand = nil then
			begin
				aHand := NewHandle(count);
				if aHand = nil then exit(setStr);
				AddResource(aHand, 'STR ', theID, '');
				if ResError <> noErr then
					begin
						DisposeHandle(aHand);
						exit(setStr);
					end;
			end
		else
			begin
				SetHandleSize(aHand, count);
				if MemError <> noErr then exit(setStr);
			end;
		{A STR resource holds only the length byte and the actual text.}
		BlockMove(@theString, aHand^, count);
		changedResource(aHand);
		writeResource(aHand);
		releaseResource(aHand);
	end;

procedure clobber (theDialog: DialogPtr);
	begin

		if theDialog = prefsDialog then
			begin
				visDlg := false;
				UnlockModule(tempAllGlobals^.procs);
			end;
		disposeDialog(theDialog);

	end;

procedure close (theDialog: DialogPtr);
	var
		s: str255;
	begin

		GetEB(prefsDialog, 3, @s, tempAllGlobals^.procs);
		setStr(0, s);
		GetEB(prefsDialog, 4, @s, tempAllGlobals^.procs);
		setStr(1, s);
		BBSRmveDlog(theDialog, tempAllGlobals^.procs);

	end;

procedure MAIN (AllGlobals: allGlobalsPtr);
	var
		x: integer;
		dummy: boolean;
	begin
		with AllGlobals^ do
			if CompatRef = CompatReference then
				begin
					case Message of
						XInitialize:
							tempAllGlobals := allglobals;
						XPref:
							begin
								if visDlg then
									SelectWindow(prefsDialog)
								else
									begin
										visDlg := true;
										prefsDialog := GetNewDialog(128, nil, pointer(-1));
										SetWTitle(prefsDialog, Modules^^[ModuleID]^^.name);
										LockModule(procs);
										dummy := BBSDialog(prefsDialog, nil, @close, @clobber, false, procs);
										GetFNum('Geneva', x);
										SetDlgFont(x, 9, procs);
										SetEB(prefsDialog, 3, GetStr(0), procs);
										SetEB(prefsDialog, 4, GetStr(1), procs);
										ShowWindow(prefsDialog);
									end;
							end;
						XUserActive:
							with OnlineUsers^^[ActiveEntry]^^ do
								case longint(ModulePrivates^^[ModuleID]) of
									0:
										begin
											doCR(1, procs);
											if theUser.useANSI then
												begin
													if getStr(1) <> '' then
														ListTextFile(getStr(1), AppVRefNum, filesDir, false, procs)
													else
														ListTextFile(getStr(0), AppVRefNum, filesDir, false, procs);
												end
											else
												ListTextFile(getStr(0), AppVRefNum, filesDir, false, procs);
											longint(ModulePrivates^^[ModuleID]) := 1;
										end;
									1:
										begin
											longint(ModulePrivates^^[ModuleID]) := 0;
											popModule(procs);
										end;
									otherwise
								end;
					end;
				end;

	end;
end.
