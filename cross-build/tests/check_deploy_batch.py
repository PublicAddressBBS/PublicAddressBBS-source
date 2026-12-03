"""Exercise the real build engine against a loopback-only mock Mac receiver.

Uses a separate target identity and random port; never connects to the guest.
No artifact or production target setting is changed. Cached build artifacts are
checked byte-for-byte through the HTTP transport.
"""
import hashlib
import http.client
import json
import pathlib
import shutil
import socket
import subprocess
import sys
import time

ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / '.pa-local/remaining-prod/receiver-tests'
OUT.mkdir(parents=True, exist_ok=True)
catalog = json.loads(subprocess.check_output(
    [sys.executable, '-B', str(ROOT / 'cross-build/mpw/instances.py'), '--host', 'v1.0b4d6']))
expected = {m['name']: (ROOT / m['artifact']).read_bytes()
            for m in catalog if m['unit'] in ('TextFile', 'MsgNewScan')}
assert len(expected) == 2
results = []


def run_case(mode):
    with socket.socket() as reserve:
        reserve.bind(('127.0.0.1', 0))
        port = reserve.getsockname()[1]
    config = OUT / (mode + '.json')
    config.write_text(json.dumps({'activeTarget': 'receiver-test-' + mode, 'targets': {
        'receiver-test-' + mode: {'transport': 'guest-http', 'port': port,
            'hostVersion': 'v1.0b4d6', 'timeoutSeconds': 3}}}))
    command = "& './cross-build/Build-Deploy.ps1' -Config '" + str(config).replace("'", "''") + "' -SelectedModules TextFile,MsgNewScan -Redeploy"
    process = subprocess.Popen([shutil.which('pwsh'), '-NoProfile', '-Command', command],
        cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding='utf-8')
    def get(path):
        connection = http.client.HTTPConnection('127.0.0.1', port, timeout=5)
        try:
            connection.request('GET', path)
            response = connection.getresponse()
            return response.status, response.read()
        finally:
            connection.close()
    try:
        deadline = time.monotonic() + 60
        while True:
            try:
                status, job = get('/job.txt')
                break
            except ConnectionRefusedError:
                if process.poll() is not None or time.monotonic() > deadline:
                    raise AssertionError('engine did not open listener: ' + process.communicate()[0])
                time.sleep(.05)
        assert status == 200 and job != b'DONE'
        seen = []
        if mode != 'job-timeout':
            while job != b'DONE':
                build_id, name = job.decode('ascii').split('|')
                assert name in expected and name not in seen
                # An ACK before the artifact has been served cannot advance state.
                assert get('/ack/' + build_id + '/ok')[0] == 404
                assert get('/artifact/wrong.bin')[0] == 404
                if mode == 'install-error':
                    assert get('/ack/' + build_id + '/error') == (200, b'ACK')
                    break
                assert get('/artifact/' + build_id + '.bin') == (200, expected[name])
                assert get('/ack/' + build_id + '/ok') == (200, b'ACK')
                seen.append(name)
                if len(seen) == 2 and mode == 'completion-timeout':
                    break
                # No retry: the same listener must remain available across ACK,
                # saving deployment state, and the next job (including DONE).
                status, job = get('/job.txt')
                assert status == 200
        output, _ = process.communicate(timeout=15)
        (OUT / (mode + '.log')).write_text(output, encoding='utf-8')
        if mode == 'success':
            assert process.returncode == 0 and set(seen) == set(expected), output
            assert job == b'DONE' and 'received deployment completion' in output
        else:
            assert process.returncode != 0, output
            phrase = {'install-error': 'reported a deployment error',
                      'job-timeout': 'did not confirm installation',
                      'completion-timeout': 'receiver shutdown is unconfirmed'}[mode]
            assert phrase in output, output
        with socket.socket() as probe:
            assert probe.connect_ex(('127.0.0.1', port)) != 0, 'listener leaked'
        assert output.count('Up to date:') == 2, 'expected cached modules: ' + output
        results.append({'case': mode, 'pass': True, 'modules': seen})
        if mode == 'success':
            skipped = subprocess.run([shutil.which('pwsh'), '-NoProfile', '-Command',
                command.removesuffix(' -Redeploy')], cwd=ROOT, capture_output=True,
                text=True, encoding='utf-8', timeout=15)
            assert skipped.returncode == 0, skipped.stdout + skipped.stderr
            assert skipped.stdout.count('Already deployed') == 2
            assert 'Waiting for' not in skipped.stdout
            results.append({'case': 'all-up-to-date-no-receiver', 'pass': True})
    finally:
        if process.poll() is None:
            process.kill()
            process.communicate()


for case in ('success', 'install-error', 'job-timeout', 'completion-timeout'):
    run_case(case)
(OUT / 'results.json').write_text(json.dumps({'cases': results,
    'payload_sha256': {k: hashlib.sha256(v).hexdigest() for k, v in expected.items()}}, indent=2))
print('PASS: four real-engine loopback batch and failure scenarios; payloads exact; listeners closed')
