# Security

[Português (Brasil)](SECURITY.pt-BR.md)

AXION 0.2 is experimental. Run untrusted code in an isolated process with CPU, memory, and time limits. The C ABI requires valid pointers from the caller. Alignment and bounds checks do not validate the process's memory mappings.

To report a vulnerability, use the repository's private security reporting channel when enabled. If it is unavailable, contact the maintainers through an established private channel. Avoid posting exploitable inputs in public issues.

Include the version, platform, reproduction command, and observed impact. Protect sensitive data and share minimal reproductions.

## Local review of mutable calls

The type-checking path, pointer passing, ABI range validation, and precondition checks were reviewed. Calls with exclusive parameters are rejected in contracts, loop bounds, and reduction terms. This prevents an observation from changing memory during its evaluation.

Tests cover conflicting borrows, incompatible dimensions, false preconditions, and overlapping ranges in a C call. The overlap test checks that the result and memory remain intact when the input is rejected. Failures during execution can leave earlier writes visible.

This local review does not replace an independent audit. The validity of addresses supplied by the ABI and the safety of generated code remain areas for external review.
