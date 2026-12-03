# Public Address restoration requirements

## Project objective

Maintain and restore the legacy Public Address BBS. Recover missing module
source as readable, documented Pascal with 100% like-for-like behavior and
logical fidelity to the original module's intent. Partial reconstructions are
work in progress, not completed restorations.

These are standing user requirements, recorded on 2026-12-02.

## Required deliverable

- Put complete, compile-ready Pascal units and their shared includes in
  `modules/ported`, using the existing single build engine and normal resource
  packaging and deployment paths.
- Assembly listings, decompiled C and Pascal pseudocode are analysis inputs.
  None is a substitute for the finished Pascal implementation. Do not report a
  missing module as restored while its implementation remains pseudocode or
  while the build merely packages its original executable.
- Preserve original resources, host ABI, calling conventions, data layouts,
  callbacks, state transitions, command parsing, output, preferences and
  multi-user behavior. Cover the whole module, not just its main entry or a
  selection of happy paths.
- Add human-readable comments explaining intent, ownership, host interactions
  and non-obvious recovered behavior. Maintain the local preservation index
  with provenance, offsets, validation, deviations and open work. Keep the
  public `dev-newmodules.md` focused on the current supported module catalog.

## Recovery and validation workflow

1. Map original disassembly and resources to routines, data layouts, events,
   callbacks and control flow. Use decompiled C as a cross-check; resolve
   decompiler artifacts against the instructions and executable behavior.
2. Implement the complete Pascal flow. Compare it in multiple passes against
   both the disassembly/decompiled output and SDK/module documentation. Check
   its logic as a BBS module, including simultaneous callers and host reentry.
3. Have an independent subagent review the Pascal and SDK expectations in
   isolation from the implementer's conclusions. Resolve concrete findings,
   then validate the resulting implementation again.
4. Build with the standard engine. Execute original and rebuilt machine code
   under equivalent host conditions and compare calls, output and state.
   Exercise commands, lifecycle, callbacks, preferences, failure paths and
   memory ownership. Stubs must model the real ABI and changing host context;
   tests that bypass important callbacks do not establish their correctness.
5. Validate applicable behavior in the actual BBS, including multiple callers
   and terminal interaction. Record what was executed, what matched, and any
   remaining uncertainty. Original-only tests inform recovery but do not
   establish parity of a replacement.

## Fidelity and completion

Host tracing is a first-class restoration action. This applies to every
converted file, including previously accepted modules, as well as new recovery
work. When a parameter, flag, record field, callback, ownership rule or side
effect has unresolved meaning, trace the corresponding original host code and
its consumers. Missing SDK documentation is a reason to investigate the host,
not a stopping point. Preserving a numeric value and ABI alone does not resolve
its meaning.

Follow the value through host calls, asynchronous callbacks and state changes;
cross-check surviving symbols, resources, dialogs and SDK documentation. Record
the original host version, routine/resource offsets and evidence in the module
index or a linked trace document. Update Pascal names and human-readable
comments when the meaning is established, and correct implementation or tests
if the trace exposes a mismatch. Apply the independent-review and validation
workflow above to those findings. Preserve original behavior unless a separate
correction is explicitly authorized.

Revisit outstanding semantic uncertainties in existing conversions under this
rule. If available evidence still cannot resolve one, record the precise
question, tracing already performed and missing evidence; do not disguise it
as merely an unknown historical identifier or silently mark it resolved.

100% fidelity is the acceptance target, not a percentage to assert from a
finite test suite. Do not promise proof that the available evidence does not
support. Unresolved code paths or ABI questions mean work remains; identify
them concretely and continue working rather than treating disclosure as task
completion.

Distinguish observed original behavior from inferred intent. If they conflict
(for example, an original defect), document the conflict and any deliberate
correction. Do not silently redesign behavior or call a deviation identical.
Keep requested extensions such as ChatRoom `/help` explicit and separate from
claims of recovered behavior.

Finding a defect is not the final deliverable: complete the implementation and
validation needed to address it. Reports must distinguish source review,
original-only execution, original/rebuilt comparisons, live acceptance and
deployment. Follow the user's current deployment instructions; use the normal
receiver/restart workflow when deployment is authorized.

## Current scope

Only v1.0b4d6 is supported. Dev and Prod use this version. Detailed restoration
records and the former module index are preserved locally under
.pa-local/preservation/2026-12-03. Keep public documentation focused on current
usage and maintain the detailed preservation index in that local directory.
Original v0.9b9 source remains under modules/original as historical reference.

Do not run deployment receivers at startup. Start the host listener first, then
manually launch one matching receiver. Use direct QMP and telnet for guest work;
keep Windows desktop focus free and inspect guest screenshots privately in a
subagent. The user-approved Prod daily call limit remains 200.
