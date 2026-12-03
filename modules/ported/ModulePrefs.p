unit PAModulePrefs;
{PA host: v1.0b4d6}
{PA filename:  Module Prefs}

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

const
	ModulePU = 2;
	Keyword = 4;
	MType = 6;
	SL = 8;
	Flag = 9;
	ModuleMenu = 10020;

var
	visDlg: boolean;
	prefsDialog: dialogPtr;
	curMod: integer;
	tempAllGlobals: PNGlobalsPtr;

procedure SaveStuff;
	var
		s: str255;
	begin
		with tempAllGlobals^ do
			begin
				GetEB(prefsDialog, Keyword, @s, procs);
				{The original bounded copy writes only the logical length, preserving tail bytes.}
if Length(s)>10 then s[0]:=chr(10);
BlockMove(@s,@Modules^^[curMod]^^.ModuleSpecs^^.keyword,Length(s)+1);
				GetEB(prefsDialog, MType, @s, procs);
				{Both archived binaries copy four raw character bytes, even when the
 type edit is shorter. Do not silently add the later source's padding fix.}
				BlockMove(@s[1], @Modules^^[curMod]^^.ModuleSpecs^^.ModuleType, 4);
				Modules^^[curMod]^^.ModuleSpecs^^.SecLevel := GetEBVal(prefsDialog, SL, procs);
				Modules^^[curMod]^^.ModuleSpecs^^.Flag := GetCtlVal(prefsDialog, Flag, procs) - 1;
				ChangedResource(handle(Modules^^[curMod]^^.ModuleSpecs));
				WriteResource(handle(Modules^^[curMod]^^.ModuleSpecs));
			end;
	end;

procedure synchStuff;
	var s: Str255;
	begin
		with tempAllGlobals^ do
			begin
				SetEB(prefsDialog, Keyword, Modules^^[curMod]^^.ModuleSpecs^^.keyword, procs);
				s := '    ';
				BlockMove(@Modules^^[curMod]^^.ModuleSpecs^^.ModuleType, @s[1], 4);
				SetEB(prefsDialog, MType, s, procs);
				SetEBVal(prefsDialog, SL, Modules^^[curMod]^^.ModuleSpecs^^.SecLevel, procs);
				SetCtlVal(prefsDialog, Flag, Modules^^[curMod]^^.ModuleSpecs^^.Flag + 1, procs);
			end;
	end;

procedure clobber (theDialog: DialogPtr);
	begin

		if theDialog = PrefsDialog then
			begin
				visDlg := false;
				UnlockModule(tempAllGlobals^.procs);
			end;
		disposeDialog(theDialog);

	end;

procedure close (theDialog: DialogPtr);
	begin

		SaveStuff;
		BBSRmveDlog(theDialog, tempAllGlobals^.procs);

	end;

procedure event (item: integer; theEvent: EventRecord; theDialog: DialogPtr);
	begin

		if item = ModulePU then
			begin
				SaveStuff;
				curMod := GetCtlVal(prefsDialog, ModulePU, tempAllGlobals^.procs);
				SynchStuff;
			end;

	end;

procedure MAIN (AllGlobals: PNGlobalsPtr);
	var
		dummy: boolean;
		TheMenu: MenuHandle;
		x, count: integer;
		s: str255;
	begin
		with AllGlobals^ do
			if CompatRef = $0100B002 then
				begin
					case Message of
						XInitialize:
							begin
								tempAllGlobals := AllGlobals;
{Build module menu}
								handle(TheMenu) := GetResource('MENU', ModuleMenu);
								count := CountMItems(TheMenu);
								if count > 0 then
									for x := count downto 1 do
										DelMenuItem(TheMenu, x);
								for x := 1 to numModules do
									begin
										s := Modules^^[x]^^.name;
										{Append a placeholder so punctuation in the name stays literal.}
AppendMenu(TheMenu, ' ');
SetItem(TheMenu,x,s);
									end;
								ChangedResource(handle(TheMenu));
								WriteResource(handle(TheMenu));
								ReleaseResource(handle(TheMenu));
							end;
						XPref:
							begin
								if visDlg then
									SelectWindow(prefsDialog)
								else
									begin
										visDlg := true;
										prefsDialog := GetNewDialog(128, nil, pointer(-1));
										s := Modules^^[ModuleID]^^.name;
SetWTitle(prefsDialog,s);
										LockModule(procs);
										dummy := BBSDialog(prefsDialog, @event, @close, @clobber, false, procs);
										curMod := 1;
										SetCtlVal(prefsDialog, ModulePU, 1, procs);
										SynchStuff;
										ShowWindow(prefsDialog);
									end;
							end;
					end;
				end;

	end;
end.
