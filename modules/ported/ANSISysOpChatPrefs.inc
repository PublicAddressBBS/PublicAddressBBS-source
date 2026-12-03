{Original preference callbacks $0B4C/$0B9E/$0D34. The BBS owns the event
 loop so callers continue running while the sysop edits this window.}
procedure LoadGeometry(data: Handle);
var i: Integer;
begin
    for i := 0 to 7 do SetEBVal(prefsDialog,(i+1)*2,WordAt(data^,i*2)^,savedHost^.procs)
end;
procedure ReadGeometry(data: Handle);
var i: Integer; value: LongInt;
begin
    for i := 0 to 7 do begin
        value := GetEBVal(prefsDialog,(i+1)*2,savedHost^.procs);
        WordAt(data^,i*2)^ := value
    end
end;
procedure DisposePreferences(dialog: DialogPtr);
begin
    if dialog=prefsDialog then begin prefsOpen := false; UnlockModule(savedHost^.procs) end;
    DisposeDialog(dialog)
end;
procedure SaveAndClosePreferences(dialog: DialogPtr);
var path: Str255;
begin
    ReadGeometry(Handle(prefs)); GetEB(prefsDialog,18,@path,savedHost^.procs);
    {Only copy the Pascal string's occupied bytes. A whole Str255 assignment
     would overwrite the resource's unused tail with local stack contents.}
    PutText(Ptr(prefs^),16,path);
    ChangedResource(Handle(prefs)); WriteResource(Handle(prefs));
    BBSRmveDlog(dialog,savedHost^.procs)
end;

{Original $207C. Use the same hierarchical parameter-block calls, preserving
 the selected directory through GetFInfo and SetFInfo. Unused fields are zero.}
function CreateBackdropFile(volume: Integer; directory: LongInt; name: StringPtr;
                            creator,fileType: OSType): OSErr;
var pb: HParamBlockRec; status: OSErr; i: Integer;
begin
    for i := 0 to SizeOf(pb)-1 do Offset(@pb,i)^ := 0;
    pb.ioNamePtr := name; pb.ioVRefNum := volume;
    pb.ioFVersNum := 0; pb.ioDirID := directory;
    status := PBHCreate(@pb,false);
    if status=noErr then begin
        pb.ioFDirIndex := 0; status := PBHGetFInfo(@pb,false);
        if status=noErr then begin
            pb.ioFlFndrInfo.fdCreator := creator;
            pb.ioFlFndrInfo.fdType := fileType;
            pb.ioDirID := directory;
            status := PBHSetFInfo(@pb,false)
        end
    end;
    CreateBackdropFile := status
end;

procedure HandlePreferencesEvent(item: Integer; event: EventRecord; dialog: DialogPtr);
var path,base: Str255; where: Point; reply: SFReply; types: SFTypeList;
    previousFile,ref,volume: Integer; directory: LongInt; embedded: Handle;
    status: OSErr;
begin
    case item of
        19: begin
            where.v := 55; where.h := 80; types[0] := 'TEXT';
            SFGetFile(where,'',nil,1,@types,nil,reply);
            if not reply.good then exit(HandlePreferencesEvent);
            {The original picker returns the selected directory in low memory;
             reply.vRefNum is not the directory used by this release.}
            volume := -ChatWord($214)^; directory := ChatLong($398)^;
            PathNameFromDirID(directory,volume,@base,savedHost^.procs);
            path := concat(base,reply.fName);
            SetEB(prefsDialog,18,SimplifyPath(path),savedHost^.procs);
            previousFile := CurResFile;
            ref := HOpenResFile(volume,directory,reply.fName,4);
            if ref<>-1 then begin
                UseResFile(ref); embedded := GetResource('CHAT',128);
                if embedded<>nil then begin LoadGeometry(embedded); ReleaseResource(embedded) end;
                CloseResFile(ref)
            end;
            UseResFile(previousFile)
        end;
        20: begin
            GetEB(prefsDialog,18,@path,savedHost^.procs);
            if path='' then begin SysBeep(5); exit(HandlePreferencesEvent) end;
            path := FixPath(path); status := noErr;
            if not FileExists(path,0,0,savedHost^.procs) then
                status := CreateBackdropFile(0,0,@path,'PBAD','TEXT');
            if status=noErr then EditBackdrop(path,0,0,savedHost^.procs) else SysBeep(5)
        end;
        21: begin
            previousFile := CurResFile; GetEB(prefsDialog,18,@path,savedHost^.procs);
            path := FixPath(path); ref := OpenResFile(path);
            if ref=-1 then begin CreateResFile(path); ref := OpenResFile(path) end;
            if ref<>-1 then begin
                UseResFile(ref); embedded := GetResource('CHAT',128);
                if embedded=nil then begin
                    embedded := NewHandleClear(272);
                    {The archived module reads 128 but creates ID 0. Retain this
                     observable mismatch until an intentional fix is requested.}
                    if embedded<>nil then AddResource(embedded,'CHAT',0,'')
                end;
                if embedded<>nil then begin
                    ReadGeometry(embedded); ChangedResource(embedded);
                    WriteResource(embedded); ReleaseResource(embedded)
                end;
                CloseResFile(ref)
            end;
            UseResFile(previousFile)
        end
    end
end;

procedure ShowPreferences;
var fontNumber: Integer; registered: Boolean; module: Ptr;
begin
    if prefsOpen then begin SelectWindow(prefsDialog); exit(ShowPreferences) end;
    prefsOpen := true; prefsDialog := GetNewDialog(128,nil,Pointer(-1));
    module := HandleAt(savedHost^.modules^,LongInt(savedHost^.moduleID-1)*4)^;
    SetWTitle(prefsDialog,TextAt(module,4)); LockModule(savedHost^.procs);
    registered := BBSDialog(prefsDialog,@HandlePreferencesEvent,@SaveAndClosePreferences,
                            @DisposePreferences,false,savedHost^.procs);
    GetFNum('Geneva',fontNumber); SetDlgFont(fontNumber,9,savedHost^.procs);
    LoadGeometry(Handle(prefs)); SetEB(prefsDialog,18,prefs^^.backdrop,savedHost^.procs);
    ShowWindow(prefsDialog)
end;
