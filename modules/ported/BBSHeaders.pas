unit BBSHeaders;
{Historical v0.9b9 REV A declarations: compatibility foundation, not a complete
 v1.0b4d6 SDK. Existing restored modules retain individually verified types and
 callback signatures from this unit, plus their explicit current ABI includes.
 Do not use its AllGlobals/UserInfo/Terminal records as current host layouts.
 New modules use CurrentHost.inc for the supported minimal v1.0b4d6 host view.
 Preserve these declarations unless every affected consumer has been validated.}

{Copyright ©1992-1994, Colen Garoutte-Carson}
{All Rights Reserved.}

{This document is for use with Public Address BBS Software only}

{the size of every structure in bytes has been included for easy conversion to other languages...}
{Conversion to other languages should be very straight-forward except for one thing:}
{strings of an even size take up the string length worth of bytes plus two more.  One more the length}
{byte and another for padding to make it even length.  Thus a string[10] would take up 12 bytes}

interface
uses ClassicSDK;

const

	CompatReference = 12;
	ANSIToken = chr($1A);

{General X-Messages}
	XInitialize = 1;
	XShutdown = 2;
	XIdle = 3;
	XMaint = 4;
	XPref = 5;
{User X-Messages}
	XUserActive = 6;
	XUserIdle = 7;
	XConnect = 8;
	XLogon = 9;
	XDisconnect = 10;
	XExitSysOpChat = 11;
{Module communication X-Messages}
	XReceive = 12;
{Network X-Messages}
	XNetIdle = 13;
{Terminal X-Messages}
	XTermIdle = 14;
	XTermEnd = 15;
{Port X-Messages}
	XPortIdle = 16;

{resource types}
	PortPrefsType = 'PPRF';
	SystemPrefsType = 'SPRF';
	WindowPrefsType = 'LOCS';
	CodeType = 'XTRN';
	InfoType = 'XINF';
	ProtoInfoResType = 'TINF';
	Proto1InfoResType = 'Pcan';
	ProtoResType = 'TRAN';
{file Types}
	Creator = 'FELX';
	ModType = 'MODU';
	LOGType = 'LOGS';
	TempLogType = 'TEMP';
	FolderInfoFileType = 'FLDs';
	ProtoFileType = 'TRNS';
	DriverFileType = 'MODM';

{file names with types}
	MsgData = '•MsgData'; 				{Contains HeadBlkRec info... consecutively}
	MsgDataType = 'MDAT';
	MsgText = '•MsgText'; 				{Message file}
	MsgTextType = 'MTXT';
	MsgQScans = '•MsgQScans'; 			{User QScan pointers for this message base}
	MsgQScansType = 'QSCN';
	ThreadInfo = '•Thread info';			 {consecutive ThreadInfo records}
	ThreadInfoType = 'THRD';
	ThreadQScans = '•ThreadQScans ID '; {User QScan pointers by thread ID.  ThreadID is appended to filename}
	ThreadQScansType = 'THQS';

	MailTextType = 'MAIL';				{If in EMail dir, then this instead of 'MTXT'}

	DescFile = '•File Descriptions';
	DescFileType = 'DESC';

	PAUsers = 'PA Users';
	BBSResources = 'BBS Resources';
	PAPrefs = 'PA Prefs';
	FolderInfo = 'Folder Info';
	UserNotices = 'User Notices';
	DataType = 'DATA';

{other}
	XOnChar = chr($11); 		{The proper XOn/XOff characters}
	XOffChar = chr($13);
	SOH = $1;
	STX = $2;
	EOT = $4;
	ACK = $6;
	BS = $08;					{Back space}
	BELL = $07;					{Bell (Control-G)}
	TAB = $09;					{Tab code}
	HOME = $0C;				{Clear-Screen code}
	LF = chr($0A);			{Linefeed}
	CR = chr($0D);			{Cariage return}
	NAK = $15;
	CAN = $18;
	ESC = $1B;			{Escape code}
	SPACE = $20;
	DEL = $7F;					{Delete}
	TSYNCH = $AE;

	SBarWidth = 16;

