"""Execute original Prod terminal lifecycle; OS/UI/driver boundaries are mocked.

The constructor, routing switch and close-event ordering execute real host code.
INITSTRING is captured at its boundary: no physical modem is claimed tested.
"""
from pathlib import Path
from struct import pack
import sys, hashlib
sys.path.insert(0,str(Path(__file__).parent))
from check_telnetout import Telnet, c

ROOT = Path(__file__).resolve().parents[2]
HOST_ARCHIVE = ROOT/'extracted/PA-BBSv1.0b4d6/PA-BBSv1.0b4d6/Public Address (FAT).rsrc'
HOST_CODE = c.read_fork(c.apple_double_fork(HOST_ARCHIVE.read_bytes()))[(b'CODE',1)].data
assert hashlib.sha256(HOST_CODE).hexdigest() == '7e16bce30833c0fddd711562bfd9de66b164a4812f579da177ecf4af248fc5b3'


class SerialHost(Telnet):
    def __init__(self):
        super().__init__(False)
        self.cpu.mem_write(0, HOST_CODE)
        self.base=0x280000
        self.cpu.reg_write(c.A5,self.base)
        self.put(self.base+0x1930,3,2)
        self.put(self.base+0x1934,1,1)
        self.put(self.base+0x1936,2,2)
        self.put(self.base+0x1898,0,2)
        self.put(self.base+0x189a,self.handle(b''))
        self.put(self.base+0x188e,self.handle(bytes(512)))
        prefs=self.handle(bytes(512));self.put(self.get(prefs)+256,1,1)
        self.port=self.handle(bytes(512));p=self.get(self.port)
        self.put(p+6,prefs);self.put(p+12,7,2);self.put(p+23,6,1)
        driver=self.handle(bytes(4096));self.put(p+18,driver)
        self.string(self.get(driver)+260,b'AT terminal initialization')
        self.calls=[];self.saved=[];self.fail_size=None;self.carrier=0

    def ret(self,n,result=None):
        sp=self.cpu.reg_read(c.SP)
        if result is not None:self.put(sp+4+n,result,1)
        self.cpu.reg_write(c.SP,sp+4+n);self.cpu.reg_write(c.PC,self.get(sp))

    def instruction(self,cpu,address,size,data):
        sp=cpu.reg_read(c.SP)
        if address==0x3bbaa:
            self.saved.append(bytes(cpu.mem_read(self.base+0x1930,28)));self.ret(0);return
        if address==0x3bbfe:
            cpu.mem_write(self.base+0x1930,self.saved.pop());self.ret(0);return
        if address in (0x2a458,0x29fba,0x3463c):
            self.calls.append((hex(address),));self.ret({0x2a458:2,0x29fba:0,0x3463c:4}[address]);return
        if address==0x15f26:self.ret(6,1);return
        if address==0x1406e:self.ret(0,self.carrier);return
        if address in (0x15936,0x44060):
            self.calls.append((hex(address),));self.ret(0);return
        if address==0x13be0:
            self.calls.append(('init',self.pstring(self.get(sp+4)),self.get(self.base+0x1934,1),self.get(self.base+0x193c)))
            self.ret(4);return
        if address==0x24f60:
            term=self.get(self.get(self.get(self.get(self.base+0x189a))))
            self.calls.append(('event',self.get(sp+4,2),self.get(sp+6,2),self.get(term+98),self.get(term+36,1)))
            self.ret(4);return
        super().instruction(cpu,address,size,data)

    def trap(self,op):
        if (op&0xf0ff) in (0xa022,0xa01e) and self.cpu.reg_read(c.D0)==self.fail_size:
            self.cpu.reg_write(c.A0,0);self.cpu.reg_write(c.D0,0xffffff94);return
        super().trap(op)

    def call(self,address,args):
        frame=pack('>I',c.RETURN)+args
        self.cpu.mem_write(c.STACK-len(frame),frame);self.cpu.reg_write(c.SP,c.STACK-len(frame))
        self.cpu.emu_start(address,c.RETURN,count=100000)
        assert self.cpu.reg_read(c.PC)==c.RETURN,hex(self.cpu.reg_read(c.PC))

    def open(self,address=0x45ee4):
        self.call(address,pack('>HHHIH',0,0,0,self.port,0))
        assert self.cpu.reg_read(c.SP)==c.STACK-2
        return self.get(c.STACK-2,1)

def run():
    count=0
    for address,initializes in ((0x45ee4,True),(0x44f7a,False)):
        h=SerialHost();before=bytes(h.cpu.mem_read(h.base+0x1930,28))
        assert h.open(address)==1
        assert h.get(h.get(h.port)+23,1)==8
        assert h.get(h.base+0x1898,2)==1
        terminal=h.get(h.get(h.get(h.base+0x189a)));t=h.get(terminal)
        assert h.get(t+18,1)==1 and h.get(t+20)==h.port
        assert (h.get(t+38,2),h.get(t+40,2),h.get(t+43,1),h.get(t+51,1))==(1,3,0,0)
        assert [x for x in h.calls if x[0]=='init']==([('init',b'AT terminal initialization',2,h.port)] if initializes else [])
        assert bytes(h.cpu.mem_read(h.base+0x1930,28))==before
        h.put(t+98,0);h.calls=[]
        h.call(0x440ea,pack('>HI',0,terminal))
        assert ('event',15,3,0,1) in h.calls
        assert h.get(t+42,1)==0 and h.get(t+36,1)==1
        assert bytes(h.cpu.mem_read(h.base+0x1930,28))==before
        h.calls=[];h.call(0x440ea,pack('>HI',0,terminal));assert h.calls==[]
        count+=3
    for size in (110,18):
        h=SerialHost();h.fail_size=size;assert h.open()==0
        assert h.get(h.get(h.port)+23,1)==6 and h.get(h.base+0x1898,2)==0
        assert not h.saved;count+=1
    for carrier in (0,1):
        h=SerialHost();assert h.open()==1;h.carrier=carrier
        h.put(h.base+0x1934,2,1);h.call(0x3bc66,pack('>H',1))
        h.call(0x443a0,b'')
        assert h.get(h.get(h.port)+23,1)==(16 if carrier else 14)
        assert h.get(h.get(h.port)+25,1)==1
        assert h.get(h.get(h.get(h.base+0x189a)))==0
        count+=1
    print('PASS',count,'actual Prod terminal constructor / close executions (mocked OS and driver boundaries)')

if __name__=='__main__':run()
