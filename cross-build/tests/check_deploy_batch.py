"""Real engine HTTP tests on isolated ports; never connects to the guest."""
import hashlib, http.client, json, os, pathlib, shutil, socket, subprocess, sys, time
ROOT = pathlib.Path(__file__).resolve().parents[2]
OUT = ROOT / '.pa-local/receiver-tests'
OUT.mkdir(parents=True, exist_ok=True)
WATCHDOG = OUT / 'isolated-watchdog'
WATCHDOG.mkdir(exist_ok=True)
(WATCHDOG / 'watchdog-installed').write_text('1')
os.environ['PA_TEST_WATCHDOG'] = str(WATCHDOG)
catalog = json.loads(subprocess.check_output([sys.executable, '-B', str(ROOT / 'cross-build/mpw/instances.py'), '--host', 'v1.0b4d6']))
selected = {m['name']: m for m in catalog if m['unit'] in ('TextFile', 'MsgNewScan')}
assert len(selected) == 2
results = []

def config_for(label):
    with socket.socket() as reserve:
        reserve.bind(('127.0.0.1', 0))
        port = reserve.getsockname()[1]
    target = 'receiver-test-' + label
    path = OUT / (label + '.json')
    path.write_text(json.dumps({'activeTarget': target, 'targets': {target: {'transport': 'guest-http', 'port': port, 'hostVersion': 'v1.0b4d6', 'timeoutSeconds': 2, 'watchdogDirectory': '%PA_TEST_WATCHDOG%'}}}))
    return path, target, port

def run_case(mode, config=None):
    config = config or config_for(mode)
    path, target, port = config
    command = "& './build.ps1' Deploy -Config '" + str(path).replace("'", "''") + "' -SelectedModules TextFile,MsgNewScan"
    if mode not in ('present-after-ack', 'missing-after-ack'): command += ' -Redeploy'
    process = subprocess.Popen([shutil.which('pwsh'), '-NoProfile', '-Command', command], cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding='utf-8')
    def get(route):
        connection = http.client.HTTPConnection('127.0.0.1', port, timeout=5)
        try:
            connection.request('GET', route)
            response = connection.getresponse()
            return response.status, response.read()
        finally: connection.close()
    try:
        deadline = time.monotonic() + 90
        while True:
            try:
                assert get('/job.txt')[0] == 400  # old receiver rejected
                break
            except ConnectionRefusedError:
                if process.poll() is not None or time.monotonic() > deadline:
                    raise AssertionError('engine did not listen: ' + process.communicate()[0])
                time.sleep(.05)
        assert get('/ready/v2/wrong-target/stopped')[0] == 404
        # Test the real OS lease, including environment expansion, without
        # pausing or accessing the installed production watchdog directory.
        lease = WATCHDOG / 'deployment.lock'
        assert lease.is_file(), 'custom watchdog lease was not created'
        probe = "try {$f=[IO.File]::Open('" + str(lease).replace("'", "''") + "','Open','ReadWrite','None');$f.Dispose();exit 9} catch [IO.IOException] {exit 0}"
        assert subprocess.run([shutil.which('pwsh'), '-NoProfile', '-Command', probe], capture_output=True).returncode == 0, 'deployment did not hold exclusive maintenance lease'
        seen, checked = [], []
        if mode != 'readiness-timeout':
            assert get('/ready/v2/' + target + '/stopped') == (200, b'READY|2')
            while True:
                status, job = get('/job.txt')
                assert status == 200
                if job == b'DONE': break
                kind, build_id, name, relative = job.decode('ascii').split('|')
                assert name in selected and relative == selected[name]['relativePath']
                assert len(build_id) == 32
                assert get('/job.txt') == (200, job)  # stable repeated poll
                assert get('/ack/' + build_id + '/ok')[0] == 404
                if kind == 'CHECK':
                    checked.append(name)
                    if mode == 'inventory-timeout': break
                    state = 'ambiguous' if mode == 'ambiguous' else ('missing' if mode == 'missing-after-ack' else 'present')
                    assert get('/inventory/' + build_id + '/' + state) == (200, b'ACK')
                    if state == 'ambiguous': break
                    continue
                assert kind == 'INSTALL' and name not in seen
                assert get('/artifact/wrong.bin')[0] == 404
                if mode == 'install-timeout': break
                if mode == 'install-error':
                    assert get('/ack/' + build_id + '/error') == (200, b'ACK')
                    break
                expected = (ROOT / selected[name]['artifact']).read_bytes()
                assert get('/artifact/' + build_id + '.bin') == (200, expected)
                assert get('/artifact/' + build_id + '.bin') == (200, expected)
                assert get('/ack/' + build_id + '/ok') == (200, b'ACK')
                seen.append(name)
                if len(seen) == 2 and mode == 'completion-timeout': break
        output, _ = process.communicate(timeout=15)
        (OUT / (mode + '.log')).write_text(output, encoding='utf-8')
        if mode in ('success', 'missing-after-ack', 'present-after-ack'):
            assert process.returncode == 0, output
            assert set(checked) == set(selected) and job == b'DONE'
            assert set(seen) == (set() if mode == 'present-after-ack' else set(selected)), output
        else:
            assert process.returncode != 0, output
            phrase = {'install-error': 'reported a deployment error', 'install-timeout': 'did not confirm installation', 'readiness-timeout': 'No protocol-2 receiver ready', 'inventory-timeout': 'did not report installed inventory', 'ambiguous': 'Multiple installed copies', 'completion-timeout': 'receiver shutdown is unconfirmed'}[mode]
            assert phrase in output, output
        with socket.socket() as probe:
            assert probe.connect_ex(('127.0.0.1', port)) != 0, 'listener leaked'
        unlock = "$f=[IO.File]::Open('" + str(lease).replace("'", "''") + "','Open','ReadWrite','None');$f.Dispose()"
        assert subprocess.run([shutil.which('pwsh'), '-NoProfile', '-Command', unlock], capture_output=True).returncode == 0, 'maintenance lease leaked'
        results.append({'case': mode, 'pass': True, 'checked': checked, 'installed': seen})
        return config
    finally:
        if process.poll() is None:
            process.kill()
            process.communicate()

cfg = run_case('success')
run_case('present-after-ack', cfg)
run_case('missing-after-ack', cfg)
for case in ('readiness-timeout', 'inventory-timeout', 'ambiguous', 'install-error', 'install-timeout', 'completion-timeout'): run_case(case)
status = subprocess.run([shutil.which('pwsh'), '-NoProfile', '-File', str(ROOT / 'build.ps1'), 'Status', '-Config', str(cfg[0]), '-Module', 'TextFile'], cwd=ROOT, capture_output=True, text=True, encoding='utf-8', timeout=15)
assert status.returncode == 0 and 'Offline status' in status.stdout, status.stdout + status.stderr
assert 'Waiting' not in status.stdout and 'Host listening' not in status.stdout
results.append({'case': 'offline-status-without-receiver', 'pass': True})
(OUT / 'results.json').write_text(json.dumps({'cases': results, 'payload_sha256': {k: hashlib.sha256((ROOT / v['artifact']).read_bytes()).hexdigest() for k, v in selected.items()}}, indent=2))
print('PASS:', len(results), 'real-engine protocol, inventory, idempotency, failure and status scenarios')
