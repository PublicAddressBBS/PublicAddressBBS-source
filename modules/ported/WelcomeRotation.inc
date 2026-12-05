{A sysop can place numbered greetings beside the file selected in WelcomeText
 preferences. HFS ignores case but distinguishes accented characters. Read
 the suffix as digits, not an Integer: long numbers and gaps are valid.}
function NumberedWelcome(name,baseName:Str63):Boolean;
var i,baseLen:Integer;prefix:Str63;positive:Boolean;
begin
 NumberedWelcome:=false;
 baseLen:=Length(baseName);
 if (baseLen=0) or (Length(name)<baseLen+2) then exit(NumberedWelcome);
 if name[baseLen+1]<>' ' then exit(NumberedWelcome);
 prefix:=name;prefix[0]:=Chr(baseLen);
 if not EqualString(prefix,baseName,false,true) then exit(NumberedWelcome);
 positive:=false;
 for i:=baseLen+2 to Length(name) do begin
  if (name[i]<'0') or (name[i]>'9') then exit(NumberedWelcome);
  if name[i]<>'0' then positive:=true
 end;
 NumberedWelcome:=positive
end;

procedure ListWelcomeFile(path:Str255;caller:UserInfoHand;p:ProcArray);
var spec:FSSpec;catalog:CInfoPBRec;entry,selected:Str63;
    status:OSErr;index,matches:Integer;
begin
 selected:='';matches:=0;
 {Use the same default volume and directory as ListTextFile. FSMakeFSSpec
 also returns the parent and leaf for a missing file in an existing folder,
 so a board can use only numbered art.}
 status:=FSMakeFSSpec(0,0,path,spec);
 if (status=noErr) or (status=fnfErr) then begin
  index:=1;
  catalog.ioNamePtr:=@entry;catalog.ioCompletion:=nil;catalog.ioFVersNum:=0;
  repeat
   {GetCatInfo uses ioDirID as both input and output. Restore the parent
    before every indexed read, including the read following a directory.}
   catalog.ioVRefNum:=spec.vRefNum;catalog.ioDirID:=spec.parID;
   catalog.ioFDirIndex:=index;entry:='';
   status:=PBGetCatInfo(@catalog,false);
   if status=noErr then begin
    if (BitAnd(catalog.ioFlAttrib,kioFlAttribDirMask)=0) and
       (BitAnd(catalog.ioFlFndrInfo.fdFlags,$8000)=0) then
     if NumberedWelcome(entry,spec.name) then begin
      {Reservoir sampling gives each matching file a turn without storing a
       list or sharing a caller's selection. The host bounds are inclusive.}
      matches:=matches+1;
      if matches=1 then selected:=entry
      else if RandomNumber(matches,1,p)=1 then selected:=entry
     end;
    if index=32767 then status:=fnfErr else index:=index+1
   end
  until status<>noErr
 end;
 {fnfErr ends an indexed catalog scan. On other errors preserve the sysop's
 configured fallback instead of choosing from a partially read directory.}
 if (selected<>'') and (status=fnfErr) then begin
  ListTextFile(selected,spec.vRefNum,spec.parID,false,p);
  {Numbered art is one login screen. ListTextFile copies the caller's pause
   preference into byte 2771 and sets action 1 when the listing is ready.
   Its idle handler tests this copy before printing [More?]. Keep the handle
   from this dispatch so an active-caller change cannot affect another line.}
  if PDAt(Ptr(caller^),2728)^=1 then PDAt(Ptr(caller^),2771)^:=0
 end
 else ListTextFile(path,0,0,false,p)
end;
