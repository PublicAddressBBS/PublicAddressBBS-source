# Independent production instance build review

Reviewed cross-build/mpw/instances.py, build.py, site_resources.py and the
instance discovery, fingerprinting, compilation, selection and delivery paths
in Build-Deploy.ps1. No concrete mismatch found in the scoped changes.

The catalog selects source host annotations and exact instance filenames,
validates metadata, rejects duplicate names/keywords and includes all alias
resource templates plus manifest in the build inputs. The driver groups by
Pascal unit, compiles once, then selects deliveries by unit or individual name.
Each alias receives the compiled XTRN 42 and its own original passive resource
set. Canonical templates and aliases reject all archived XTRN resources;
site-setting capture skips every XTRN ID and apply rejects executable overrides.
The leading space in Module Prefs remains part of its identity. Alias resources
are constrained to the resource directory, and per-instance destination settings
and effective hashes remain independent.

Executed check_instance_packaging.py: all six tests pass. These check distinct
configuration sets with identical compiled code, Dev/Prod alias isolation,
archived helper rejection, executable-safe settings capture/apply, exact filename
constraints and resource path confinement. Also reviewed the actual six aliases
in instances.json (Prompt, WelcomeChain and four ShowFile copies). No deployment
or guest receiver behavior was exercised by this review.
