unit PAFileScan;
{PA filename: FileScan}
{PA keyword: FILESCAN}
{PA host: v1.0b4d6}
interface
uses ClassicSDK, BBSHeaders;
procedure Main(globals: Ptr);
implementation
type
    ScanHost = record
        signature: LongInt;
        gap04: packed array[4..151] of Byte;
        event: Integer;
        gap9A: packed array[154..273] of Byte;
        procs: ProcArray;
    end;
    ScanHostPtr = ^ScanHost;

{Host CODE 1 $26260 chooses the first enabled module whose XINF type
 matches. On failure the output ID is untouched and must not be used.}
function FindModuleByType(kind: OSType; var moduleID: Integer;
                          procs: ProcArray): Boolean;
inline $205F,$2068,$0414,$4E90;

procedure Main(globals: Ptr);
var host: ScanHostPtr; destination: Integer;
begin
    host := ScanHostPtr(globals);
    if host^.signature=$0100B002 then
        if host^.event=6 then begin
            {Original $34: leave this command before transferring control. The
             resulting module/user context belongs to the host after PopModule.}
            PopModule(host^.procs);
            if FindModuleByType('TRNS',destination,host^.procs) then
                SendToModuleByID('NEWF',nil,0,destination,host^.procs)
        end
end;
end.
