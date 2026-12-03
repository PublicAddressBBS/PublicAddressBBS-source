# Current regression tests

The supported module target is v1.0b4d6. Tests in this directory exercise its
restored Pascal, resource packaging and current receiver protocol.

Packaging checks run without a guest:

```powershell
python -B cross-build/tests/check_instance_packaging.py
```

Protocol tests use PowerShell 7 and a temporary loopback HTTP receiver fixture
to exercise the real engine. Status and source checks cover change detection
and receiver guards. None contacts a running BBS:

```powershell
python -B cross-build/tests/check_deploy_batch.py
python -B cross-build/tests/check_receiver_independent.py
python -B cross-build/tests/check_build_status.py
python -B cross-build/tests/check_receiver_source.py
```

Module tests require built artifacts, Python 3.10+, Unicorn 2.1.4 and the original
distribution extracted under `extracted/PA-BBSv1.0b4d6`. For example:

```powershell
./build.ps1 Build -Module UseModem
python -B cross-build/tests/check_usemodem.py
python -B cross-build/tests/check_usemodem_independent.py
python -B cross-build/tests/check_usemodem_host.py
```

The generated starter's current-host ABI can be checked without the original
distribution (installed Windows MPW toolchain and Unicorn required):

```powershell
python -B cross-build/tests/check_current_host.py
```

Build TextFile before the Status regression test. It temporarily changes its
source to verify stale detection, restores the exact bytes in a finally block,
and does not compile or deploy that temporary change. Do not run build/deploy
concurrently with this test.

`check_modules.py` supplies the shared 68k emulator and SDK callback
decoder imported by the current module fixtures; it is not a standalone suite.
Tests requiring
native guest transcripts or locally generated host-analysis inputs state those
dependencies in their source; they are not a one-command fresh-checkout suite.
