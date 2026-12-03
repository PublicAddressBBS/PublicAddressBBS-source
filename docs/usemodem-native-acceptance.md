# UseModem native acceptance, 2026-12-03

The compiled Pascal UseModem is installed in Prod. The available live test
matches the original exactly; serial bridge logic is checked by the
separate original/rebuilt executable fixtures and host probes, not by a
physical modem connection.

## Live comparison

The installed original was captured through the existing read-only QMP/NBD
readback. Its XTRN 42 matched the archived original and STR 0 was `1`.
Production port 1 is MacTCP/Telnet. A temporary Main Menu `U` route invoked
`USEMODEM`, with normal return-to-caller behavior.

Test User logged in through the native BBS over Telnet, selected the route,
and logged out cleanly. After the standard engine installed the compiled
Pascal module and Prod restarted, the same account and route were repeated.
Both executions rejected the configured TCP port with `Not a serial port!`
and returned to the parent Main Menu. All **76 output bytes match exactly**,
including ANSI sequences, spacing and line endings; no normalization was used.
The common SHA-256 is
`8539ea91e10db96f1149224c1760a89b70dfbae4a59cbe2b80ef7f8521ac7a8d`.

The corresponding local captures and comparison are under
`.pa-local/usemodem/native/` and `.pa-local/usemodem/native-comparison.json`.
Login statistics are not part of this comparison. A first login capture waited
for the wrong intermediate prompt; subsequent prompt-driven login completed,
and the module-output capture itself reached its correct final boundary.

## Installation and cleanup

All three deliveries used `cross-build/Build-Deploy.ps1` with the normal Prod
receiver: temporary menu, rebuilt UseModem, exact menu restoration. The host
was listening before the single receiver was manually launched. Each batch
received installation acknowledgement and deployment completion; the receiver
exited. Receivers remain disabled at startup.

Final NBD readback verifies:

- UseModem XTRN 42 equals the tested Pascal artifact:
  `aba7582aa4944c633b232f9c6c42e0f4e8d8ea4e3c338e0cf65d9e5f0b1bf724`.
- Every original UseModem passive resource is unchanged, including STR 0 = `1`.
- Main Menu's complete resource fork is byte-identical to its pretest capture;
  the temporary U route is removed.
- Both installed files retain their exact names and MODU/PBAD Finder identity.

Evidence is in `.pa-local/usemodem/final/` and
`.pa-local/usemodem/final-readback.json`. Direct reads of the active qcow2 file
initially returned stale menu blocks; those failed captures are not acceptance
evidence. The successful checks use the established live NBD reader.

Prod was restarted after restoration. Its port is waiting for connections,
the online-user and error windows are empty, and temporary Finder windows were
closed. A final level-1 Test User login, arrival at the restored Main Menu,
and clean logout passed after that restart; its captures are in
`.pa-local/usemodem/native/usemodem-final/`. No Windows desktop focus or input
was taken.

## Validation boundary

This live test proves the installed replacement's nonserial rejection and
normal caller return against the original. It does not claim a successful
serial/modem connection. Native UseModem preference save/reopen and invalid-port
rejection were not exercised: bounded guest menu-navigation attempts were
unreliable, so no UseModem preference was changed. Preference callbacks and
invalid/busy-port paths remain covered by the original/rebuilt machine-code
comparisons. See [the restoration record](usemodem-restoration.md) and
[host trace](usemodem-host-trace.md) for their distinct evidence and mock
boundaries. This distinction follows the user's authorization to use mocks
where serial hardware is unavailable.
