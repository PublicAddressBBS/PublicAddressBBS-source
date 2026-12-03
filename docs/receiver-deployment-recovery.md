# Receiver deployment recovery

Two startup aliases launched the Dev and Prod receivers automatically. Both
could remain active around the shared URL Access Scripting helper. Native work
was interrupted by a Type 10 crash in that helper. This establishes an exposure
to background receiver activity, not the exact internal instruction or resource
failure that caused the trap. Both startup aliases have now been disabled.

Deployment now uses an explicitly started, bounded receiver session. The host
keeps one listening socket throughout a batch and sends `DONE` after its final
installation acknowledgement. The receiver rejects the other named receiver
and a pre-existing helper, latches transport failures without retrying or
acknowledging an unfinished download, and exits on completion or failure.
Repeated Run events cannot reset the active session's failure state.

Cleanup explicitly runs before internal exits and on external Quit. Native
tests showed Finder presence checks could miss a just-used helper and skip its
shutdown. Cleanup now clears ownership before sending one direct helper Quit,
bounded to five seconds. This can relaunch an already-exited helper to deliver
Quit; the session assumes these deployment operations exclusively use URL
Access. Diagnostic writes are best-effort and cannot suppress cleanup.

Filename, MODU/PBAD identity, stopped-Prod, unique nested destination, and
rollback guards remain. The normal deployment engine and resource packaging
paths are unchanged.

## Evidence as of 2026-12-03

- Independent source review covers receiver lifecycle and host transport.
  Both receiver applets compiled natively.
- Host loopback tests cover complete batches, installation errors, missing job
  acknowledgements, missing completion requests, and an already-current batch.
- The final direct-cleanup revision passed native malformed-job handling: one
  request, error `-2700` logged, helper shutdown completion logged, and both
  receiver and helper absent from process enumeration without manual quitting.
- A real restoration of the original Hier module passed job delivery, `ACK ok`,
  `DONE`, and automatic receiver/helper exit. Resource readback compared equal
  to the original; the inspection reported no differing resources. This is
  installer validation, not acceptance of the replacement Hier Pascal module.
- The final cleanup revision passed the stalled-server retest: the host saw
  exactly one GET over 75 seconds and no retry; the guest logged `-1712` at
  00:53:14 and completed the helper shutdown request. Process enumeration
  after 25 seconds showed neither receiver nor helper, without manual quitting.
  Earlier absent-server checks also exercised fail-stop behavior.

Successful HTTP delivery alone is not proof of guest cleanup. The native exit
observations above supply that evidence for the named cases. No claim is made
that the precise Type 10 mechanism has been proven or that every possible
guest failure has been tested. No identified receiver cleanup gap remains from
these checks. Module acceptance counts remain unchanged.

See the [independent review](receiver-lifecycle-independent-review.md) for the
findings and distinctions between source review and native observation.
