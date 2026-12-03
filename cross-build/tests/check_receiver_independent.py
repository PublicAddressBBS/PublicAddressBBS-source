"""Independent real-engine stale-request checks on localhost; no guest access.
Run after other build/deployment work because the engine uses one workspace mutex.
"""
from pathlib import Path
import http.client,json,shutil,socket,subprocess,time
ROOT=Path(__file__).resolve().parents[2]
OUT=ROOT/'.pa-local/receiver-review';OUT.mkdir(parents=True,exist_ok=True)

def main():
    with socket.socket() as s:s.bind(('127.0.0.1',0));port=s.getsockname()[1]
    target='independent-protocol-review'
    config=OUT/'independent-config.json'
    config.write_text(json.dumps({'activeTarget':target,'targets':{target:{'transport':'guest-http','port':port,'hostVersion':'v1.0b4d6','timeoutSeconds':5}}}))
    cmd=[shutil.which('pwsh'),'-NoProfile','-File',str(ROOT/'build.ps1'),'Deploy','-Config',str(config),'-Module','UseModem','-Redeploy']
    p=subprocess.Popen(cmd,cwd=ROOT,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,encoding='utf8')
    def get(path):
        con=http.client.HTTPConnection('127.0.0.1',port,timeout=5)
        try:
            con.request('GET',path);r=con.getresponse();return r.status,r.read()
        finally:con.close()
    try:
        deadline=time.monotonic()+90
        while True:
            try:assert get('/job.txt')[0]==400;break
            except ConnectionRefusedError:
                if p.poll() is not None or time.monotonic()>deadline:raise AssertionError(p.communicate()[0])
                time.sleep(.05)
        assert get('/ready/v2/wrong/stopped')[0]==404
        assert get('/ready/v2/'+target+'/stopped')==(200,b'READY|2')
        _,check=get('/job.txt');kind,checkid,name,path=check.decode().split('|');assert kind=='CHECK'
        assert get('/job.txt')==(200,check)
        assert get('/inventory/'+'0'*32+'/present')[0]==404
        assert get('/inventory/'+checkid+'/present')==(200,b'ACK')
        assert get('/inventory/'+checkid+'/present')[0]==404
        _,install=get('/job.txt');kind,jobid,name,path=install.decode().split('|');assert kind=='INSTALL' and jobid!=checkid
        assert get('/ack/'+checkid+'/error')[0]==404
        assert get('/ack/'+jobid+'/ok')[0]==404
        assert get('/artifact/'+checkid+'.bin')[0]==404
        artifact=get('/artifact/'+jobid+'.bin');assert artifact[0]==200 and artifact[1]==(ROOT/'cross-build/out/usemodem/UseModem.bin').read_bytes()
        assert get('/artifact/'+jobid+'.bin')==artifact
        assert get('/ack/'+jobid+'/ok')==(200,b'ACK')
        assert get('/ack/'+jobid+'/ok')[0]==404
        assert get('/job.txt')==(200,b'DONE')
        output=p.communicate(timeout=15)[0];assert p.returncode==0,output
        (OUT/'independent-protocol.log').write_text(output,encoding='utf8')
        with socket.socket() as s:assert s.connect_ex(('127.0.0.1',port))!=0
        (OUT/'independent-protocol.json').write_text(json.dumps({'pass':True,'scope':'Real host engine, isolated localhost client; no native receiver execution','checks':['pre-handshake refusal','wrong target refusal','stable poll','stale inventory refusal','stale ACK refusal','premature ACK refusal','stale artifact refusal','repeat artifact equality','late ACK refusal','completion and listener closure']},indent=2))
        print('PASS independent protocol: stale and premature requests rejected, repeat artifact stable, completion closes listener')
    finally:
        if p.poll() is None:p.kill();p.communicate()
if __name__=='__main__':main()