type
	PtrToLong = ^longint;
	PtrToInt = ^integer;
	PtrToBoolean = ^Boolean;

	ANSIChar = packed record
			padding1: boolean;
			padding2: boolean;
			padding3: boolean;
			padding4: boolean;
			inverse: boolean;				{Inverse; 1 = Text is inversed; 0 = Text is normal}
			blinking: boolean;				{Blinking; 1 = Text is blinking; 0 = Text is normal}
			bold: boolean;						{Bold; 1 = Text is bold; 0 = Text is normal}
			underlined: boolean;			{underlined;1 = Text is underlined; 0 = Text is normal}
			hilited: boolean;					{Hilited; 1 = Text is hilited; 0 = Text is normal}
			invalidFlag: boolean;			{Changed to make ANSI comparisons false}
			foreFlag1: boolean;				{3 bits - 8 foreground colors}
			foreFlag2: boolean;
			foreFlag3: boolean;
			backFlag1: boolean;				{3 bits - 8 background colors}
			backFlag2: boolean;
			backFlag3: boolean;
		end;

	SysAddressPtr = ^SysAddress;
	SysAddress = record
			Zone: integer;
			SubZone: integer;
			Address: integer;	{Unique address ID number for the host... There shall be no duplicates in the same Zone & SubZone}
		end;	{6 bytes}

	SysAddressWDistPtr = ^SysAddressWDist;
	SysAddressWDist = record		{Coerce records back and forth for easy SysAddress asignment}
			Zone: integer;
			SubZone: integer;
			Address: integer;	{Unique address ID number for the host... There shall be no duplicates in the same Zone & SubZone}
			distance: integer;
		end;	{8 bytes}

	SysAddListHand = ^SysAddListPtr;		{Dynamically allocated list of addresses for each node}
	SysAddListPtr = ^SysAddList;
	SysAddList = array[1..99999] of SysAddressWDist;

	BestPartII = record
			TheDist: integer;
			TheLink: integer;
		end;	{4 bytes}

	BestAddressIndexHand = ^BestAddressIndexPtr;
	BestAddressIndexPtr = ^BestAddressIndex;
	BestAddressIndex = record
			NumAdds: longint;
			TheStuff: array[1..999] of BestPartII;
		end;	{4 bytes without TheStuff  ... TheStuff should be allocated dynamically}

	PANPPtr = ^PANPRec;
	PANPRec = record
			SourceAddress: SysAddress;
			GUISourcePos: integer;
{Position within NetLinks array on the SourceAddress System}
{from which this PANP Header originated}
{if GUISourcePos = 0 then this header did not originate from a GUI}
{if GUISourcePos < 0 then negated GUISource pos is user position on a host of originating text/ansi user}
			DestAddress: SysAddress;
			GUIDestPos: integer;
{Position within NetLinks array on the DestAddress System}
{to which this PANP Header is being sent}
{if GUIDestPos = 0 then this header is not address to a GUI}
{if GUIDestPos < 0 then negated GUIDestPos pos is user position on a host of destination text/ansi user}
{GUI uses this field to store it's GUIPos to later send in GUISourcePos}
			HeaderType: OSType;
			DataLength: longint;		{Length of data which follows}
			DataCRC: longint;
			{32-bit CRC of data in following block.  zero, if none}
			PANPCRC: longint;
			{32-bit CRC of PANPRec}
		end;	{32 bytes}

	hPANPPtr = ^hPANPRec;
	hPANPRec = record
			Header: longint;	{Must be $7777}
			SourceAddress: SysAddress;
			GUISourcePos: integer;
{Position within NetLinks array on the SourceAddress System}
{from which this PANP Header originated}
{if GUISourcePos = 0 then this header did not originate from a GUI}
{if GUISourcePos < 0 then negated GUISource pos is user position on a host of originating text/ansi user}
			DestAddress: SysAddress;
			GUIDestPos: integer;
{Position within NetLinks array on the DestAddress System}
{to which this PANP Header is being sent}
{if GUIDestPos = 0 then this header is not address to a GUI}
{if GUIDestPos < 0 then negated GUIDestPos pos is user position on a host of destination text/ansi user}
{GUI uses this field to get it's GUIPos to later send in GUISourcePos}
			PANPType: OSType;
			DataLength: longint;		{Length of data which follows}
			DataCRC: longint;
			{32-bit CRC of data in following block.  zero, if none}
			PANPCRC: longint;
			{32-bit CRC of PANPRec}
		end;	{36 bytes}

	dPANPPtr = ^dPANPRec;
	dPANPRec = record
			Header: longint;	{Must be $7777}
			GUIHead: PANPRec;
		end;	{36 bytes}

	DirLocInfoHand = ^DirLocInfoPtr;
	DirLocInfoPtr = ^DirLocInfoRec;
	DirLocInfoRec = record
			DirID: longint;
			vRefNum: integer;
			VolumeName: str31;
		end; {38 bytes}

	LockType = (NotLocked, ResLocked, SmartLocked);

{MacBinary stuff}

const
	MBZero1 = 0;
	MBFileNameLength = 1;
	MBFileName = 2; {2 to 64}
	MBFileType = 65; {65 to 68 (OSType)}
	MBCreator = 69;  {69 to 72 (OSType)}
	MBFinderFlags = 73;
			{bit 7 = Locked}
			{bit 6 = Invisible}
			{bit 5 = Bundle}
			{bit 4 = System}
			{bit 3 = Bozo}
			{bit 2 = Busy}
			{bit 1 = Changed}
			{bit 0 = Inited}
	MBZero2 = 74;
	MBVerticalPosInWindow = 75; {75-76 (word)}
	MBHorizontalPosInWindow = 77; {77-78 (word)}
	MBFolderID = 79;	{79-80 (word)}
	MBFileProtected = 81; {in low order bit}
	MBZero3 = 82;
	MBDataLength = 83; {83-86 (longint)}
	MBReslength = 87; {87-90 (longint)}
	MBFileCreated = 91; {91-94 (longint date)}
	MBlastModified = 95; {95-98 (longint date)}
type

{Unfortunatly, we can't make a record to represent the MacBinaryHeader because the LAME-O'S who created it put almost}
{EVERYTHING of importance on odd byte boundries!}
{And the compiler can't get at short or long values starting on odd addresses}
	MacBinaryHeaderPtr = ^MacBinaryHeader;
	MacBinaryHeader = record
			stuff: packed array[0..119] of byte;	{actual info}
			secondHeaderLength: integer;
			Versions: packed array[1..2] of byte;
			CRC: integer;	{16-bit CRC... Do any Mac Com programs support a 32-bit CRC here?}
			padding: integer;
		end; {128 bytes}

const
{Message constants}
	ProtoInitialize = 1;
	ProtoShutdown = 2;
	ProtoSending = 3;
	ProtoReceive = 4;
	ProtoPrefs = 5;

{TransType constants}
	canSingleUpload = 1;
	canSingleDownload = 2;
	canBatchUpload = 3;
	canBatchDownload = 4;
	NotAvailableToUsers = 5;	{This should be true for transfer Protocols not available to online users... i.e. a GUI only}
									{Protocol, or a FidoNet Mailer module Protocol, etc, etc}
	SupportsUploadResume = 6;		{This is important to the WriteToTFile procedure}

type
	ProcArray = array[0..999] of ProcPtr;

{The ProtoCan is a Pcan resource ID equal to the 'STR ' ID of the sub-protocol}
	ProtoCanHand = ^ProtoCanPtr;
	ProtoCanPtr = ^ProtoCan;
	ProtoCan = packed array[1..16] of boolean; {2 bytes}

	SubProtoRec = record
			SubProtoName: Str255;
			SubProtoCan: ProtoCan;
		end; {258 bytes}

{The PrefsBools is an TINF resource ID 0... The array positions are the Message constants}
	ProtoSpecsHand = ^ProtoSpecsPtr;
	ProtoSpecsPtr = ^ProtoSpecsRec;
	ProtoSpecsRec = record
			reserved1: boolean;
			numSubProtos: integer;			{This should be AT LEAST 1}
			reserved2: boolean;
			reserved3: integer;
			reserved4: boolean;
			PrefsBools: packed array[1..16] of boolean;
		end; {12 bytes}

	ProcHand = ^ProcPtr;

	ProtoPrefsHand = ^ProtoPrefsPtr;
	ProtoPrefsPtr = ^ProtoPrefsRec;
	ProtoPrefsRec = record
			ProtoSpecs: ProtoSpecsHand;
			ProtocolName: str31;
			fileRef: integer;
			CallingProto: boolean;
			privates: handle;					{If used, should be allocated on 'Initialize' and deallocated on 'Shutdown'}
			jump: procHand;
			LockStatus: LockType;
			SubProtoInfo: array[1..99] of SubProtoRec; {Variable lengthed array.  Limit specified by numSubProtos}
		end; {50 without SubProtoInfo... SubProtoInfo is allocated dynamically}

	ProtoPrefArrHand = ^ProtoPrefArrPtr;
	ProtoPrefArrPtr = ^ProtoPrefArr;
	ProtoPrefArr = array[1..99999] of ProtoPrefsHand;

	ProtoInterfaceHand = ^ProtoInterfacePtr;
	ProtoInterfacePtr = ^ProtoInterfaceRec;
	ProtoInterfaceRec = record
			NumProtoFiles: integer;
			Protos: ProtoPrefArrHand;
			MyProtoPos: integer;
			SubProtoID: integer;
							{Because some protocols modules can actually be more than one protocol}
							{For example, XModem can be plain XModem to recieve, yet XModem/CheckSum,}
							{XModem/CRC and XModem 1K to send...  ProtoID should be equivent to the 'STR ' resource ID}
							{And the 'Pcan' resources}
			Message: integer;		{Message to the protocol specifing what action to do...  refer to message constants}
			DataBuffer: charsPtr;	{Data recieved from the user}
			DataSize: integer;		{Total size of the data recieved from the user}
									{In the event that you neglect to purge the data for quite some time, this number}
									{will not exceed 32768 bytes (which is a LOT) and will rely on flow control to make sure}
									{the modem doesn't overflow}
			curDataPos: integer;	{Current starting position within DataBuffer to start from... Use and alter}
									{this yourself... It will be zero upon entry, but when control is returned to the}
									{BBS, it will use this number to purge out the part of the DataBuffer you have finished with}
									{curDataPos must NEVER exceed DataSize}
			MaxTicksInProto: ^integer;
			TransProcs: ProcArray;  {Transfer protocol procedures}
		end; {Dynamic, 28 bytes with a single ProcPtr}

{NOTE: The ProtoInfHand will be NIL on 'Initialize', 'Shutdown' and 'Prefs' messages}

{You don't need to mess with the FilesRecs much except to correct the fileName because of MacBinary...}
	FilesRec = record
			fileName: str31;
			TheDir: DirLocInfoRec;
			DataRefNum: integer;		{Purely for a protocol's usage... If the files is opened, store the data fork RefNum here}
			ResRefNum: integer;		{Purely for a protocol's usage... If the files is opened, store the Res fork RefNum here}
			FileSize: longint;				{When setting up a download batch, store the file size here so you can calculate how long}
											{The transfer will take...  Later on... Or when you list the files...}
			UseMacBinary: boolean;	{Receiving: If true, use MacBinary if file turns out to be a MacBinary file}
											{Sending: If true, send MacBinary, if false, send as text}
											{When sending, it should be the BBS's responcibility to turn this to false if the file}
											{should be TEXT, GIFf, or any other creator type specified in the transfer prefs}
			UseMacBinaryName: boolean;	{Receiving: If MacBinary, do we use the name from the MacBinary Header?}
											{Sending: UNUSED}
			fileRefCon: longint;			{refcon... Used by the transfer module to keep track of this file's directory (TransHand)}
			fileGood: boolean;
		end; {86 bytes}

	ProtoInfHand = ^ProtoInfPtr;
	ProtoInfPtr = ^ProtoInfRec;
	ProtoInfRec = record
			TerminalReceiveFolder: DirLocInfoRec;	{Terminal download dir... Defaults to the set receive folder}
			UseFileBufferSize: longint;		{Number of bytes of a file to load in at a time (if supported)}
											{Must be a multiple of 1024!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!!}
											{Via the transfer prefs, SysOp can set file buffers... That means, the amount of a}
											{file to load into memory at a time (to avoid file IO)...  This is the size the SysOp wants}
			userPrivates: handle;		{Protocol private variables...}
											{This privates handle is user specific... it can be allocated when the transfer begins and}
											{deallocated when the transfer finished or fails...}
			ErrReason: string[79];	{Reason for error, reported in the transfer progress box}
			hasErr: boolean;				{If true, protocol has had an error and BBS should report it}
											{Set TransFailed to true if the error was fatal}
			NumErrs: integer;			{Number of errors so far}
			bytesDone: longint;			{bytes already transfered...}
			TotalBytes: longint;		{Total bytes to be transfered this file... If zero, then the BBS does not use it}
											{This should be zero if the protocol does not know the total (i.e. Non-MacBinary receive)}
			AllBytes: longint;			{This should be the total of all bytes actually transfered by the protocol... This is for}
											{Use K ratio compensation...  This should NOT be a combined total of all batch files sent}
											{Note: add to this only after successful transfer so that K in unsuccessful transfers}
											{are not included}
			StartTime: longint;			{Starting time of most recent file... Used to calculate CPS}
			UsingNewName: boolean;	{(Set by protocol).. If true, the file has been renamed according to the MacBinary header}
			StopTrans: boolean;		{If true, SysOp or Terminal user aborted transfer... Protocol needs to abort}
			TransFailed: boolean;		{If true, the protocol has aborted, BBS needs to take over}
			hasHeader: boolean;		{If true, the file's MacBinary header has been put into the following variable}
			MyHeader: MacBinaryHeader;	{MacBinary header of this file, if any... Use this to set the Header aside for future}
											{reference... (i.e. to set file types when done)  Be SURE to set hasHeader to false between}
											{batched files}
			curFile: integer;				{Current file within Files array... When curFile=0 or curFile>NumFiles, then the transfer}
											{is complete... And successful... If aborted is true, the transfer is assumed to have failed}
			NumFiles: integer;			{Total number of files to transfer... Defines limit of Files array}
			NumGoodFiles: integer;	{This should be incremented for every successfully sent file... This is for user}
											{credit/compensation}
			TerminalMode: boolean;	{If this is true, the protocol will have to "AddFileToQue" all by itself, for every file}
											{being received, as it gets received.  This is here so the terminal mode can receive}
											{an unspecified number of files.  These files should be placed in the}
											{TerminalReceiveFolder}
			DataOpened: boolean;		{Whether or not the Data fork of current file has been opened... Used internally}
			ResOpened: boolean;		{Whether or not the Resource fork of current file has been opened... Used internally}
			DataForkSize: longint;		{Size of currently opened Data fork}
			ResForkSize: longint;		{Size of currently opened Resource fork}
			DataForkProgress: longint;	{Amount of Data fork completed}
			ResForkProgress: longint;	{Amount of Resource fork completed}
			LoadBuffer: charsHandle;	{Reading and writing buffer...  sized to UseFileBufferSize}
			LoadBufferProgress: longint;	{Current position within the buffer to read from or write to}
			LoadBufferSize: longint;			{Amount of data currently stored in LoadBuffer}
			Files: array[1..1] of FilesRec;{Actually a variable length array}
		end; {316 without Files, Files allocated dynamically}

	ModuleSpecsHand = ^ModuleSpecsPtr;
	ModuleSpecsPtr = ^ModuleSpecsRec;
	ModuleSpecsRec = record
			ModuleType: OSType;
			Flag: integer;
			SecLevel: integer;
			reserved1: boolean;
			reserved2: integer;
			reserved3: boolean;
			reserved4: integer;
			reserved5: boolean;
			XMask: packed array[1..32] of boolean;
			hasIcon: boolean;
			Keyword: string[10];
		end;	{36 bytes}

	ModuleHand = ^ModulePtr;
	ModulePtr = ^ModuleRec;
	ModuleRec = record
			ModuleSpecs: ModuleSpecsHand;		{XINF}
			name: str31;
			ModuleRes: integer;
			CallingModule: boolean;
			privates: handle;
			jump: procHand;
			LockStatus: LockType;
		end;	{50 bytes}

	ModuleArrHand = ^ModuleArrPtr;
	ModuleArrPtr = ^ModuleArr;
	ModuleArr = array[1..99999] of ModuleHand;		{Dynamic depending on number of modules there are}

	PortIconHandle = ^PortIconPtr;
	PortIconPtr = ^PortIconRecord;
	PortIconRecord = record
			oldIcon: array[0..31] of LONGINT;		{ 'ICN#' data & mask	}
			oldMask: array[0..31] of LONGINT;
		end;	{256 bytes}

	MyTimeRec = packed record
			hour: byte;			{0 to 23}
			minute: byte;	{0 to 59}
		end;	{2 bytes}

	ThePortTypes = (NoPort, Serial, ADSP, TCP);

	PortPrefsHand = ^PortPrefsPtr;
	PortPrefsPtr = ^PortPrefsRec;
	PortPrefsRec = record
			portName: str255;										{i.e. Modem Port, Printer Port, definable ADSP listener name}
			PortType: ThePortTypes;		{Add more as they are invented}
			portOpen, portClose: MyTimeRec;
			padding1: integer;
			padding2: integer;
			case ThePortTypes of
				Serial: (
						PortIcon: PortIconRecord;							{Icon for this port}
{Serial port info}
						inDriverName, outDriverName: str255;		{i.e. '.AIn', '.AOut', '.BIn', '.BOut'}
						carrierDetect: (CTS, SCCGPi, DCDDriver);	{Ignor if does not apply}
						minBaudIndex, maxbaudIndex: integer;		{For position on popup menu}
						HardwareHS, UseXOnXOff: boolean;
{Serial port + modem setting info}
						driverName: str255;									{Name of modem driver for this port}
						LockDTERate, DTRHangup: boolean;
				);
				TCP: (
						socket: integer;
				);
		end;	{1300 bytes}

	ResultRec = record
			result: integer;
			baudindex: integer;
			baudString: string[25];
		end;	{30 bytes}
	DriverRec = record
			Gold: boolean;		{If true, do not allow changes and display in bold}
			reserved: boolean;
			myString: array[1..9] of str255;
			numResults: integer;
			results: array[1..48] of resultRec;
		end;	{3748 bytes}

	ProcessModeTypes = (ProcessNone, ProcessUser, ProcessTerminal, ProcessNetLink, ProcessPort);

	PortDataHand = ^PortDataPtr;
	PortDataPtr = ^PortDataRec;
	PortDataRec = record
{Completion routine for routines done on a specific port, but no user}
			PortComplets: handle;
{io}
			ioBlkCnt: integer;
{main variables}
			PortPrefs: PortPrefsHand;
			Deallocate: boolean;	{if true - this will be deallocated as soon as PortComplets = nil}
			EntryNum: integer;
			Destroy: boolean;
			WaitingToClose: boolean;
			PortClosed: boolean;
{Loaded driver}
			driverInfo: driverRec;
{Tabby support}
			DoingMailerSubL: boolean;
{Port maintence variables... ADSP ports should always been in Waiting or Resetting}
			PortMode: (Resetting1, Resetting2, Resetting3, Resetting4, Resetting5, ResetError, Waiting, Answering, Terminal, SpecialUse, Online, inNetwork, HangingUp1, HangingUp2, HangingUp3, HangingUp4, HangingUp5, HangingUp6, MailerReset);
			ResetPort: boolean;							{If the port needs to be reset}
			initPort: boolean;
			lastinit: longint;
			ParseBuffer: charsHandle;
			ParseBufPos: longint;
{Prefs Stuff}
			prefsDialog: dialogPtr;
			visPrefs: boolean;
{Is port currently opened}
			portOpened: boolean;
			case ThePortTypes of
				ADSP: (
{ADSP Listener data}
						ConnectionListener: ptr;
						CLRefNum: integer;
						ListenerNameTable: ptr;
						ListenDSPPtr: ptr;
						ListenerEntity: ptr;
						RegisterNameMPP: ptr;
						DoingRegister: boolean;
				);
				TCP: (
						ListenTCPPtr: ptr;
						listenStream: ptr;
						tcpInBufPtr: ptr;
						MyTCPReadPB: ptr;
						DoingTCPRegister: boolean;
				);
				Serial: (
{RefNums of in and out ports}
						InRef, OutRef: integer;						{RefNums of current open in and out serial ports}
{Serial Buffer}
						InBufPtr: ptr;								{The input buffer I supply the Serial port with}
{other}
						HoldOffHook: boolean;
						currentBaud: longint;			{Used in calculating CPS}
						curBaudInfo: integer;	{Position in DriverInfo^^.result array of current connection}
				);
		end;	{3812 bytes}

	PortRouting = record
			WhatKind: ThePortTypes;
			case ThePortTypes of
				Serial: (
						Port: PortDataHand;
				);
				ADSP: (
						ADSPData: ptr;						{Only allocated if isADSP is true}
						ADSPccbRefNum: integer;
						ADSPsocket: integer;
						ADSPInData, ADSPOutData: ptr;
				);
				TCP: (
						tcpStream: ptr;
						tcpInBufPtr: ptr;
						tcpSocket: integer;
						MyTCPReadPB: ptr;
				);
		end;	{18 bytes}

	TerminalHand = ^TerminalPtr;
	TerminalPtr = ^TerminalRec;
	TerminalRec = record
{Completion routine for routines done on a Terminal}
			TermComplets: handle;
{IO}
			ParseBufPos: longint;
			ParseBuffer: charsHandle;
			BufUsed: longint;
			ioBlkCnt: integer;
{main variables}
			TermPort: PortRouting;
			Deallocate: boolean;	{if true - this will be deallocated as soon as TermComplets = nil}
			EntryNum: integer;
			Owner: integer;		{If non-zero, it's a ModuleID of the module which owns this terminal}
			DontDisconnect: boolean;
{Stuff for ADSP terminal name lists}
			TermMode: (TermActive, AskingADSP, OpeningADSP);
			isNetworkTerminal: boolean;
			ADSPNamesDialog: dialogPtr;
			ProcessADSPList: boolean;
{Terminals can be established by modules... If UserTerminal is true, the SysOp can type into the}
{Terminal and the SysOp will be allowed to close the termainl at any time...}
			UserTerminal: boolean;
			LocalEcho, StripHighBit, CaptureOn: boolean;
			captureRef: integer;
			curTermBaudIndex: integer;
{Terminal window stuff}
			visTermWind: boolean;
			TermWind: WindowPtr;
			AETerm: handle;
			visTransDlg: boolean;
			TransDlg: DialogPtr;
			TransProgress: Controlhandle;
{Terminal transfer protocol stuff}
			AutoSense: string[5];
			InTransfer: boolean;
			TermTransInfo: ProtoInfHand;
			TermUpload: boolean;
			TermProtocolID, TermSubProtocolID: integer;
			refCon: longint;
			LFCRs: boolean;
			DELBS: boolean;
			keyboardBuffer: DialogPtr;
		end;	{108 bytes}

	TerminalArrHand = ^TerminalArrPtr;
	TerminalArrPtr = ^TerminalArr;
	TerminalArr = array[1..99999] of TerminalHand;

	NetLinkHand = ^NetLinkPtr;
	NetLinkPtr = ^NetLinkRec;
	NetLinkRec = record
{Completion routines}
			NetComplets: Handle;
{io}
			ioBlkCnt: integer;
			ParseBuffer: charsHandle;
			ParseBufPos: longint;
{PortRouting information...  Copied out of user information if users winds up being a NetLink request}
			NetPort: PortRouting;
			Deallocate: boolean;	{if true - this will be deallocated as soon as NetComplets = nil}
			EntryNum: integer;
{Network mapping support}
			NumSystemAddresses: longint;
			SystemAddresses: SysAddListHand;
			ImmediateSystem: SysAddress;
		end;	{42 bytes}

	NetLinkArrHand = ^NetLinkArrPtr;
	NetLinkArrPtr = ^NetLinkArr;
	NetLinkArr = array[1..99999] of NetLinkHand;

	CredSettingTypes = (CreditPerCall, CreditPerDay, CreditPerWeek, CreditPerMonth);

	SecLevHand = ^SecLevPtr;
	SecLevPtr = ^SecLevRec;
	SecLevRec = record
			callsPerDay: integer;
			canReadAnony: boolean;
			canPostAnony: boolean;

			CreditSetting: CredSettingTypes;
			CreditsGiven: longint;		{Per call, day, week, or month}
			CreditsMinuteCharge: longint;

			enforceDailyDownloadLimit: boolean;
			dailyDownloadLimit: integer;

			enforceDailyDownloadKLimit: boolean;
			dailyDownloadKLimit: longint;

			enforceTransferRatio: boolean;
			transferRatio: real;	{ 1 to x ratio...  Can download transferRatio # of files per upload}

			enforceTransferKRatio: boolean;
			transferKRatio: real;

			enforceTransferCreditSystem: boolean;
			CreditsPerKUpload: integer;			{Compensation}
			CreditsPerKDownload: integer;		{Charge}

			enforcePostCreditSystem: boolean;
			CreditsPerMinPost: integer;			{Compensation}

			CanNetworkLink: boolean;		{Allow linking to other network locations}
			CanAttachToEmail: boolean;
			CanFidoNetmail: boolean;
		end;		{50 bytes}

	UserHand = ^UserPtr;
	UserPtr = ^UserRec;
	UserRec = record
			UserNumber: longint;
{identity information}
			handle: string[40];
			name: string[40];
			password: string[15];
			phone: string[13];
			streetAddress: string[40];
			cityState: string[40];
			zipCode: string[10];
			born: longint;
			Gender: boolean;			{true=male, false=female}
{Security related information}
			SecLev: integer;
			flags: packed array[1..48] of boolean;
			Credits: longint;
			sysop: boolean;
{ANSI/TEXT interface information}
			useANSI: boolean;
			scrnWidth, scrnHeight: integer;
			pauseScreens: boolean;
{BBS related user information}
			deleted: boolean;
			firstCall: longint;
			lastCall: longint;		{Used to know if Credits and daily limits need to be reset}
{daily information}
			callsToday: integer;	{Used to keep track of Max # call per day}
			todEmail, todPosts, todDownloads, todUploads: integer;
			todKDownloaded, todKUploaded: longint;
{collective information}
			kUploaded, kDownloaded: longint;
			totCalls, totEMail, totPosts, totUploads, totDownloads: longint;
			totTimeOnline: longint;	{measured in seconds... Subtract logout-seconds by login-seconds}
			Notes: str255;
		end;	{554 bytes}

	SearchUserRecPtr = ^SearchUserRec;
	SearchUserRec = record
			theUNum: longint;
			handle: string[40];
			name: string[40];
			deleted: boolean;
			lastOn: longint;
			UserListIndex: longint;		{what user is at this entry in the user list}
			WhereIsThisUser: longint;	{what entry in the user list is this user}
			found: boolean;
			SysOp: boolean;
		end;	{116 bytes}

	SearchUserHand = ^SearchUserPtr;
	SearchUserPtr = ^SearchUserList;
	SearchUserList = array[1..99999] of SearchUserRec;		{variable length}

	SingleFolderRec = record
			FolderName: str31;
			FolderPath: str255;
			theDir: DirLocInfoRec;
			FolderType: OSType;
			showInGUI: boolean;
			IconResNum: integer;	{0 = Standard folder icon}
		end;	{334 bytes}

	FolderInfoHand = ^FolderInfoPtr;
	FolderInfoPtr = ^FolderInfoRec;
	FolderInfoRec = record
			Folder: SingleFolderRec;
			NextFolder: FolderInfoHand;
			PreviousFolder: FolderInfoHand;
			FolderVars: handle;
{FolderVars stores handle to ConfRec if MAIL or MESG}
{FolderVars stores handle to TransRec if FAIL or .FIL}
		end;	{346 bytes}

	MsgNumIndexHand = ^MsgNumIndexPtr;
	MsgNumIndexPtr = ^MsgNumIndex;
	MsgNumIndex = array[1..99999] of longint;
{variable length}

	MultiMailUserHand = ^MultiMailUserPtr;
	MultiMailUserPtr = ^MultiMailUserRec;
	MultiMailUserRec = record
			Who: longint;
			toUserName: string[59];
			ToFido: boolean;
			ToFidoZone: integer;
			ToFidoI: integer;
			ToFidoII: integer;
			NextUser: MultiMailUserHand;
			LastUser: MultiMailUserHand;
		end;	{80 bytes}

	MsgHeaderHand = ^MsgHeaderPtr;
	MsgHeaderPtr = ^MsgHeaderRec;
	MsgHeaderRec = record
			title: string[50];
			fromUserNum: longint;
			fromUserName: string[59];
			FromFidoZone: integer;
			FromFido: boolean;
			FromFidoI: integer;
			FromFidoII: integer;
			toUserNum: longint;					{0 = ALL if normal, YOU if in EMAIL (multimail)... -1 = Un-owned (Network mail)}
			toUserName: string[59];
			ToFidoZone: integer;
			ToFido: boolean;
			ToFidoI: integer;
			ToFidoII: integer;
			anonymous: boolean;
			toAnonymous: boolean;				{Not in Email}
			QScan: longint;			{QScan ptr to message}
			date: longint;
			Deleted: boolean;
			noPurge: boolean;					{Always true in Email}
			threadID: integer;					{ZERO if no Threading}
			ReturnRcpt: boolean;					{Only applicable in Email}
			MsgSize: longint;						{Exact size in bytes of message text, not counting header}
			FileAttach: str31;
			FileDir: DirLocInfoRec;
		end;	{286 bytes}

	ConfHand = ^ConfPtr;		{This is saved in the 'MsgPrefs', and put into the FolderInfo FolderVars for easier access}
	ConfPtr = ^ConfRec;
	ConfRec = record
			theDir: DirLocInfoRec;
			AllowAnon: boolean;
			AllowThreads: boolean;
			NumThreads: integer;
			ThreadIDRef: integer;	{This is used to calculate ThreadID's}
			NumMessages: longint;
			LastPost: longint;
			QScanMainRef: longint;
			maxMsgs: longint;		{Max messages in entire base...  If zero, then limitless}
			maxMsgsPerThread: longint;
			maxThreads: integer;	{If threading, then number of threads allowed}
			ConfOp: longint;
			AccessSec: integer;
			AccessFlag: integer;		{1..48}
			PostSec: integer;
			PostFlag: integer;		{1..48}
			minAge: integer;
			MessageLife: integer;	{IN DAYS!          If zero, then permanent}
			ThreadLife: integer;		{IN DAYS!          Only if threading is true		If zero, then permanent}
			MakeThreadSec: integer;		{Only if threading is true}
			MakeThreadFlag: integer;		{1..48         Only if threading is true}
			HasFileSection: boolean;
			FileSectionDir: DirLocInfoRec;
			MyFolderInfo: FolderInfoHand;
			IsECHO: boolean;
			MagicECHONumber: integer;
			DataRef: integer;
			TextRef: integer;
			QScans: handle;
			ThreadResRef: integer;
			WhenOpened: longint;
			isOpened: boolean;
			DontMaint: boolean;
		end;	{154 bytes}

	ThreadInfoHand = ^ThreadInfoPtr;
	ThreadInfoPtr = ^ThreadInfoRec;
	ThreadInfoRec = record
			ThreadID: integer;				{if <1 then deleted}
			ThreadName: string[79];
			QPointer: longint;				{To tell if there are any new messages at a glance}
			NumMessages: longint;
			LastPost: longint;
			noPurge: boolean;
		end;	{96 bytes}

	ThreadIndexHand = ^ThreadIndexPtr;
	ThreadIndexPtr = ^ThreadIndex;
	ThreadIndex = array[1..99999] of ThreadInfoRec;
{variable length}

	TransHand = ^TransPtr;
	TransPtr = ^TransRec;
	TransRec = record
			theDir: DirLocInfoRec;
			DirOp: longint;
			AccessSL: integer;
			AccessFlag: integer;
			UploadSL: integer;
			UploadFlag: integer;
			DownloadSL: integer;
			DownloadFlag: integer;
			FreeDownloads: boolean;
			MinAge: integer;
			FileNameLength: integer;
			MyFolderInfo: FolderInfoHand;
			DescFileRef: integer;
			NumFiles: longint;
			UseMacBNameInUploadDesc: boolean;
			IgnorMacBinary: boolean;
			NameIndexFileRef: integer;
			DateIndexFileRef: integer;
			PopularityIndexFileRef: integer;
			NewScanFileRef: integer;
			RequireValidation: boolean;
			WhenOpened: longint;
			isOpened: boolean;
			DontMaint: boolean;
		end;	{90 bytes}

const
	ByName = 1;
	ByDate = 2;
	ByPopularity = 3;

type
	DescHand = ^DescPtr;
	DescPtr = ^DescRec;			{If DescLength > 0 then the Description follows immediately after the DescRec}
	DescRec = record
			FileName: str31;
			theDir: DirLocInfoRec;
			SizeInBytes: longint;
			UploadDate: longint;
			ULByWhoNum: longint;
			DownloadCount: integer;
			LastDL: longint;
			Validated: boolean;
			Keywords: string[45];
			DescLength: integer;
		end;	{138 bytes}

	DynamPriHand = ^DynamPriPtr;
	DynamPriPtr = ^DynamPriArray;
	DynamPriArray = array[1..99999] of handle;		{variable length}

	UserActionTypePtr = ^UserActionType;
	UserActionType = (Prompting, ListText, Repeating, None, inEditor, SysOpChat, Transfering);

{Prompting, ListText, Repeating and None are handled internally...}
{inEditor, SysOpChat and Transfering are not handled differently from "None" as far as the Modules}
{are concerned.  They can be cased to find user location, but should not be depended on... That's what}
{the booleans in the UserInfoRec are for... This are just occasional reference... More fields may be}
{added at a later date}

	WrapType = (AtWord, AtCharacter, DontWrap);
const
{promptTypes }
	AutoAccept = 1;
	NormalPrompt = 2;
	PauseType = 3;
	PhonePrompt = 4;
type
	AcceptHand = ^AcceptPtr;
	AcceptPtr = ^AcceptRec;
	AcceptRec = record
			TheChar: char;
			DisplayWord: str255;
			MakePrompt: str255;
		end;	{514 bytes}

{Needs to be reworked}
	PromptPtr = ^PromptRec;
	PromptRec = record
			Promptline: str255;
			PromptLength: integer;
			AllowChars: str255;	{If blank, anything goes...  In order to just accept numbers with NumberPrompt, put 0 to 9 here}
			AllowESCCode: boolean;		{Wether or not to allow the escape code... TRUE for an ansi editor, but false if you}
				    {want to deal with the possibility of entering ansi codes to prompts}
			FilterInput: boolean;			{If true, all high end characters will be stripped, regardless of AllowChars}
			BreakChar: char;				{If the first character in an autoaccept is this, then it lets you continue to input}
			promptType: integer;		{Value equivilent to promptType constants/ represents position within PromptFilters array}
			Capitalize: boolean;
			smartCaps: boolean;
			NumberPrompt: boolean;
			HighNum, LowNum: integer;		{Only valid with an AutoAccept Prompt }
			ReplaceChar: char;					{Character to replace all input with (for passwords, etc)}
			Wrap: WrapType;
			Wrapped: boolean;
			Invisible: boolean;
			DoBackGround: boolean;
			BackGroundColor: integer;
			LockAutos: boolean;
			numAuto: integer;					{only if prompttype = autoaccept}
			autoAccepts: array[1..100] of AcceptHand;
			curPrompt: str255;
			excess: str255;
			preserveANSIonCR: boolean;
			PromptFilter: ProcPtr;
			DeAllocPromptPrivates: boolean;
			PromptPrivates: handle;
			RestoreANSIAfterPause: boolean;
			StartPromptANSI: ANSIChar;	{Color of start of prompt... Saved in PromptUsers, used in ReprintPrompt}
			MidPromptANSI: ANSIChar;		{Color after promptline, but before the input text...  For color calculating when backspacing over ANSI tokens}
			UseCurrentANSIForInput: boolean;	{Use current instead of MidPromptANSI.   Set this to true before calling}
			{prompt routine to force new prompts input to use current ANSI color, even if the promptline changes it.}
			AllowLFs: boolean;
			AllowNULLs: boolean;
			reserved: packed array[1..478] of char;	{Reserved for future expansion}
													{So, hopefully, you won't have to keep recompiling everything}
		end;	{1952 bytes}

{Needs to be reworked}
	ListTextRec = record
			lockListText: boolean;
			MyListText: charsHandle;
			curSendSize: integer;			{Size currently in memory}
			TotalSize: longint;				{Total size of file}
			LoadedSoFar: longint;			{position within TotalSize from which to load next}
											{No more loading is needed if LoadedSoFar = TotalSize}
			SentSoFar: integer;				{position within curSendSize from which to send next}
											{Loading needs to be done once SentSoFar = curSendSize}
			DoPause: boolean;				{Used internally... Don't screw with it}
			FRefNum: integer;
			ObeyScript: boolean;
			curBlock: charsHandle;				{Current block being processed internally}
			FileOpened: boolean;
			HitScriptToken: boolean;
			autoLFs: boolean;
			reserved: packed array[1..22] of char;	{Reserved for future expansion}
													{So, hopefully, you won't have to keep recompiling everything}
		end;	{54 bytes}

{If user not ADSP or network linked, calculate CPS with port's currentBaud}
	UserInfoHand = ^UserInfoPtr;
	UserInfoPtr = ^UserInfoRec;
	UserInfoRec = record
{IO variables}
			CompletionRoutines: handle;
			ioBlkCnt: integer;
			IOLeftOver: Str255;
{This is used by the application for User window user specific variables}
			UserWindowStuff: handle;
{Main variables}
			UserPort: PortRouting;
			EntryNum: integer;		{pascal ActiveEntry ...  Position within Users array of THIS user}
			Deallocate: boolean;	{if true - HangUp as soon as CompletionRoutines = nil}
			UserHold: boolean;		{If true, processUser mode will not process this user.  Leave user alone if true}
			PatchHasCarrier: boolean;	{If true, user will not be automatically logged off when carrier is lost}
			theUser: UserRec;		{theUser is the online user, temp user is for email, etc}
			Address: SysAddress;			{unique online address (for host links and GUI users programs}
											{All fields should be zero for THIS system}
			GUIPos: integer;		{Position within NetLinks here, or on other host system if logged on through network}
			OriginPos: integer;		{Position within User array of other host of network linked ANSI/TEXT user}
			LocalLogon: boolean;
{When sending something to a text user linked from another BBS, put negated OriginPos into GUIPos}
			ModulePrivates: DynamPriHand;		{Module user privates...  Allocated depending on num modules}
{Incoming Data}
			UserParseBuffer: charsHandle;
			UserParseBufPos: longint;	{Number of characters in UserParseBuffer... Also position to insert new chars at}
			BufUsed: longint;
{If inGUI is false, allow terminal window to be opened}
			inGUI: boolean;
			NetUser: boolean;		{must be true if inGUI is true}
{User/Module/Carrier maintence variables}
			credits: longint;			{Copied out of theUser.credits at Login}
			loginTime: longint;		{Exact time user connected}
			beenWarned: boolean;		{Has user been told they're almost out of time?}
			beenWarnedHitAKey: boolean;
			LastCreditUpdate: longint;	{Time of last credit/time compensation (done every idle)}
			noTimeOut: boolean;		{If true, user will not get charged for credits}
			tempNoTimeOut: integer;
			LastKeyHit: longint;	{tickCount when last time user pressed a key.. or that data was received from GUI user}
			DontGiveCredits: boolean;
			DoCallLogon: boolean;
			LoggedOn: boolean;
			ChatCallOn: boolean;
{NON GUI variables and saved stacks}
			UserDisable: boolean;
			curModule: integer;
			savedModules: handle;
			myPrompt: PromptRec;
			SavedPrompts: handle;
			isPrompting, aborted, inSysOpChat: boolean;
			UserAction: UserActionType;
			savedActions: handle;
			SavedANSIStack: handle;		{Stack of ANSI strings generated during SaveANSI and sent during RestoreANSI.}
			editorText: charsHandle;
			editorTextLength: integer;
			inListText: boolean;
			ListTextStuff: ListTextRec;
			DoingAutoChar: boolean;	{Last char was a CR and AutoLF's is true}
			PauseCRs: integer;
			AutoPause: boolean;
{NON GUI "node" window handling variables}
			visTermWind: boolean;
			TermWind: WindowPtr;
			AETerm: handle;
			visTransDlg: boolean;
			TransDlg: DialogPtr;
			TransProgress: Controlhandle;
			CaptureOn: boolean;
			captureRef: integer;
{Seperate file stuff for batch and single so that single files can be downloaded}
{Without upsetting the batch in construction...  GUI will just use the Batch one.. in GUI isBatch always = true}
			Uploading: boolean;		{True = uploading; false = downloading       (Only valid while in Transfering UserAction)}
			isBatch: boolean;
			curProtocolID, curSubProtocolID: integer;
			DownloadProtoInfoHand, UploadProtoInfoHand: ProtoInfHand;			{Transfer variables}
			BatchDownloadProtoInfoHand, BatchUploadProtoInfoHand: ProtoInfHand;			{Transfer variables}
			UserPauseOn: boolean;	{IMPORTANT!  Never check theUser.pauseScreens.  This will reflect the NonStop pausing option}
		end;	{2990 bytes}

{How users online work...  When a user logs on, a NIL position in array is looked for...}
{If that fails, array is enlarged with SetHandleSize and a new user is allocated... When user}
{disconnects, user is deallocated and IF that user is the final user, the array is resized so as to}
{Purge out all excess user positions (which will be NILs) at the end of the array}
{Users aren't moved around within the array to allow for the ActiveEntry variable to remain valid at all times}

	OnlineUsersArrHand = ^OnlineUsersArrPtr;
	OnlineUsersArrPtr = ^OnlineUsersArr;
	OnlineUsersArr = array[1..99999] of UserInfoHand;			{Dynamically allocated list of users online}

	PortDataArrHand = ^PortDataArrPtr;
	PortDataArrPtr = ^PortDataArr;
	PortDataArr = array[1..99999] of PortDataHand;

{Anything that needs to be maintained between logoffs}
	SystemPrefsHand = ^SystemPrefsPtr;
	SystemPrefsPtr = ^SystemPrefsRec;
	SystemPrefsRec = record
			NumPorts: integer;
{Default Modules}
			LoginModule: string[10];
			editorModule: string[10];
			sysOpChatModule: string[10];
			FastLoginModule: string[10];
{Passwords}
			SysopPassword: string[10];
			NewUserPassword: string[10];
{System maint and running total variables}
			numCalls: longint;
			lastMaintenance: longint;
			OldGlobalQPointer: longint;
{Totals are logged and reset during maint}
			postsToday, emailToday, upldsToday, dnldsToday, callsToday, timeToday: integer;
{Tabby/F1 Support}
			ExternalMailer: boolean;
			MailerName: str31;
			MailerPort: integer;	{Not the fidoNet Node number, the BBS node to turn over to Tabby}
			SubLaunchMailer: boolean;
			AcceptCrashmail: boolean;
{New user variables}
			newSecLevel: integer;
			newFlags: packed array[1..48] of boolean;
			newUserCredits: integer;
{System prefs}
			closedSystem: boolean;
			UseHandles: boolean;
			logDays: integer;
			FileTransferBuffer: integer;	{in K...  Must be divisible by 8}
			SysOpAvailable: boolean;	{Can be changed often manually with menu item.. Perhaps I need available hours}
			ThisSystem: SysAddress;	{Address of this system...  Arbitrary}
			MaxTicksInProtocol: integer;
{Terminal and ANSI window prefs}
			TerminalWindowBuffer: integer;
			TerminalReceiveFolder: DirLocInfoRec;
			BlackBackground: boolean;	{True = White on Black, false = Black on White}
			Use16Color: boolean;
			AllocateWindowForUser: boolean;
			UserWindowBuffer: integer;
			DisplayUserWindOnConnect: boolean;
{Timeouts}
			UserTimeOut: integer;	{# of minutes a key must be pressed within}
			UserWarning: integer;	{# of minutes after last keypress a warning is issued... Must be smaller than UserTimeOut}
{Running totals}
			totalMessages: longint;
			totalFiles: longint;
			OffhookForMaint: boolean;
			DisconnectForMaint: boolean;
			LogSysOpLogons: boolean;
			CanColorANSI: boolean;
		end;	{228 bytes}

	ProtoIndexItem = record
			name: str255;
			ProtoID: integer;
			SubProtoID: integer;
			SubProtoCan: ProtoCan;
		end;	{262 bytes}

	ProtoIndexHand = ^ProtoIndexPtr;
	ProtoIndexPtr = ^ProtoIndexArr;
	ProtoIndexArr = array[1..99999] of ProtoIndexItem;

	FlagHand = ^FlagPtr;		{A short array of strings for flag names.  This makes them much}
	FlagPtr = ^FlagRec;			{easier to edit within the program (see security editor)}
	FlagRec = array[1..48] of str255;

	DrvrIndxInfoRec = record
			name: str31;
			Gold: boolean;
		end;	{34 bytes}

	DriverIndexHand = ^DriverIndexPtr;
	DriverIndexPtr = ^DriverIndexArr;
	DriverIndexArr = array[1..99999] of DrvrIndxInfoRec;

	NameIndexHand = ^NameIndexPtr;
	NameIndexPtr = ^NameIndexArr;
	NameIndexArr = array[1..99999] of str31;

	TransMenuIndexRec = record
			ProtoID: integer;
			SubProtoID: integer;
			Batch: boolean;
		end;	{6 bytes}

	TransMenuIndexHand = ^TransMenuIndexPtr;
	TransMenuIndexPtr = ^TransMenuIndexArr;
	TransMenuIndexArr = array[1..99999] of TransMenuIndexRec;

	allGlobalsPtr = ^allGlobalsRec;
	allGlobalsRec = record
			CompatRef: integer;	{This integer will change every major change in Headers...  Use to find out if module is compatable}
{Port vars}
			SystemPrefs: SystemPrefsHand;{Kept locked}
			NumPorts: integer;
			Ports: PortDataArrHand;		{Dynamic depending on number of ports setup... Can change during runtime!  (kept locked (both))}
{Terminal Vars}
			NumTerms: integer;	{Num of positions in Terms array}
			Terms: TerminalArrHand;	{kept locked (both)}
{User Vars}
			totalUsers: longint;
			shortUserList: SearchUserHand;
			numUsersOnline: integer;
			OnlineUsers: OnlineUsersArrHand;	{kept locked (both)}
{Network Stuff}
			NumNetLinks: integer;
			NetLinks: NetLinkArrHand;{kept locked (both)}
{Module Vars}
			NumModules: integer;
			Modules: ModuleArrHand;		{Dynamic depending on number of modules there are}
			ModuleIndex: NameIndexHand;
{Driver information}
			NumDrivers: integer;
			DriverIndex: DriverIndexHand;
{Protocol Stuff}
			NumProtos: integer;
			ProtoIndex: ProtoIndexHand;
			TheProtos: ProtoInterfaceHand;				{Protocol interface information (kept locked)}
{General System data}
			AppRes, PrefRes, BBSRes, FolderInfoRes: integer;	{Resource forks}
			AppRef, UserFileRef: integer;	{Data forks}
			AppVRefNum: integer;
{DirIDs need to be reworked}
			GenericVRef: integer;
			filesDir, ModuleDir, logsDir, driversDir, emailDir, AppDir, ProtoDir, GenericDir: longint;
			RootDir, EMailAttachDir: longint;
{Printing stuff}
			hPrint: handle;	{Actually THPrint}
			PrintDlg: dialogPtr;
{Internal Sceduling event queue}
			ScheduledEvents: handle;
{External Mailer support variables}
			TriedImp: boolean;			{Set to false to trigger Generic Import importing}
{Folderer info}
			FolderInfoList: FolderInfoHand;
			LastFolder: FolderInfoHand;
{Flag data}
			AllFlags: FlagHand;
{Environment data}
			inBackground: boolean;
{Module-access variables}
			message: integer;
			Incoming: longint;	{Can be longint, pointer, handle, etc}
			IncomingSize: longint;		{Usually size... Can be a refcon}
			IncomingType: OSType;
			ModuleID: integer;		{ID of module being called... Used to get perUser privates and module privates}
			CModuleID: integer;
			ProcessMode: ProcessModeTypes;
			ActiveEntry: integer;
			CActiveEntry: integer;
{Updated depending on ProcessMode and current Terminal, User, NetLink and port}
			MyPort: PortRouting;
			PromptFilters: array[1..10] of ProcPtr;
			PromptPrivs: array[1..10] of handle;
			Procs: ProcArray;			{Passed procedures... Fix array length later}
		end;	{272 bytes with 1 ProcPtr}

const
	CheckErrP = $0000;
	SendStringP = $0004;
	SendTextPtrP = $0008;
	SendDataPtrP = $000C;
	SendTextHandleP = $0010;
	SendDataHandleP = $0014;
	DoneSendingP = $0018;
	AlmostDoneSendingP = $001C;
	SendThisPtrP = $0020;
	CalcChecksumP = $0024;
	UpdCRC16P = $0028;
	calc_crc16P = $002C;
	UpdCRC32P = $0030;
	calc_crc32P = $0034;
	PurgeSentP = $0038;
	PurgePendingP = $003C;
	LogTextP = $0040;
	LogErrorStringP = $0044;
	ClearProtoInfoP = $0048;
	AddFileToQueP = $004C;
	SendANSIStringP = $0050;
	SendANSIPtrP = $0054;
	SendANSIHandleP = $0058;
	PromptUserP = $005C;
	UnLockModuleP = $0060;
	newFolderP = $0064;
	BackSpaceP = $0068;
	GetModuleByKeywordP = $006C;
	LinkP = $0070;
	DoCRP = $0074;
	ReprintPromptP = $0078;
	InputStringP = $007C;
	YesOrNoP = $0080;
	PausePromptP = $0084;
	ListTextHandleP = $0088;
	ListTextResourceP = $008C;
	ListTextFileP = $0090;
	ANSICodeP = $0094;
	SetPosP = $0098;
	ClearScreenP = $009C;
	FindUserP = $00A0;
	InputNumberP = $00A4;
	DisconnectP = $00A8;
	WriteUserP = $00AC;
	EnterEditorP = $00B0;
	RandomNumberP = $00B4;
	WriteMsgP = $00B8;
	xDefaultUserItemP = $00BC;
	DefaultUserItemProc = 47;
	GetOpenFileDirIDP = $00C0;
	GetDirIDFromWDP = $00C4;
	CountCharsP = $00C8;
	HasAccessP = $00CC;
	GetKeywordByIDP = $00D0;
	LinkByKeywordP = $00D4;
	PlayAsyncSoundP = $00D8;
	MakeNewUserAcctP = $00DC;
	LoadConfP = $00E0;
	LoadFileNewScanP = $00E4;
	ReadMessageByNumP = $00E8;
	ReadMsgHeaderByNumP = $00EC;
	ReadIndexThreadInfoP = $00F0;
	ReadThreadInfoP = $00F4;
	SaveThreadInfoP = $00F8;
	NewThreadP = $00FC;
	ReadNextMsgP = $0100;
	ReadNextMsgHeadP = $0104;
	ReadNextMsgToP = $0108;
	ReadNextMsgHeadToP = $010C;
	ReadNextMsgFromP = $0110;
	ReadNextMsgHeadFromP = $0114;
	LoadMsgQScanP = $0118;
	SaveMsgQScanP = $011C;
	ReadNextNewMsgP = $0120;
	ReadNextNewMsgHeadP = $0124;
	ReadNextNewMsgToP = $0128;
	ReadNextNewMsgHeadToP = $012C;
	AddToMultiMailP = $0130;
	DisposeMultiMailP = $0134;
	WriteMultiEMailP = $0138;
	ToggleDeleteMsgP = $013C;
	Purge1MsgP = $0140;
	SaveFileNewScanP = $0144;
	HasNextNewMsgP = $0148;
	HasNextMsgToP = $014C;
	HasNextNewMsgToP = $0150;
	HasNextMsgFromP = $0154;
	ReadNextMsgAfterDateP = $0158;
	ReadNextMsgHeadAfterDateP = $015C;
	ReadNextMsgToAfterDateP = $0160;
	ReadNextMsgHeadToAfterDateP = $0164;
	PurgeMsgsBeforeDateP = $0168;
	ToggleNoPurgeMsgP = $016C;
	DeleteThreadP = $0170;
	LoadNextNewDescP = $0174;
	InputBGColorStringP = $0178;
	GetFolderNameP = $017C;
	GetParentDirIDP = $0180;
	FindFolderInfoP = $0184;
	FindFolderInfoByTypeP = $0188;
	AddFolderP = $018C;
	DeleteFolderP = $0190;
	GetDriveP = $0194;
	ToggleNoPurgeThreadP = $0198;
	PurgeOldThreadsP = $019C;
	HasNextDeletedMsgToP = $01A0;
	HasNextDeletedMsgP = $01A4;
	BuildMsgNumIndexP = $01A8;
	BuildMsgToNumIndexP = $01AC;
	BuildMsgFromNumIndexP = $01B0;
	IndexThreadInfoP = $01B4;
	BBSDialogP = $01B8;
	BBSPrintHookP = $01BC;
	PrintItP = $01C0;
	BBSRmveDlogP = $01C4;
	QuasiModalP = $01C8;
	TrapAvailableP = $01CC;
	RemoveFileFromQueP = $01D0;
	SetDlgFontP = $01D4;
	AlertUserP = $01D8;
	AddToDirQueP = $01DC;
	RemoveFromDirQueP = $01E0;
	EnterTransferP = $01E4;
	FindUserByRealNameP = $01E8;
	StartPrintP = $01EC;
	PathNameFromDirIDP = $01F0;
	ClearPromptP = $01F4;
	InputPhoneNumberP = $01F8;
	FindUserByNumP = $01FC;
	FindUserOnlineP = $0200;
	LoadTransP = $0204;
	LoadNextDescByKeywordP = $0208;
	SelectDirectoryP = $020C;
	GetFileSizeP = $0210;
	SaveDescByFileNameP = $0214;
	LoadNextDescP = $0218;
	SaveDescByIndexP = $021C;
	RemoveDescByIndexP = $0220;
	LoadNextDescAfterDateP = $0224;
	LoadNextDescByUploaderP = $0228;
	LoadNextDescByFileMaskP = $022C;
	LoadNextDescByDescMaskP = $0230;
	SaveNewDescP = $0234;
	pushPromptP = $0238;
	popPromptP = $023C;
	pushActionP = $0240;
	popActionP = $0244;
	pushModuleP = $0248;
	popModuleP = $024C;
	SetPromptTypeP = $0250;
	LockModuleP = $0254;
	BackUpSpaceP = $0258;
	ResumePromptP = $025C;
	TextSearchP = $0260;
	GetProtosP = $0264;
	SendToUserP = $0268;
	SendStringToUserP = $026C;
	AgeP = $0270;
	DuplicateFileP = $0274;
	InstallScheduledEventP = $0278;
	PathNameFromWDP = $027C;
	CrunchDescP = $0280;
	SetIndStringP = $0284;
	GetKeyResP = $0288;
	SetKeyResP = $028C;
	GetMTypeResP = $0290;
	SetMTypeResP = $0294;
	GetGUIAliasP = $0298;
	SetGUIAliasP = $029C;
	GetGUIResourceP = $02A0;
{Unused1P = $02A4;}
{Unused2P = $02A8;}
{Unused3P = $02AC;}
{Unused4P = $02B0;}
{Unused5P = $02B4;}
{Unused6P = $02B8;}
{Unused7P = $02BC;}
	GetTotalResIndexP = $02C0;
	NotifyUserP = $02C4;
	Save1MsgHeadP = $02C8;
	BetterAlertUserP = $02CC;
	InstallCompletionP = $02D0;
	SendToModuleP = $02D4;
	BroadcastToAllP = $02D8;
	BroadcastStringToAllP = $02DC;
	pushModeP = $02E0;
	popModeP = $02E4;
	RemoveCompletionP = $02E8;
	RemoveCompletionFromAllP = $02EC;
	NewTerminalP = $02F0;
	EndTerminalP = $02F4;
	SendPtrToNeighborP = $02F8;
	SendPtrToHostP = $02FC;
	RouteNetHandleP = $0300;
	RouteNetPtrP = $0304;
	SendJustHeaderP = $0308;
	IsValidFolderP = $030C;
	MakeTimeStringP = $0310;
	SetCtlP = $0314;
	GetCtlP = $0318;
	SetCtlValP = $031C;
	GetCtlValP = $0320;
	SetEBValP = $0324;
	GetEBValP = $0328;
	SetEBP = $032C;
	GetEBP = $0330;
	GetSecurityP = $0334;
	DeleteResIndexEntryP = $0338;
	ReadNextNoticeP = $033C;
	BroadcastLocalIMCP = $0340;
	SendToModuleByIDP = $0344;
	SaveANSIP = $0348;
	RestoreANSIP = $034C;
	GetCurrentANSIP = $0350;
	ANSIToStringP = $0354;
	ANSIDifToStringP = $0358;
	FixColorP = $035C;
	ANSIStringToCharP = $0360;
	GetDefaultANSIP = $0364;
	SetANSIToDefaultP = $0368;
	GetDirIDP = $036C;
	FinishPrintP = $0370;
	FileExistsP = $0374;
	ReadNextMsgByContentsP = $0378;
	ReadNextMsgHeadByContentsP = $037C;
	FlushFileP = $0380;
	CloseFileP = $0384;
	ReadNextMsgByTitleP = $0388;
	ReadNextMsgHeadByTitleP = $038C;
	IsBeforeP = $0390;
	HasCarrierP = $0394;
	SetItemHiliteP = $0398;
	GetItemHiliteP = $039C;
	GiveCreditsP = $03A0;
	DeleteFileP = $03A4;
	SetEBExtendedValP = $03A8;
	GetEBExtendedValP = $03AC;
	SwitchToEntryP = $03B0;
	CSwitchToEntryP = $03B4;
	CFindUserOnlineP = $03B8;
	CSendToUserP = $03BC;
	CSendStringToUserP = $03C0;
	CBroadcastToAllP = $03C4;
	CBroadcastStringToAllP = $03C8;
	NewSerialTerminalP = $03CC;
	NewTCPTerminalP = $03D0;
	NewADSPTerminalP = $03D4;
	AllocateUserP = $03D8;
	WordWrapP = $03DC;
	DoAddLFsP = $03E0;
	DoStripLFsP = $03E4;
	OpenFileP = $03E8;
	OpenFileRFP = $03EC;
	GetPosP = $03F0;

procedure CheckErr (theErr: OSErr; logStr: string; theProcs: ProcArray);
{procedure 0}
{$IFC UNDEFINED FPC}inline
$205F, $2050, $4E90;{$ENDC}

procedure SendString (TheText: string; DataType: OSType; theProcs: ProcArray);
{Procedure 1}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SendStringP, $4E90;{$ENDC}

procedure SendTextPtr (TheText: charsPtr; Offset, NumChars: integer; DataType: OSType; theProcs: ProcArray);
{procedure 2}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SendTextPtrP, $4E90;{$ENDC}

procedure SendDataPtr (TheData: Ptr; Size: integer; DataType: OSType; theProcs: ProcArray);
{procedure 3}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SendDataPtrP, $4E90;{$ENDC}

procedure SendTextHandle (TheText: charsHandle; Offset, NumChars: integer; DataType: OSType; theProcs: ProcArray);
{procedure 4}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SendTextHandleP, $4E90;{$ENDC}

procedure SendDataHandle (TheData: Handle; Size: integer; DataType: OSType; theProcs: ProcArray);
{Procedure 5}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SendDataHandleP, $4E90;{$ENDC}

function DoneSending (theProcs: ProcArray): boolean;
{procedure 6}
{$IFC UNDEFINED FPC}inline
$205F, $2068, DoneSendingP, $4E90;{$ENDC}

function AlmostDoneSending (theProcs: ProcArray): boolean;
{Procedure 7}
{$IFC UNDEFINED FPC}inline
$205F, $2068, AlmostDoneSendingP, $4E90;{$ENDC}

procedure SendThisPtr (ThePtr: Ptr; Size: longint; DataType: OSType; theProcs: ProcArray);
{procedure 8}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SendThisPtrP, $4E90;{$ENDC}

function CalcChecksum (MyBuffer: Ptr; Length: integer; theProcs: ProcArray): byte;
{Procedure 9}
{$IFC UNDEFINED FPC}inline
$205F, $2068, CalcChecksumP, $4E90;{$ENDC}

function UpdCRC16 (cp: byte; crc: integer; theProcs: ProcArray): integer;
{procedure 10}
{$IFC UNDEFINED FPC}inline
$205F, $2068, UpdCRC16P, $4E90;{$ENDC}

function calc_crc16 (Buffer: Ptr; length: integer; theProcs: ProcArray): integer;
{Procedure 11}
{$IFC UNDEFINED FPC}inline
$205F, $2068, calc_crc16P, $4E90;{$ENDC}

function UpdCRC32 (octet: byte; crc: longint; theProcs: ProcArray): longint;
{procedure 12}
{$IFC UNDEFINED FPC}inline
$205F, $2068, UpdCRC32P, $4E90;{$ENDC}

function calc_crc32 (Buffer: Ptr; length: integer; theProcs: ProcArray): longint;
{Procedure 13}
{$IFC UNDEFINED FPC}inline
$205F, $2068, calc_crc32P, $4E90;{$ENDC}

procedure PurgeSent (theProcs: ProcArray);
{procedure 14}
{$IFC UNDEFINED FPC}inline
$205F, $2068, PurgeSentP, $4E90;{$ENDC}

procedure PurgePending (theProcs: ProcArray);
{procedure 15}
{$IFC UNDEFINED FPC}inline
$205F, $2068, PurgePendingP, $4E90;{$ENDC}

procedure LogText (theText: string; PutInMainLog: boolean; theProcs: ProcArray);
{procedure 16}
{$IFC UNDEFINED FPC}inline
$205F, $2068, LogTextP, $4E90;{$ENDC}

procedure LogErrorString (WhatError, Where: string; theProcs: ProcArray);
{procedure 17}
{$IFC UNDEFINED FPC}inline
$205F, $2068, LogErrorStringP, $4E90;{$ENDC}

procedure ClearProtoInfo (TheProtoStuff: ProtoInfHand; theProcs: ProcArray);
{Procedure 18}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ClearProtoInfoP, $4E90;{$ENDC}

procedure AddFileToQue (TheFile: FilesRec; ProtoInfoHand: ProtoInfHand; DontDup: boolean; theProcs: ProcArray);
{Procedure 19}
{$IFC UNDEFINED FPC}inline
$205F, $2068, AddFileToQueP, $4E90;{$ENDC}

procedure SendANSIString (TheText: string; botherToFilter: boolean; theProcs: ProcArray);
{procedure 20}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SendANSIStringP, $4E90;{$ENDC}

procedure SendANSIPtr (TheText: charsPtr; Offset, NumChars: integer; botherToFilter: boolean; theProcs: ProcArray);
{procedure 21}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SendANSIPtrP, $4E90;{$ENDC}

procedure SendANSIHandle (TheText: charsHandle; Offset, NumChars: integer; botherToFilter: boolean; theProcs: ProcArray);
{procedure 22}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SendANSIHandleP, $4E90;{$ENDC}

procedure PromptUser (theProcs: ProcArray);
{procedure 23}
{$IFC UNDEFINED FPC}inline
$205F, $2068, PromptUserP, $4E90;{$ENDC}

procedure UnLockModule (theProcs: ProcArray);
{procedure 24}
{$IFC UNDEFINED FPC}inline
$205F, $2068, UnLockModuleP, $4E90;{$ENDC}

function newFolder (VRefNum: integer; ParentDirID: longint; Foldername: string; var TheDirID: longint; theProcs: ProcArray): OSErr;
{procedure 25}
{$IFC UNDEFINED FPC}inline
$205F, $2068, newFolderP, $4E90;{$ENDC}

procedure BackSpace (Num: integer; theProcs: ProcArray);
{procedure 26}
{$IFC UNDEFINED FPC}inline
$205F, $2068, BackSpaceP, $4E90;{$ENDC}

function GetModuleByKeyword (keyword: string; theProcs: ProcArray): integer;
{procedure 27}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetModuleByKeywordP, $4E90;{$ENDC}

function Link (which, index: integer; theProcs: ProcArray): OSErr;
{procedure 28}
{$IFC UNDEFINED FPC}inline
$205F, $2068, LinkP, $4E90;{$ENDC}

procedure DoCR (Num: integer; theProcs: ProcArray);
{procedure 29}
{$IFC UNDEFINED FPC}inline
$205F, $2068, DoCRP, $4E90;{$ENDC}

procedure ReprintPrompt (theProcs: ProcArray);
{procedure 30}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ReprintPromptP, $4E90;{$ENDC}

procedure InputString (theString, accepted: string; length: integer; wrap: wraptype; autoentry, doSmartCaps, autoCap, filterit, CRBefore: boolean; replace: char; theProcs: ProcArray);
{procedure 31}
{$IFC UNDEFINED FPC}inline
$205F, $2068, InputStringP, $4E90;{$ENDC}

procedure YesOrNo (theString: string; YesIsDefault: boolean; theProcs: ProcArray);
{procedure 32}
{$IFC UNDEFINED FPC}inline
$205F, $2068, YesOrNoP, $4E90;{$ENDC}

procedure PausePrompt (thePrompt: string; theProcs: ProcArray);
{procedure 33}
{$IFC UNDEFINED FPC}inline
$205F, $2068, PausePromptP, $4E90;{$ENDC}

procedure ListTextHandle (thehandle: handle; DeAlloc, ignorScript: boolean; theProcs: ProcArray);
{procedure 34}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ListTextHandleP, $4E90;{$ENDC}

procedure ListTextResource (ResourceID: integer; thetype: ResType; ignorScript: boolean; theProcs: ProcArray);
{procedure 35}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ListTextResourceP, $4E90;{$ENDC}

procedure ListTextFile (FileName: string; VRefNum: integer; DirID: longint; ignorScript: boolean; theProcs: ProcArray);
{procedure 36}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ListTextFileP, $4E90;{$ENDC}

procedure ANSICode (it: string; theProcs: ProcArray);
{procedure 37}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ANSICodeP, $4E90;{$ENDC}

procedure SetPos (v, h: integer; theProcs: ProcArray);
{procedure 38}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SetPosP, $4E90;{$ENDC}

procedure ClearScreen (theProcs: ProcArray);
{procedure 39}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ClearScreenP, $4E90;{$ENDC}

function FindUser (someString: string; var aUser: UserRec; theProcs: ProcArray): boolean;
{procedure 40}
{$IFC UNDEFINED FPC}inline
$205F, $2068, FindUserP, $4E90;{$ENDC}

procedure InputNumber (theString, accepted: string; low, high: integer; filterIt, CRBefore: boolean; theProcs: ProcArray);
{procedure 41}
{$IFC UNDEFINED FPC}inline
$205F, $2068, InputNumberP, $4E90;{$ENDC}

procedure Disconnect (theProcs: ProcArray);
{procedure 42}
{$IFC UNDEFINED FPC}inline
$205F, $2068, DisconnectP, $4E90;{$ENDC}

procedure WriteUser (someUser: UserRec; theProcs: ProcArray);
{procedure 43}
{$IFC UNDEFINED FPC}inline
$205F, $2068, WriteUserP, $4E90;{$ENDC}

procedure EnterEditor (theProcs: ProcArray);
{procedure 44}
{$IFC UNDEFINED FPC}inline
$205F, $2068, EnterEditorP, $4E90;{$ENDC}

function RandomNumber (high, low: integer; theProcs: ProcArray): integer;
{procedure 45}
{$IFC UNDEFINED FPC}inline
$205F, $2068, RandomNumberP, $4E90;{$ENDC}

function WriteMsg (Conf: ConfHand; TheMessage: charsHandle; var MsgHead: MsgHeaderRec; theProcs: ProcArray): boolean;
{procedure 46}
{$IFC UNDEFINED FPC}inline
$205F, $2068, WriteMsgP, $4E90;{$ENDC}

procedure DefaultUserItem (theDialog: DialogPtr; theItem: integer; theProcs: ProcArray);
{procedure 47}
{$IFC UNDEFINED FPC}inline
$205F, $2068, xDefaultUserItemP, $4E90;{$ENDC}

function GetOpenFileDirID (theRefNum: integer; var TheDirID: longint; theProcs: ProcArray): OSErr;
{procedure 48}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetOpenFileDirIDP, $4E90;{$ENDC}

function GetDirIDFromWD (WDRefNum: integer; var TheDirID: longint; theProcs: ProcArray): OSErr;
{procedure 49}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetDirIDFromWDP, $4E90;{$ENDC}

function CountChars (TheChars: ptr; Offset, Size: integer; var AnyLFsOrCRs: boolean; theProcs: ProcArray): integer;
{procedure 50}
{$IFC UNDEFINED FPC}inline
$205F, $2068, CountCharsP, $4E90;{$ENDC}

function HasAccess (TheModule: string; theProcs: ProcArray): boolean;
{procedure 51}
{$IFC UNDEFINED FPC}inline
$205F, $2068, HasAccessP, $4E90;{$ENDC}

function GetKeywordByID (which, index: integer; TheKeyword: StringPtr; theProcs: ProcArray): OSErr;
{Procedure 52}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetKeywordByIDP, $4E90;{$ENDC}

function LinkByKeyword (keyword: string; theProcs: ProcArray): OSErr;
{Procedure 53}
{$IFC UNDEFINED FPC}inline
$205F, $2068, LinkByKeywordP, $4E90;{$ENDC}

function PlayAsyncSound (SoundHandle: handle; NumTimes: integer; theProcs: ProcArray): boolean;
{Procedure 54}
{$IFC UNDEFINED FPC}inline
$205F, $2068, PlayAsyncSoundP, $4E90;{$ENDC}

procedure MakeNewUserAcct (var someUser: UserRec; theProcs: ProcArray);
{Procedure 55}
{$IFC UNDEFINED FPC}inline
$205F, $2068, MakeNewUserAcctP, $4E90;{$ENDC}

function LoadConf (VRefNum: integer; theDir: longint; var Conf: ConfHand; theProcs: ProcArray): boolean;
{Procedure 56}
{$IFC UNDEFINED FPC}inline
$205F, $2068, LoadConfP, $4E90;{$ENDC}

function LoadFileNewScan (Trans: TransHand; UserNum: longint; theProcs: ProcArray): longint;
{Procedure 57}
{$IFC UNDEFINED FPC}inline
$205F, $2068, LoadFileNewScanP, $4E90;{$ENDC}

function ReadMessageByNum (Conf: ConfHand; MsgNum: longint; var QScan: longint; var MsgHead: MsgHeaderRec; theProcs: ProcArray): charsHandle;
{Procedure 58}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ReadMessageByNumP, $4E90;{$ENDC}

function ReadMsgHeaderByNum (Conf: ConfHand; MsgNum: longint; var MsgHead: MsgHeaderRec; theProcs: ProcArray): boolean;
{Procedure 59}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ReadMsgHeaderByNumP, $4E90;{$ENDC}

function ReadIndexThreadInfo (Conf: ConfHand; var index: longint; var Thread: ThreadInfoRec; theProcs: ProcArray): boolean;
{Procedure 60}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ReadIndexThreadInfoP, $4E90;{$ENDC}

function ReadThreadInfo (Conf: ConfHand; ThreadID: integer; var Thread: ThreadInfoRec; theProcs: ProcArray): boolean;
{Procedure 61}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ReadThreadInfoP, $4E90;{$ENDC}

function SaveThreadInfo (Conf: ConfHand; Thread: ThreadInfoRec; theProcs: ProcArray): boolean;
{Procedure 62}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SaveThreadInfoP, $4E90;{$ENDC}

function NewThread (Conf: ConfHand; var Thread: ThreadInfoRec; theProcs: ProcArray): boolean;
{Procedure 63}
{$IFC UNDEFINED FPC}inline
$205F, $2068, NewThreadP, $4E90;{$ENDC}

function ReadNextMsg (Conf: ConfHand; ThreadID: integer; var MsgNum: longint; var QScan: longint; var MsgHead: MsgHeaderRec; theProcs: ProcArray): charsHandle;
{Procedure 64}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ReadNextMsgP, $4E90;{$ENDC}

function ReadNextMsgHead (Conf: ConfHand; ThreadID: integer; var MsgNum: longint; var MsgHead: MsgHeaderRec; theProcs: ProcArray): boolean;
{Procedure 65}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ReadNextMsgHeadP, $4E90;{$ENDC}

function ReadNextMsgTo (Conf: ConfHand; ToWho: longint; ThreadID: integer; var MsgNum: longint; var QScan: longint; var MsgHead: MsgHeaderRec; theProcs: ProcArray): charsHandle;
{Procedure 66}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ReadNextMsgToP, $4E90;{$ENDC}

function ReadNextMsgHeadTo (Conf: ConfHand; ToWho: longint; ThreadID: integer; var MsgNum: longint; var MsgHead: MsgHeaderRec; theProcs: ProcArray): boolean;
{Procedure 67}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ReadNextMsgHeadToP, $4E90;{$ENDC}

function ReadNextMsgFrom (Conf: ConfHand; FromWho: longint; ThreadID: integer; var MsgNum: longint; var QScan: longint; var MsgHead: MsgHeaderRec; theProcs: ProcArray): charsHandle;
{Procedure 68}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ReadNextMsgFromP, $4E90;{$ENDC}

function ReadNextMsgHeadFrom (Conf: ConfHand; FromWho: longint; ThreadID: integer; var MsgNum: longint; var MsgHead: MsgHeaderRec; theProcs: ProcArray): boolean;
{Procedure 69}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ReadNextMsgHeadFromP, $4E90;{$ENDC}

function LoadMsgQScan (Conf: ConfHand; UserNum: longint; ThreadID: integer; theProcs: ProcArray): longint;
{Procedure 70}
{$IFC UNDEFINED FPC}inline
$205F, $2068, LoadMsgQScanP, $4E90;{$ENDC}

function SaveMsgQScan (Conf: ConfHand; UserNum: longint; ThreadID: integer; QScan: longint; theProcs: ProcArray): boolean;
{Procedure 71}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SaveMsgQScanP, $4E90;{$ENDC}

function ReadNextNewMsg (Conf: ConfHand; ThreadID: integer; var MsgNum: longint; var QScan: longint; var MsgHead: MsgHeaderRec; theProcs: ProcArray): charsHandle;
{Procedure 72}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ReadNextNewMsgP, $4E90;{$ENDC}

function ReadNextNewMsgHead (Conf: ConfHand; ThreadID: integer; var MsgNum: longint; QScan: longint; var MsgHead: MsgHeaderRec; theProcs: ProcArray): boolean;
{Procedure 73}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ReadNextNewMsgHeadP, $4E90;{$ENDC}

function ReadNextNewMsgTo (Conf: ConfHand; ToWho: longint; ThreadID: integer; var MsgNum: longint; var QScan: longint; var MsgHead: MsgHeaderRec; theProcs: ProcArray): charsHandle;
{Procedure 74}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ReadNextNewMsgToP, $4E90;{$ENDC}

function ReadNextNewMsgHeadTo (Conf: ConfHand; ToWho: longint; ThreadID: integer; var MsgNum: longint; QScan: longint; var MsgHead: MsgHeaderRec; theProcs: ProcArray): boolean;
{Procedure 75}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ReadNextNewMsgHeadToP, $4E90;{$ENDC}

procedure AddToMultiMail (TheUser: longint; var MultiUsers: MultiMailUserHand; theProcs: ProcArray);
{Procedure 76}
{$IFC UNDEFINED FPC}inline
$205F, $2068, AddToMultiMailP, $4E90;{$ENDC}

procedure DisposeMultiMail (MultiUsers: MultiMailUserHand; theProcs: ProcArray);
{Procedure 77}
{$IFC UNDEFINED FPC}inline
$205F, $2068, DisposeMultiMailP, $4E90;{$ENDC}

function WriteMultiEMail (Conf: ConfHand; MultiUsers: MultiMailUserHand; TheMessage: charsHandle; var MsgHead: MsgHeaderRec; theProcs: ProcArray): boolean;
{Procedure 78}
{$IFC UNDEFINED FPC}inline
$205F, $2068, WriteMultiEMailP, $4E90;{$ENDC}

function ToggleDeleteMsg (Conf: ConfHand; MsgNum: longint; theProcs: ProcArray): boolean;
{Procedure 79}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ToggleDeleteMsgP, $4E90;{$ENDC}

procedure Purge1Msg (ThreadID: integer; Conf: ConfHand; theProcs: ProcArray);
{Procedure 80}
{$IFC UNDEFINED FPC}inline
$205F, $2068, Purge1MsgP, $4E90;{$ENDC}

procedure SaveFileNewScan (Trans: TransHand; UserNum: longint; NewScan: longint; theProcs: ProcArray);
{Procedure 81}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SaveFileNewScanP, $4E90;{$ENDC}

function HasNextNewMsg (Conf: ConfHand; ThreadID: integer; var MsgNum: longint; QScan: longint; theProcs: ProcArray): boolean;
{Procedure 82}
{$IFC UNDEFINED FPC}inline
$205F, $2068, HasNextNewMsgP, $4E90;{$ENDC}

function HasNextMsgTo (Conf: ConfHand; ToWho: longint; ThreadID: integer; var MsgNum: longint; theProcs: ProcArray): boolean;
{Procedure 83}
{$IFC UNDEFINED FPC}inline
$205F, $2068, HasNextMsgToP, $4E90;{$ENDC}

function HasNextNewMsgTo (Conf: ConfHand; ToWho: longint; ThreadID: integer; var MsgNum: longint; QScan: longint; theProcs: ProcArray): boolean;
{Procedure 84}
{$IFC UNDEFINED FPC}inline
$205F, $2068, HasNextNewMsgToP, $4E90;{$ENDC}

function HasNextMsgFrom (Conf: ConfHand; FromWho: longint; ThreadID: integer; var MsgNum: longint; theProcs: ProcArray): boolean;
{Procedure 85}
{$IFC UNDEFINED FPC}inline
$205F, $2068, HasNextMsgFromP, $4E90;{$ENDC}

function ReadNextMsgAfterDate (Conf: ConfHand; ThreadID: integer; var MsgNum: longint; WhatDate: longint; var QScan: longint; var MsgHead: MsgHeaderRec; theProcs: ProcArray): charsHandle;
{Procedure 86}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ReadNextMsgAfterDateP, $4E90;{$ENDC}

function ReadNextMsgHeadAfterDate (Conf: ConfHand; ThreadID: integer; var MsgNum: longint; WhatDate: longint; QScan: longint; var MsgHead: MsgHeaderRec; theProcs: ProcArray): boolean;
{Procedure 87}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ReadNextMsgHeadAfterDateP, $4E90;{$ENDC}

function ReadNextMsgToAfterDate (Conf: ConfHand; ToWho: longint; ThreadID: integer; var MsgNum: longint; WhatDate: longint; var QScan: longint; var MsgHead: MsgHeaderRec; theProcs: ProcArray): charsHandle;
{Procedure 88}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ReadNextMsgToAfterDateP, $4E90;{$ENDC}

function ReadNextMsgHeadToAfterDate (Conf: ConfHand; ToWho: longint; ThreadID: integer; var MsgNum: longint; WhatDate: longint; QScan: longint; var MsgHead: MsgHeaderRec; theProcs: ProcArray): boolean;
{Procedure 89}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ReadNextMsgHeadToAfterDateP, $4E90;{$ENDC}

procedure PurgeMsgsBeforeDate (TheDate: longint; Conf: ConfHand; theProcs: ProcArray);
{Procedure 90}
{$IFC UNDEFINED FPC}inline
$205F, $2068, PurgeMsgsBeforeDateP, $4E90;{$ENDC}

function ToggleNoPurgeMsg (Conf: ConfHand; MsgNum: longint; theProcs: ProcArray): boolean;
{Procedure 91}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ToggleNoPurgeMsgP, $4E90;{$ENDC}

procedure DeleteThread (Conf: ConfHand; ThreadID: integer; theProcs: ProcArray);
{Procedure 92}
{$IFC UNDEFINED FPC}inline
$205F, $2068, DeleteThreadP, $4E90;{$ENDC}

function LoadNextNewDesc (Trans: TransHand; ListMode: integer; var index: longint; NewScan: longint; var ReturnNewScan: longint; theProcs: ProcArray): DescHand;
{Procedure 93}
{$IFC UNDEFINED FPC}inline
$205F, $2068, LoadNextNewDescP, $4E90;{$ENDC}

procedure InputBGColorString (theString, accepted: string; length: integer; wrap: wraptype; autoentry, doSmartCaps, autoCap, filterit, CRBefore: boolean; replace: char; BackGroundColor: integer; theProcs: ProcArray);
{Procedure 94}
{$IFC UNDEFINED FPC}inline
$205F, $2068, InputBGColorStringP, $4E90;{$ENDC}

function GetFolderName (VRefNum: integer; DirID: longint; TheFolderName: StringPtr; theProcs: ProcArray): OSErr;
{Procedure 95}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetFolderNameP, $4E90;{$ENDC}

function GetParentDirID (VRefNum: integer; DirID: longint; var theParent: longint; theProcs: ProcArray): OSErr;
{Procedure 96}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetParentDirIDP, $4E90;{$ENDC}

function FindFolderInfo (VRefNum: integer; DirID: longint; var TheFolder: FolderInfoHand; theProcs: ProcArray): boolean;
{Procedure 97}
{$IFC UNDEFINED FPC}inline
$205F, $2068, FindFolderInfoP, $4E90;{$ENDC}

function FindFolderInfoByType (TheType: OSType; var TheFolder: FolderInfoHand; theProcs: ProcArray): boolean;
{Procedure 98}
{$IFC UNDEFINED FPC}inline
$205F, $2068, FindFolderInfoByTypeP, $4E90;{$ENDC}

procedure AddFolder (theDir: longint; VRefnum: integer; Thetype: OSType; showInGUI: boolean; IconRes: integer; theProcs: ProcArray);
{Procedure 99}
{$IFC UNDEFINED FPC}inline
$205F, $2068, AddFolderP, $4E90;{$ENDC}

procedure DeleteFolder (TheFolder: FolderInfoHand; theProcs: ProcArray);
{Procedure 100}
{$IFC UNDEFINED FPC}inline
$205F, $2068, DeleteFolderP, $4E90;{$ENDC}

function GetDrive (DriveName: StringPtr; var VRefNum: integer; UseNumOnly: boolean; theProcs: ProcArray): OSErr;
{Procedure 101}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetDriveP, $4E90;{$ENDC}

function ToggleNoPurgeThread (Conf: ConfHand; ThreadID: integer; theProcs: ProcArray): boolean;
{Procedure 102}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ToggleNoPurgeThreadP, $4E90;{$ENDC}

procedure PurgeOldThreads (TheDate: longint; Conf: ConfHand; theProcs: ProcArray);
{Procedure 103}
{$IFC UNDEFINED FPC}inline
$205F, $2068, PurgeOldThreadsP, $4E90;{$ENDC}

function HasNextDeletedMsgTo (Conf: ConfHand; ToWho: longint; ThreadID: integer; var MsgNum: longint; theProcs: ProcArray): boolean;
{Procedure 104}
{$IFC UNDEFINED FPC}inline
$205F, $2068, HasNextDeletedMsgToP, $4E90;{$ENDC}

function HasNextDeletedMsg (Conf: ConfHand; ThreadID: integer; var MsgNum: longint; theProcs: ProcArray): boolean;
{Procedure 105}
{$IFC UNDEFINED FPC}inline
$205F, $2068, HasNextDeletedMsgP, $4E90;{$ENDC}

function BuildMsgNumIndex (Conf: ConfHand; ThreadID: integer; var NumMsgs: longint; theProcs: ProcArray): MsgNumIndexHand;
{Procedure 106}
{$IFC UNDEFINED FPC}inline
$205F, $2068, BuildMsgNumIndexP, $4E90;{$ENDC}

function BuildMsgToNumIndex (Conf: ConfHand; ThreadID: integer; ToWho: longint; var NumMsgs: longint; theProcs: ProcArray): MsgNumIndexHand;
{Procedure 107}
{$IFC UNDEFINED FPC}inline
$205F, $2068, BuildMsgToNumIndexP, $4E90;{$ENDC}

function BuildMsgFromNumIndex (Conf: ConfHand; ThreadID: integer; FromWho: longint; var NumMsgs: longint; theProcs: ProcArray): MsgNumIndexHand;
{Procedure 108}
{$IFC UNDEFINED FPC}inline
$205F, $2068, BuildMsgFromNumIndexP, $4E90;{$ENDC}

function IndexThreadInfo (Conf: ConfHand; var NumThreads: integer; theProcs: ProcArray): ThreadIndexHand;
{Procedure 109}
{$IFC UNDEFINED FPC}inline
$205F, $2068, IndexThreadInfoP, $4E90;{$ENDC}

function BBSDialog (theDialog: DialogPtr; pEvent, pClose, pClobber: ProcPtr; OKonCR: Boolean; theProcs: ProcArray): Boolean;
{Procedure 110}
{$IFC UNDEFINED FPC}inline
$205F, $2068, BBSDialogP, $4E90;{$ENDC}

procedure BBSPrintHook (theWind: WindowPtr; PrintProc: ProcPtr; theProcs: ProcArray);
{Procedure 111}
{$IFC UNDEFINED FPC}inline
$205F, $2068, BBSPrintHookP, $4E90;{$ENDC}

procedure PrintIt (theChars: charsHandle; theProcs: ProcArray);
{Procedure 112}
{$IFC UNDEFINED FPC}inline
$205F, $2068, PrintItP, $4E90;{$ENDC}

procedure BBSRmveDlog (theDialog: DialogPtr; theProcs: ProcArray);
{Procedure 113}
{$IFC UNDEFINED FPC}inline
$205F, $2068, BBSRmveDlogP, $4E90;{$ENDC}

procedure QuasiModal (theWind: WindowPtr; setting: boolean; theProcs: ProcArray);
{procedure 114}
{$IFC UNDEFINED FPC}inline
$205F, $2068, QuasiModalP, $4E90;{$ENDC}

function TrapAvailable (tNumber: INTEGER; tType: TrapType; theProcs: ProcArray): BOOLEAN;
{procedure 115}
{$IFC UNDEFINED FPC}inline
$205F, $2068, TrapAvailableP, $4E90;{$ENDC}

procedure RemoveFileFromQue (which: integer; ProtoInfoHand: ProtoInfHand; theProcs: ProcArray);
{Procedure 116}
{$IFC UNDEFINED FPC}inline
$205F, $2068, RemoveFileFromQueP, $4E90;{$ENDC}

procedure SetDlgFont (FontNum, FontSize: integer; theProcs: ProcArray);
{Procedure 117}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SetDlgFontP, $4E90;{$ENDC}

procedure AlertUser (msg: string; theProcs: ProcArray);
{procedure 118}
{$IFC UNDEFINED FPC}inline
$205F, $2068, AlertUserP, $4E90;{$ENDC}

procedure AddToDirQue (TheDir: DirLocInfoPtr; theProcs: ProcArray);
{Procedure 119}
{$IFC UNDEFINED FPC}inline
$205F, $2068, AddToDirQueP, $4E90;{$ENDC}

procedure RemoveFromDirQue (TheDir: DirLocInfoPtr; theProcs: ProcArray);
{Procedure 120}
{$IFC UNDEFINED FPC}inline
$205F, $2068, RemoveFromDirQueP, $4E90;{$ENDC}

procedure EnterTransfer (Uploading, userBatch: boolean; ProtocolID, SubProtocolID: integer; theProcs: ProcArray);
{Procedure 121}
{$IFC UNDEFINED FPC}inline
$205F, $2068, EnterTransferP, $4E90;{$ENDC}

function FindUserByRealName (someString: string; var aUser: UserRec; theProcs: ProcArray): boolean;
{Procedure 122}
{$IFC UNDEFINED FPC}inline
$205F, $2068, FindUserByRealNameP, $4E90;{$ENDC}

procedure StartPrint (theProcs: ProcArray);
{Procedure 123}
{$IFC UNDEFINED FPC}inline
$205F, $2068, StartPrintP, $4E90;{$ENDC}

procedure PathNameFromDirID (DirID: longint; vRefNum: integer; thePath: StringPtr; theProcs: ProcArray);
{procedure 124}
{$IFC UNDEFINED FPC}inline
$205F, $2068, PathNameFromDirIDP, $4E90;{$ENDC}

procedure ClearPrompt (theProcs: ProcArray);
{Procedure 125}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ClearPromptP, $4E90;{$ENDC}

procedure InputPhoneNumber (theString: string; CRBefore: boolean; replace: char; theProcs: ProcArray);
{Procedure 126}
{$IFC UNDEFINED FPC}inline
$205F, $2068, InputPhoneNumberP, $4E90;{$ENDC}

function FindUserByNum (userNum: longint; var aUser: UserRec; theProcs: ProcArray): boolean;
{Procedure 127}
{$IFC UNDEFINED FPC}inline
$205F, $2068, FindUserByNumP, $4E90;{$ENDC}

function FindUserOnline (userNum: longint; var thePos: integer; theProcs: ProcArray): boolean;
{Procedure 128}
{$IFC UNDEFINED FPC}inline
$205F, $2068, FindUserOnlineP, $4E90;{$ENDC}

function LoadTrans (VRefNum: integer; theDir: longint; var Trans: TransHand; theProcs: ProcArray): boolean;
{Procedure 129}
{$IFC UNDEFINED FPC}inline
$205F, $2068, LoadTransP, $4E90;{$ENDC}

function LoadNextDescByKeyword (Trans: TransHand; ListMode: integer; var index: longint; Keyword: string; theProcs: ProcArray): DescHand;
{Procedure 130}
{$IFC UNDEFINED FPC}inline
$205F, $2068, LoadNextDescByKeywordP, $4E90;{$ENDC}

function SelectDirectory (displayString: string; var theDir: DirLocInfoRec; Reposition, DisableUsed, DisallowLocked: boolean; theProcs: ProcArray): boolean;
{Procedure 131}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SelectDirectoryP, $4E90;{$ENDC}

function GetFileSize (theName: string; vRefNum: integer; DirID: longint; var theSize: longint; theProcs: ProcArray): OSErr;
{Procedure 132}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetFileSizeP, $4E90;{$ENDC}

function SaveDescByFileName (Trans: TransHand; FileName: string; var Description: DescRec; DescText: charsPtr; DescSize: longint; JustUpdateInfo: boolean; theProcs: ProcArray): boolean;
{Procedure 133}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SaveDescByFileNameP, $4E90;{$ENDC}

function LoadNextDesc (Trans: TransHand; ListMode: integer; var index: longint; theProcs: ProcArray): DescHand;
{Procedure 134}
{$IFC UNDEFINED FPC}inline
$205F, $2068, LoadNextDescP, $4E90;{$ENDC}

function SaveDescByIndex (Trans: TransHand; ListMode: integer; index: longint; var Description: DescRec; DescText: charsPtr; DescSize: longint; JustUpdateInfo: boolean; theProcs: ProcArray): boolean;
{Procedure 135}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SaveDescByIndexP, $4E90;{$ENDC}

function RemoveDescByIndex (Trans: TransHand; ListMode: integer; index: longint; theProcs: ProcArray): boolean;
{Procedure 136}
{$IFC UNDEFINED FPC}inline
$205F, $2068, RemoveDescByIndexP, $4E90;{$ENDC}

function LoadNextDescAfterDate (Trans: TransHand; ListMode: integer; var index: longint; theDate: longint; theProcs: ProcArray): DescHand;
{Procedure 137}
{$IFC UNDEFINED FPC}inline
$205F, $2068, LoadNextDescAfterDateP, $4E90;{$ENDC}

function LoadNextDescByUploader (Trans: TransHand; ListMode: integer; var index: longint; uploader: longint; theProcs: ProcArray): DescHand;
{Procedure 138}
{$IFC UNDEFINED FPC}inline
$205F, $2068, LoadNextDescByUploaderP, $4E90;{$ENDC}

function LoadNextDescByFileMask (Trans: TransHand; ListMode: integer; var index: longint; FileMask: string; ExactMatchOnly: boolean; theProcs: ProcArray): DescHand;
{Procedure 139}
{$IFC UNDEFINED FPC}inline
$205F, $2068, LoadNextDescByFileMaskP, $4E90;{$ENDC}

function LoadNextDescByDescMask (Trans: TransHand; ListMode: integer; var index: longint; DescMask: string; theProcs: ProcArray): DescHand;
{Procedure 140}
{$IFC UNDEFINED FPC}inline
$205F, $2068, LoadNextDescByDescMaskP, $4E90;{$ENDC}

function SaveNewDesc (Trans: TransHand; var Description: DescRec; theDescText: charsPtr; DescSize: longint; theProcs: ProcArray): boolean;
{Procedure 141}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SaveNewDescP, $4E90;{$ENDC}

procedure pushPrompt (theProcs: ProcArray);
{Procedure 142}
{$IFC UNDEFINED FPC}inline
$205F, $2068, pushPromptP, $4E90;{$ENDC}

procedure popPrompt (theProcs: ProcArray);
{Procedure 143}
{$IFC UNDEFINED FPC}inline
$205F, $2068, popPromptP, $4E90;{$ENDC}

procedure pushAction (theProcs: ProcArray);
{Procedure 144}
{$IFC UNDEFINED FPC}inline
$205F, $2068, pushActionP, $4E90;{$ENDC}

procedure popAction (theProcs: ProcArray);
{Procedure 145}
{$IFC UNDEFINED FPC}inline
$205F, $2068, popActionP, $4E90;{$ENDC}

procedure pushModule (theProcs: ProcArray);
{Procedure 146}
{$IFC UNDEFINED FPC}inline
$205F, $2068, pushModuleP, $4E90;{$ENDC}

procedure popModule (theProcs: ProcArray);
{Procedure 147}
{$IFC UNDEFINED FPC}inline
$205F, $2068, popModuleP, $4E90;{$ENDC}

procedure SetPromptType (theType: integer; theProcs: ProcArray);
{Procedure 148}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SetPromptTypeP, $4E90;{$ENDC}

procedure LockModule (theProcs: ProcArray);
{Procedure 149}
{$IFC UNDEFINED FPC}inline
$205F, $2068, LockModuleP, $4E90;{$ENDC}

function BackUpSpace (it: string; theProcs: ProcArray): integer;
{Procedure 150}
{$IFC UNDEFINED FPC}inline
$205F, $2068, BackUpSpaceP, $4E90;{$ENDC}

procedure ResumePrompt (theProcs: ProcArray);
{Procedure 151}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ResumePromptP, $4E90;{$ENDC}

function TextSearch (ToFind: string; Data: charsPtr; DataSize: longint; var Offset: longint; MatchCase: boolean; theProcs: ProcArray): boolean;
{Procedure 152}
{$IFC UNDEFINED FPC}inline
$205F, $2068, TextSearchP, $4E90;{$ENDC}

function GetProtos (Uploading: boolean; Batch: boolean; var count: integer; theProcs: ProcArray): ProtoIndexHand;
{Procedure 153}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetProtosP, $4E90;{$ENDC}

procedure SendToUser (TheChars: charsPtr; theLength, WhichUserPos: integer; theProcs: ProcArray);
{Procedure 154}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SendToUserP, $4E90;{$ENDC}

procedure SendStringToUser (Msg: string; WhichUserPos: integer; theProcs: ProcArray);
{Procedure 155}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SendStringToUserP, $4E90;{$ENDC}

function age (Born: longint; theProcs: ProcArray): byte;
{Procedure 156}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ageP, $4E90;{$ENDC}

function DuplicateFile (SourceFileName: string; SourceVRefNum: integer; SourceDirID: longint; DestFileName: string; DestVRefNum: integer; DestDirID: longint; theProcs: ProcArray): OSErr;
{Procedure 157}
{$IFC UNDEFINED FPC}inline
$205F, $2068, DuplicateFileP, $4E90;{$ENDC}

procedure InstallScheduledEvent (DoWhen: MyTimeRec; refCon: univ longint; DoWhat: ProcPtr; theProcs: ProcArray);
{procedure 158}
{$IFC UNDEFINED FPC}inline
$205F, $2068, InstallScheduledEventP, $4E90;{$ENDC}

procedure PathNameFromWD (vRefnum: integer; thePath: StringPtr; theProcs: ProcArray);
{procedure 159}
{$IFC UNDEFINED FPC}inline
$205F, $2068, PathNameFromWDP, $4E90;{$ENDC}

procedure CrunchDesc (Trans: TransHand; theProcs: ProcArray);
{procedure 160}
{$IFC UNDEFINED FPC}inline
$205F, $2068, CrunchDescP, $4E90;{$ENDC}

function SetIndString (theID, index: Integer; newStr: string; theProcs: ProcArray): OSErr;
{procedure 161}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SetIndStringP, $4E90;{$ENDC}

function GetKeyRes (theID, index: Integer; theKeyword: StringPtr; theProcs: ProcArray): OSErr;
{procedure 162}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetKeyResP, $4E90;{$ENDC}

function SetKeyRes (theID, index: Integer; theKeyword: string; theProcs: ProcArray): OSErr;
{procedure 163}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SetKeyResP, $4E90;{$ENDC}

function GetMTypeRes (theID, index: Integer; var ModuleType: OSType; theProcs: ProcArray): OSErr;
{procedure 164}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetMTypeResP, $4E90;{$ENDC}

function SetMTypeRes (theID, index: Integer; ModuleType: OSType; theProcs: ProcArray): OSErr;
{procedure 165}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SetMTypeResP, $4E90;{$ENDC}

function GetGUIAlias (theID, index: Integer; var GUIid: integer; theProcs: ProcArray): OSErr;
{procedure 166}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetGUIAliasP, $4E90;{$ENDC}

function SetGUIAlias (theID, index: Integer; GUIid: integer; theProcs: ProcArray): OSErr;
{procedure 167}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SetGUIAliasP, $4E90;{$ENDC}

function GetGUIResource (GUIResType: OSType; GUIidAlias: integer; GUIAliasIndex: integer; theProcs: ProcArray): handle;
{procedure 168}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetGUIResourceP, $4E90;{$ENDC}

{procedure unused1;}
{procedure 169}
{inline}
{$205F, $2068, unused1P, $4E90;}

{procedure unused2;}
{procedure 170}
{inline}
{$205F, $2068, unused2P, $4E90;}

{procedure unused3;}
{procedure 171}
{inline}
{$205F, $2068, unused3P, $4E90;}

{procedure unused4;}
{procedure 172}
{inline}
{$205F, $2068, unused4P, $4E90;}

{procedure unused5;}
{procedure 173}
{inline}
{$205F, $2068, unused5P, $4E90;}

{procedure unused6;}
{procedure 174}
{inline}
{$205F, $2068, unused6P, $4E90;}

{procedure unused7;}
{procedure 175}
{inline}
{$205F, $2068, unused7P, $4E90;}

function GetTotalResIndex (TheResType: ResType; theID: Integer; theProcs: ProcArray): Integer;
{procedure 176}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetTotalResIndexP, $4E90;{$ENDC}

procedure NotifyUser (WhatUser: longint; AboutWhat: string; theProcs: ProcArray);
{procedure 177}
{$IFC UNDEFINED FPC}inline
$205F, $2068, NotifyUserP, $4E90;{$ENDC}

procedure Save1MsgHead (Conf: ConfHand; MsgHead: MsgHeaderRec; MsgNum: longint; theProcs: ProcArray);
{procedure 178}
{$IFC UNDEFINED FPC}inline
$205F, $2068, Save1MsgHeadP, $4E90;{$ENDC}

procedure BetterAlertUser (msg: string; theProcs: ProcArray);
{procedure 179}
{$IFC UNDEFINED FPC}inline
$205F, $2068, BetterAlertUserP, $4E90;{$ENDC}

procedure InstallCompletion (pb: HParmBlkPtr; CompletionProc: ProcPtr; theProcs: ProcArray);
{procedure 180}
{$IFC UNDEFINED FPC}inline
$205F, $2068, InstallCompletionP, $4E90;{$ENDC}

procedure SendToModule (WhatKind: OSType; Data, DataSizeOrRefCon: univ longint; ModuleType: OSType; theProcs: ProcArray);
{procedure 181}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SendToModuleP, $4E90;{$ENDC}

procedure BroadcastToAll (TheChars: charsPtr; theLength, ExcludeUserPos: integer; theProcs: ProcArray);
{procedure 182}
{$IFC UNDEFINED FPC}inline
$205F, $2068, BroadcastToAllP, $4E90;{$ENDC}

procedure BroadcastStringToAll (Msg: string; ExcludeUserPos: integer; theProcs: ProcArray);
{procedure 183}
{$IFC UNDEFINED FPC}inline
$205F, $2068, BroadcastStringToAllP, $4E90;{$ENDC}

procedure pushMode (theProcs: ProcArray);
{procedure 184}
{$IFC UNDEFINED FPC}inline
$205F, $2068, pushModeP, $4E90;{$ENDC}

procedure popMode (theProcs: ProcArray);
{procedure 185}
{$IFC UNDEFINED FPC}inline
$205F, $2068, popModeP, $4E90;{$ENDC}

function RemoveCompletion (pb: HParmBlkPtr; CallProc, CallProcIfFinished: boolean; theProcs: ProcArray): boolean;
{procedure 186}
{$IFC UNDEFINED FPC}inline
$205F, $2068, RemoveCompletionP, $4E90;{$ENDC}

function RemoveCompletionFromAll (pb: HParmBlkPtr; CallProc, CallProcIfFinished: boolean; theProcs: ProcArray): boolean;
{procedure 187}
{$IFC UNDEFINED FPC}inline
$205F, $2068, RemoveCompletionFromAllP, $4E90;{$ENDC}

function NewTerminal (ThePort: PortDataHand; HasWindow, WindowOnTop, UserTerm: boolean; theProcs: ProcArray): boolean;
{procedure 188}
{$IFC UNDEFINED FPC}inline
$205F, $2068, NewTerminalP, $4E90;{$ENDC}

procedure EndTerminal (WhichTerm: TerminalHand; HoldConnection: boolean; theProcs: ProcArray);
{procedure 189}
{$IFC UNDEFINED FPC}inline
$205F, $2068, EndTerminalP, $4E90;{$ENDC}

procedure SendPtrToNeighbor (Data: Ptr; Size: integer; DataType: OSType; TheLink: integer; theProcs: ProcArray);
{procedure 190}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SendPtrToNeighborP, $4E90;{$ENDC}

procedure SendPtrToHost (Data: Ptr; Size: integer; DataType: OSType; Destination: SysAddressPtr; theProcs: ProcArray);
{procedure 191}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SendPtrToHostP, $4E90;{$ENDC}

procedure RouteNetHandle (TheData: handle; Header: PANPRec; ReCalcCRCs: boolean; theProcs: ProcArray);
{procedure 192}
{$IFC UNDEFINED FPC}inline
$205F, $2068, RouteNetHandleP, $4E90;{$ENDC}

procedure RouteNetPtr (TheData: Ptr; Size: longint; Header: PANPRec; ReCalcCRCs: boolean; theProcs: ProcArray);
{procedure 193}
{$IFC UNDEFINED FPC}inline
$205F, $2068, RouteNetPtrP, $4E90;{$ENDC}

procedure SendJustHeader (DataType: OSType; theProcs: ProcArray);
{procedure 194}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SendJustHeaderP, $4E90;{$ENDC}

function IsValidFolder (VRefNum: integer; DirID: longint; theProcs: ProcArray): boolean;
{procedure 195}
{$IFC UNDEFINED FPC}inline
$205F, $2068, IsValidFolderP, $4E90;{$ENDC}

procedure MakeTimeString (theTime: longint; UseThree: boolean; theString: StringPtr; theProcs: ProcArray);
{procedure 196}
{$IFC UNDEFINED FPC}inline
$205F, $2068, MakeTimeStringP, $4E90;{$ENDC}

procedure SetCtl (theDialog: DialogPtr; which: integer; on: boolean; theProcs: ProcArray);
{procedure 197}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SetCtlP, $4E90;{$ENDC}

function GetCtl (theDialog: DialogPtr; which: integer; theProcs: ProcArray): boolean;
{procedure 198}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetCtlP, $4E90;{$ENDC}

procedure SetCtlVal (theDialog: DialogPtr; which, value: integer; theProcs: ProcArray);
{procedure 199}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SetCtlValP, $4E90;{$ENDC}

function GetCtlVal (theDialog: DialogPtr; which: integer; theProcs: ProcArray): integer;
{procedure 200}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetCtlValP, $4E90;{$ENDC}

procedure SetEBVal (theDialog: dialogPtr; which: integer; value: longint; theProcs: ProcArray);
{procedure 201}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SetEBValP, $4E90;{$ENDC}

function GetEBVal (theDialog: dialogPtr; which: integer; theProcs: ProcArray): longint;
{procedure 202}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetEBValP, $4E90;{$ENDC}

procedure SetEB (theDialog: DialogPtr; which: integer; s: string; theProcs: ProcArray);
{procedure 203}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SetEBP, $4E90;{$ENDC}

procedure GetEB (theDialog: dialogPtr; which: integer; theText: StringPtr; theProcs: ProcArray);
{procedure 204}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetEBP, $4E90;{$ENDC}

function GetSecurity (SecLev: integer; theProcs: ProcArray): SecLevHand;
{procedure 205}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetSecurityP, $4E90;{$ENDC}

procedure DeleteResIndexEntry (TheResType: ResType; theID, index: Integer; theProcs: ProcArray);
{procedure 206}
{$IFC UNDEFINED FPC}inline
$205F, $2068, DeleteResIndexEntryP, $4E90;{$ENDC}

function ReadNextNotice (ToWhatUser: longint; var index: longint; TheNotice: StringPtr; theProcs: ProcArray): boolean;
{procedure 207}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ReadNextNoticeP, $4E90;{$ENDC}

procedure BroadcastLocalIMC (WhatKind: OSType; Data, DataSizeOrRefCon: univ longint; theProcs: ProcArray);
{procedure 208}
{$IFC UNDEFINED FPC}inline
$205F, $2068, BroadcastLocalIMCP, $4E90;{$ENDC}

procedure SendToModuleByID (WhatKind: OSType; Data, DataSizeOrRefCon: univ longint; TheID: integer; theProcs: ProcArray);
{procedure 209}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SendToModuleByIDP, $4E90;{$ENDC}

procedure SaveANSI (theProcs: ProcArray);
{procedure 210}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SaveANSIP, $4E90;{$ENDC}

procedure RestoreANSI (theProcs: ProcArray);
{procedure 211}
{$IFC UNDEFINED FPC}inline
$205F, $2068, RestoreANSIP, $4E90;{$ENDC}

function GetCurrentANSI (theProcs: ProcArray): ANSIChar;
{procedure 212}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetCurrentANSIP, $4E90;{$ENDC}

procedure ANSIToString (theANSI: ANSIChar; ANSIString: StringPtr; theProcs: ProcArray);
{procedure 213}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ANSIToStringP, $4E90;{$ENDC}

procedure ANSIDifToString (CurrentANSI, newANSI: ANSIChar; ANSIString: StringPtr; theProcs: ProcArray);
{procedure 214}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ANSIDifToStringP, $4E90;{$ENDC}

function FixColor (StartColor: ANSIChar; theString: string; theProcs: ProcArray): ANSIChar;
{procedure 215}
{$IFC UNDEFINED FPC}inline
$205F, $2068, FixColorP, $4E90;{$ENDC}

function ANSIStringToChar (theString: string; theProcs: ProcArray): ANSIChar;
{procedure 216}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ANSIStringToCharP, $4E90;{$ENDC}

function GetDefaultANSI (theProcs: ProcArray): ANSIChar;
{procedure 217}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetDefaultANSIP, $4E90;{$ENDC}

procedure SetANSIToDefault (theProcs: ProcArray);
{procedure 218}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SetANSIToDefaultP, $4E90;{$ENDC}

function GetDirID (Foldername: string; VRefNum: integer; ParentDirID: longint; var TheDirID: longint; theProcs: ProcArray): OsErr;
{procedure 219}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetDirIDP, $4E90;{$ENDC}

procedure FinishPrint (theProcs: ProcArray);
{Procedure 220}
{$IFC UNDEFINED FPC}inline
$205F, $2068, FinishPrintP, $4E90;{$ENDC}

function FileExists (whatFile: string; VRefNum: integer; ParentDirID: longint; theProcs: ProcArray): boolean;
{procedure 221}
{$IFC UNDEFINED FPC}inline
$205F, $2068, FileExistsP, $4E90;{$ENDC}

function ReadNextMsgByContents (SearchText: string; Conf: ConfHand; ThreadID: integer; var MsgNum: longint; var QScan: longint; var MsgHead: MsgHeaderRec; theProcs: ProcArray): charsHandle;
{Procedure 222}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ReadNextMsgByContentsP, $4E90;{$ENDC}

function ReadNextMsgHeadByContents (SearchText: string; Conf: ConfHand; ToWho: longint; ThreadID: integer; var MsgNum: longint; QScan: longint; var MsgHead: MsgHeaderRec; theProcs: ProcArray): boolean;
{Procedure 223}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ReadNextMsgHeadByContentsP, $4E90;{$ENDC}

procedure FlushFile (theRefNum: integer; theProcs: ProcArray);
{Procedure 224}
{$IFC UNDEFINED FPC}inline
$205F, $2068, FlushFileP, $4E90;{$ENDC}

procedure CloseFile (theRefNum: integer; theProcs: ProcArray);
{Procedure 225}
{$IFC UNDEFINED FPC}inline
$205F, $2068, CloseFileP, $4E90;{$ENDC}

function ReadNextMsgByTitle (TitleMask: string; exactMatch: boolean; Conf: ConfHand; ThreadID: integer; var MsgNum: longint; var QScan: longint; var MsgHead: MsgHeaderRec; theProcs: ProcArray): charsHandle;
{Procedure 226}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ReadNextMsgByTitleP, $4E90;{$ENDC}

function ReadNextMsgHeadByTitle (TitleMask: string; exactMatch: boolean; Conf: ConfHand; ThreadID: integer; var MsgNum: longint; QScan: longint; var MsgHead: MsgHeaderRec; theProcs: ProcArray): boolean;
{Procedure 227}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ReadNextMsgHeadByTitleP, $4E90;{$ENDC}

function IsBefore (IsThisOne, BeforeThisOne: string; theProcs: ProcArray): boolean;
{Procedure 228}
{$IFC UNDEFINED FPC}inline
$205F, $2068, IsBeforeP, $4E90;{$ENDC}

function HasCarrier (theProcs: ProcArray): boolean;
{Procedure 229}
{$IFC UNDEFINED FPC}inline
$205F, $2068, HasCarrierP, $4E90;{$ENDC}

procedure SetItemHilite (theDialog: dialogPtr; whichItem: integer; on: boolean; theProcs: ProcArray);
{Procedure 230}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SetItemHiliteP, $4E90;{$ENDC}

function GetItemHilite (theDialog: dialogPtr; whichItem: integer; theProcs: ProcArray): boolean;
{Procedure 231}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetItemHiliteP, $4E90;{$ENDC}

procedure GiveCredits (NumCredits, TheUserNum: longint; theProcs: ProcArray);
{Procedure 232}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GiveCreditsP, $4E90;{$ENDC}

procedure DeleteFile (FileName: string; VRefNum: integer; DirID: longint; theProcs: ProcArray);
{Procedure 233}
{$IFC UNDEFINED FPC}inline
$205F, $2068, DeleteFileP, $4E90;{$ENDC}

procedure SetEBExtendedVal (theDialog: dialogPtr; which: integer; value: extended; theProcs: ProcArray);
{Procedure 234}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SetEBExtendedValP, $4E90;{$ENDC}

procedure GetEBExtendedVal (theDialog: dialogPtr; which: integer; var theVal: extended; theProcs: ProcArray);
{Procedure 235}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetEBExtendedValP, $4E90;{$ENDC}

procedure SwitchToEntry (x: integer; theProcs: ProcArray);
{Procedure 236}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SwitchToEntryP, $4E90;{$ENDC}

procedure CSwitchToEntry (x: integer; theProcs: ProcArray);
{Procedure 237}
{$IFC UNDEFINED FPC}inline
$205F, $2068, CSwitchToEntryP, $4E90;{$ENDC}

function CFindUserOnline (userNum: longint; var thePos: integer; theProcs: ProcArray): boolean;
{Procedure 238}
{$IFC UNDEFINED FPC}inline
$205F, $2068, CFindUserOnlineP, $4E90;{$ENDC}

procedure CSendToUser (TheChars: charsPtr; theLength: integer; WhichUserPos: integer; theProcs: ProcArray);
{Procedure 239}
{$IFC UNDEFINED FPC}inline
$205F, $2068, CSendToUserP, $4E90;{$ENDC}

procedure CSendStringToUser (Msg: string; WhichUserPos: integer; theProcs: ProcArray);
{Procedure 240}
{$IFC UNDEFINED FPC}inline
$205F, $2068, CSendStringToUserP, $4E90;{$ENDC}

procedure CBroadcastToAll (TheChars: charsPtr; theLength: integer; ExcludeUserPos: integer; theProcs: ProcArray);
{Procedure 241}
{$IFC UNDEFINED FPC}inline
$205F, $2068, CBroadcastToAllP, $4E90;{$ENDC}

procedure CBroadcastStringToAll (Msg: string; ExcludeUserPos: integer; theProcs: ProcArray);
{Procedure 242}
{$IFC UNDEFINED FPC}inline
$205F, $2068, CBroadcastStringToAllP, $4E90;{$ENDC}

function NewSerialTerminal (ThePort: PortDataHand; HasWindow, WindowOnTop, UserTerm: boolean; theProcs: ProcArray): boolean;
{Procedure 243}
{$IFC UNDEFINED FPC}inline
$205F, $2068, NewSerialTerminalP, $4E90;{$ENDC}

function NewTCPTerminal (IPAddress: string; socket: integer; HasWindow, WindowOnTop, UserTerm: boolean; theProcs: ProcArray): boolean;
{Procedure 244}
{$IFC UNDEFINED FPC}inline
$205F, $2068, NewTCPTerminalP, $4E90;{$ENDC}

function NewADSPTerminal (Zone, aType, aObject: string; HasWindow, WindowOnTop, UserTerm: boolean; theProcs: ProcArray): boolean;
{Procedure 245}
{$IFC UNDEFINED FPC}inline
$205F, $2068, NewADSPTerminalP, $4E90;{$ENDC}

function AllocateUser (thePort: PortRouting; isLocal: boolean; connectString: string; theProcs: ProcArray): UserInfoHand;
{Procedure 246}
{$IFC UNDEFINED FPC}inline
$205F, $2068, AllocateUserP, $4E90;{$ENDC}

function WordWrap (Raw: charsPtr; BufSize: longint; wide: byte; theProcs: ProcArray): charsPtr;
{Procedure 247}
{$IFC UNDEFINED FPC}inline
$205F, $2068, WordWrapP, $4E90;{$ENDC}

function DoAddLFs (TheText: charsHandle; HowMuch: longint; theProcs: ProcArray): charsHandle;
{Procedure 248}
{$IFC UNDEFINED FPC}inline
$205F, $2068, DoAddLFsP, $4E90;{$ENDC}

function DoStripLFs (TheText: charsHandle; HowMuch: longint; theProcs: ProcArray): charsHandle;
{Procedure 249}
{$IFC UNDEFINED FPC}inline
$205F, $2068, DoStripLFsP, $4E90;{$ENDC}

function OpenFile (fileName: string; vRefNum: integer; DirID: longint; var refNum: integer; theProcs: ProcArray): OSErr;
{Procedure 250}
{$IFC UNDEFINED FPC}inline
$205F, $2068, OpenFileP, $4E90;{$ENDC}

function OpenFileRF (fileName: string; vRefNum: integer; DirID: longint; var refNum: integer; theProcs: ProcArray): OSErr;
{Procedure 251}
{$IFC UNDEFINED FPC}inline
$205F, $2068, OpenFileRFP, $4E90;{$ENDC}

procedure GetPos (var v: integer; var h: integer; theProcs: ProcArray);
{Procedure 252}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetPosP, $4E90;{$ENDC}

const
IsMacBinaryP = $0050;
TransferDoneP = $0054;
SetUpMacBinaryHeaderP = $0058;
GetMBFileNameP = $005C;
GetMBFileTypeP = $0060;
GetMBCreatorP = $0064;
GetMBDataLengthP = $0068;
GetMBResLengthP = $006C;
UpdateTransDlgP = $0070;
LogTransferP = $0074;
LockProtocolP = $0078;
UnLockProtocolP = $007C;
IncFileP = $0080;
OpenSendTFileP = $0084;
WriteToTFileP = $0088;
ReadFromTFileP = $008C;
CloseTFileP = $0090;
FixTypeP = $0094;
AllocTFileBufP = $0098;
DisposTFileBufP = $009C;
ByteToHEXP = $00A0;
LongintToHEXP = $00A4;
IntegerToHEXP = $00A8;

{Some are already declared above}

function IsMacBinary (MyHeader: MacBinaryHeaderPtr; theProcs: ProcArray): boolean;
{Procedure 20}
{$IFC UNDEFINED FPC}inline
$205F, $2068, IsMacBinaryP, $4E90;{$ENDC}

procedure TransferDone (theProcs: ProcArray);
{procedure 21}
{$IFC UNDEFINED FPC}inline
$205F, $2068, TransferDoneP, $4E90;{$ENDC}

function SetUpMacBinaryHeader (theName: string; Creator, theType: OSType; DataLength, ResLength, Created, Modified: longint; theProcs: ProcArray): MacBinaryHeader;
{procedure 22}
{$IFC UNDEFINED FPC}inline
$205F, $2068, SetUpMacBinaryHeaderP, $4E90;{$ENDC}

procedure GetMBFileName (TheHeader: MacBinaryHeader; theName: StringPtr; theProcs: ProcArray);
{procedure 23}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetMBFileNameP, $4E90;{$ENDC}

function GetMBFileType (TheHeader: MacBinaryHeader; theProcs: ProcArray): OSType;
{procedure 24}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetMBFileTypeP, $4E90;{$ENDC}

function GetMBCreator (TheHeader: MacBinaryHeader; theProcs: ProcArray): OSType;
{procedure 25}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetMBCreatorP, $4E90;{$ENDC}

function GetMBDataLength (MyHeader: MacBinaryHeader; theProcs: ProcArray): longint;
{procedure 26}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetMBDataLengthP, $4E90;{$ENDC}

function GetMBResLength (MyHeader: MacBinaryHeader; theProcs: ProcArray): longint;
{procedure 27}
{$IFC UNDEFINED FPC}inline
$205F, $2068, GetMBResLengthP, $4E90;{$ENDC}

procedure UpdateTransDlg (MyProtoInfo: ProtoInfPtr; theProcs: ProcArray);
{Procedure 28}
{$IFC UNDEFINED FPC}inline
$205F, $2068, UpdateTransDlgP, $4E90;{$ENDC}

procedure LogTransfer (upload, success: boolean; MyProtoInfo: ProtoInfPtr; theProcs: ProcArray);
{Procedure 29}
{$IFC UNDEFINED FPC}inline
$205F, $2068, LogTransferP, $4E90;{$ENDC}

procedure LockProtocol (theProcs: ProcArray);
{procedure 30}
{$IFC UNDEFINED FPC}inline
$205F, $2068, LockProtocolP, $4E90;{$ENDC}

procedure UnLockProtocol (theProcs: ProcArray);
{procedure 31}
{$IFC UNDEFINED FPC}inline
$205F, $2068, UnLockProtocolP, $4E90;{$ENDC}

procedure IncFile (MyProtoInfo: ProtoInfPtr; theProcs: ProcArray);
{procedure 32}
{$IFC UNDEFINED FPC}inline
$205F, $2068, IncFileP, $4E90;{$ENDC}

procedure OpenSendTFile (MyProtoInfo: ProtoInfPtr; theProcs: ProcArray);
{procedure 33}
{$IFC UNDEFINED FPC}inline
$205F, $2068, OpenSendTFileP, $4E90;{$ENDC}

function WriteToTFile (MyInterface: ProtoInterfacePtr; MyProtoInfo: ProtoInfPtr; var resume: boolean; theProcs: ProcArray): boolean;
{procedure 34}
{$IFC UNDEFINED FPC}inline
$205F, $2068, WriteToTFileP, $4E90;{$ENDC}

function ReadFromTFile (MyProtoInfo: ProtoInfPtr; theProcs: ProcArray): boolean;
{procedure 35}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ReadFromTFileP, $4E90;{$ENDC}

procedure CloseTFile (MyProtoInfo: ProtoInfPtr; theProcs: ProcArray);
{procedure 36}
{$IFC UNDEFINED FPC}inline
$205F, $2068, CloseTFileP, $4E90;{$ENDC}

procedure FixType (MyProtoInfo: ProtoInfPtr; theProcs: ProcArray);
{procedure 37}
{$IFC UNDEFINED FPC}inline
$205F, $2068, FixTypeP, $4E90;{$ENDC}

function AllocTFileBuf (MyProtoInfo: ProtoInfPtr; theProcs: ProcArray): boolean;
{procedure 38}
{$IFC UNDEFINED FPC}inline
$205F, $2068, AllocTFileBufP, $4E90;{$ENDC}

procedure DisposTFileBuf (MyProtoInfo: ProtoInfPtr; theProcs: ProcArray);
{procedure 39}
{$IFC UNDEFINED FPC}inline
$205F, $2068, DisposTFileBufP, $4E90;{$ENDC}

procedure ByteToHEX (b: byte; theString: StringPtr; theProcs: ProcArray);
{procedure 40}
{$IFC UNDEFINED FPC}inline
$205F, $2068, ByteToHEXP, $4E90;{$ENDC}

procedure LongintToHEX (b: longint; theString: StringPtr; theProcs: ProcArray);
{procedure 41}
{$IFC UNDEFINED FPC}inline
$205F, $2068, LongintToHEXP, $4E90;{$ENDC}

procedure IntegerToHEX (i: integer; theString: StringPtr; theProcs: ProcArray);
{procedure 42}
{$IFC UNDEFINED FPC}inline
$205F, $2068, IntegerToHEXP, $4E90;{$ENDC}

implementation
end.
