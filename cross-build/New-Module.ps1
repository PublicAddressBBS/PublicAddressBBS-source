#requires -Version 7.2
param([Parameter(Mandatory)][ValidatePattern('^[A-Za-z][A-Za-z0-9]{0,9}$')][string]$Name)
$ErrorActionPreference = 'Stop'
if ($Name -match '^(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])$') {
    throw "$Name is a reserved Windows filename. Choose another module name."
}
$root = Split-Path -Parent $PSScriptRoot
$path = Join-Path $root "modules/ported/$Name.p"
foreach ($info in Get-ChildItem "$root/modules/resources/*.xinf" -File) {
    $bytes = [IO.File]::ReadAllBytes($info.FullName)
    if ([Text.Encoding]::ASCII.GetString($bytes, 25, $bytes[24]) -eq $Name) {
        throw "The BBS keyword $Name already belongs to $($info.BaseName)"
    }
}
$source = @"
unit PA$Name;
{PA host: v1.0b4d6}
{PA keyword: $Name}

interface
uses ClassicSDK, BBSHeaders;
{`$I CurrentHost.inc}

procedure MAIN(AllGlobals: CurrentHostPtr);

implementation

procedure MAIN(AllGlobals: CurrentHostPtr);
begin
    with AllGlobals^ do
        if (Signature = CurrentHostSignature) and (Message = XUserActive) then
        begin
            SendANSIString('Hello from $Name.', true, Procs);
            DoCR(1, Procs);
            PopModule(Procs);
        end;
end;

end.
"@
$stream = [IO.File]::Open($path, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
try {
    $stream.Write([Text.Encoding]::UTF8.GetBytes(($source.Replace("`r`n","`n") + "`n")))
} finally { $stream.Dispose() }
Write-Host "Created $path. Press Ctrl+Shift+B to deploy. BBS keyword $($Name.ToUpperInvariant())."
