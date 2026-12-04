# 0.0.3 — Identity and access foundation (isolated candidate)
Owner direction: organize and establish V3 independently.
Base: 0.0.2 organization lab f5e76c083b283fd15d4f5aeed9c030588081fe95. Its build is still pending at staging; no merge or release.

## Implemented in this candidate
Central explicit organization permission policy, deny unknown roles by default. Existing organization methods resolve membership in the requested company inside the database transaction, then authorize an explicit permission; no caller role string used. Existing API preserved. Matrix tests added; existing SQLite scope tests remain applicable. Owner bootstrap and UI role switching are synthetic simulation only. They must not become real sign-in.

## Ordered acceptance gates
1. Verify 0.0.2, correct any regressions, preserve actual organization data; do not fork duplicate organization stores.
2. Verify the staged permission policy and existing cross-company rejection tests. Extend role assignments with branch and warehouse scopes; resolve ancestry from storage, deny absent grants, enforce on reads, writes and counts. One centralized policy contract, no screen-only security.
3. Decide threat model (O14) and local enrollment/authentication/session rules (O06); use reviewed platform-supported credential storage and established password hashing if passwords are chosen. Never ship test actor selection as authentication. Separate identity, company membership, role, device and session. No plaintext credentials or keys in Git.
4. Add session binding, expiry, revocation and audit; test stale/disabled actors, wrong device, wrong company, wrong branch, wrong warehouse and failures. Audit writes for accepted mutations share the transaction; no claim of tamper resistance without evidence.
5. Define offline authority with explicit limited grants and revocation behavior. Remote trust and production readiness stay separate gates.
6. Establish owner-controlled persistent APK signing before in-place upgrade delivery; no new package per future iteration. Verify upgrade retains organization data.
7. Deliver 0.0.3 only after scoped checks and actual APK install/upgrade; no commercial deployment or final technology approval before required review.
 
## Current limits
Only step 2 policy code staged, tests not run. Step 1 pending; don't trigger duplicate build. Existing demo database and 0.0.2 artifact unchanged. No modification to V2, platform or store. No paid service.
