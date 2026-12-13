# Origin, Private Pilot Status, and Licensing

This repository remains a **private evaluation project** for M. Drake Stapleton until Drake explicitly chooses to publish it. Do NOT mirror, publish, or push this repository to any public forge or remote without explicit owner authorization.

## License Alignment (`Apache-2.0 WITH LLVM-exception`)

All first-party Omega Mandate sources are now aligned under the canonical `Apache-2.0 WITH LLVM-exception` license (`LICENSE`, SHA-256 `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2`) together with `NOTICE` reserving M. Drake Stapleton's nine trademarks (`AienOS`, `Aien`, `aienux`, `Interplane`, `Interplane Strand Exchange`, `Omega Helix`, `Omegese`, `HopBot`, and `Omega Studio`).

- **Zero AGPL-3.0 code remains anywhere in the tree:** The former `baseline/` directory (including `baseline/src/action.om`, `baseline/src/delegate.om`, `baseline/licenses/AGPL-3.0.txt`, and adapted evaluation copies) has been completely removed and replaced by fresh clean-room Pure-OM-2 modules under `Apache-2.0 WITH LLVM-exception`:
  - `src/action_clean.om`, `src/assert_clean.om`, `src/check_text_clean.om`
  - `mac/cocoa_names_clean.om`, `mac/cocoa_clean.om`, `mac/appkit_clean.om`, `mac/icon_clean.om`, `mac/ng.units`
- **Vendored Halo primitives (`vendor/halo/`):** Pinned at [vendor/halo/REVISION](vendor/halo/REVISION) under `Apache-2.0 WITH LLVM-exception` ([vendor/halo/LICENSE](vendor/halo/LICENSE), [vendor/halo/NOTICE](vendor/halo/NOTICE)). `ed_sign.om` is linked only into offline conformance and provenance tools, never into production runtime verifiers.
- **Vendored Omega libraries (`vendor/omega/`):** `chacha.om`, `json.om`, and `driver.om` from `omega-mv` at the revision in [PIN](PIN) (`Apache-2.0 WITH LLVM-exception`), plus RFC 8439 and Project Wycheproof test vectors ([RFC8439.NOTICE](vendor/omega/vectors/RFC8439.NOTICE), [WYCHEPROOF.LICENSE](vendor/omega/vectors/WYCHEPROOF.LICENSE), Apache-2.0).
- **Zero private secrets:** No real signing keys, operating credentials, password exports, or customer data belong in this repository. Public conformance fixtures are synthetic test values only.
