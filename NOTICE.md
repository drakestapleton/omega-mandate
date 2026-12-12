# Origin and use

This is a private evaluation project for Drake Stapleton, developed with Codex. No public license decision for new work has been made. Retain file notices, source and applicable license texts. Do not publish the private package or infer a license from its working name.

- The original proposal, source and Lean files are preserved under `docs` and `baseline`. The [earlier attribution](baseline/ORIGINS.md) applies to the original evaluation. The project now has a separate Git history. The original sources include AGPL-3.0-only authority components and adapted Omega Browser AppKit calls. See [original licenses](baseline/licenses/).
- The Halo source at [the pinned revision](vendor/halo/REVISION) supplies unchanged `src/halo_enroll_policy.om`, `src/halo_science_shard.om` and selected `src/crypto` components. `ed_sign.om` is linked only into the isolated conformance generator. The runtime links verification only. File headers, [license](vendor/halo/LICENSE) and [notice](vendor/halo/NOTICE) apply. Source inclusion does not establish protocol or hardware qualification.
- No private signing material, operating key, account identifier, password export or customer data belongs in this project. Public conformance fixtures are for tests only.

The discovery pass covered the local workspace, the Spark Git and store inventories, active claims, Omega authority and storage code, Halo, the browser, droid and ledger projects. No existing Mandate project was advertised. The older action library leaves durable transactions and external effects to the caller. The new application adds the domain-specific admission, accounting and recovery workflow. Reuse the pinned compiler and original code rather than duplicating an authentication service.
