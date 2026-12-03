"""Compile the generated current-host starter and execute its real 68k ABI.
Uses an isolated source tree; never adds fixtures to active modules or deploys.
"""
from pathlib import Path
import os,shutil,subprocess,sys,tempfile
ROOT=Path(__file__).resolve().parents[2]
sys.path[:0]=[str(ROOT/'cross-build/tests'),str(ROOT/'cross-build/out/test-deps'),str(ROOT/'cross-build/mpw')]
import check_modules as c
import build,instances

def main():
    toolchain=Path(os.environ['LOCALAPPDATA'])/'PublicAddressBBS/toolchains/mpw-windows'
    with tempfile.TemporaryDirectory(prefix='pa-current-host-') as temporary:
        isolated=Path(temporary);sources=isolated/'modules/ported';sources.mkdir(parents=True)
        (isolated/'modules/resources').mkdir();(isolated/'cross-build').mkdir()
        for path in list((ROOT/'modules/ported').glob('*.pas'))+list((ROOT/'modules/ported').glob('*.inc')):
            shutil.copyfile(path,sources/path.name)
        generator=isolated/'cross-build/New-Module.ps1'
        shutil.copyfile(ROOT/'cross-build/New-Module.ps1',generator)
        subprocess.run([shutil.which('pwsh'),'-NoProfile','-File',str(generator),'-Name','HostProbe'],check=True,capture_output=True)
        saved=(build.ROOT,build.SOURCES,instances.ROOT,instances.MANIFEST)
        try:
            build.ROOT=instances.ROOT=isolated;build.SOURCES=sources
            instances.MANIFEST=isolated/'modules/resources/packages.json'
            output=isolated/'out';build.build('HostProbe',None,output,toolchain)
            _,resources=c.package(output/'HostProbe.bin')
        finally:
            build.ROOT,build.SOURCES,instances.ROOT,instances.MANIFEST=saved
        specs=c.specifications()[0];code=resources[b'XTRN',42].data
        for signature,event in ((0x0100b002,6),(12,6),(0x0100b002,5),(0,6)):
            h=c.Host(code,resources,specs)
            h.put(c.GLOBALS,signature);h.put(c.GLOBALS+152,event,2)
            for slot in specs:h.put(c.GLOBALS+274+4*slot,c.CALLBACK+2*slot)
            h.invoke()
            expected=[('sendansistring',[b'Hello from HostProbe.',1]),('docr',[1]),('popmodule',[])] if (signature,event)==(0x0100b002,6) else []
            assert h.events==expected,(signature,event,h.events)
        assert resources[b'XINF',0].data[18:22]==bytes.fromhex('20000000')
    print('PASS current-host starter: real generator/compiler, four signature/event cases, exact callback ABI and XINF event mask')
if __name__=='__main__':main()
