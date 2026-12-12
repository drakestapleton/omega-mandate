# Source origins and reuse

This is a private evaluation package for the owner. Omega Mandate is a working name. No repository was created or published. The new evaluation material was written with Codex for this review. The following existing sources retain their own notices.

| Path in this package | Source | Changes |
| --- | --- | --- |
| src/action.om | omega-mv at 6c562dd1, seed/authority/action.om | None. The identical SHA-256 also appears at ecb9ee4. The file identifies AGPL-3.0-only. |
| src/delegate.om | omega-mv at 6c562dd1, seed/authority/delegate.om | In the experimental unit, the local variable called at was changed to ix because it is reserved in OM2. A note records the edit. The file identifies AGPL-3.0-only. |
| src/reserve.om | omega-mv at 6c562dd1, seed/authority/reserve.om | None. The stock dimensions represent cents and occurrences in the separate experiment. |
| src/cocoa-names.om and src/cocoa.om | omega-browser at e2c5f3e, mac/om/omega_browser.om | Native AppKit helpers extracted and adapted to the demo. Browser navigation and web execution are excluded. |
| units/ng.units | omega-mv at 6c562dd1, seed/ng/ng.units | Verbatim compiler part manifest. |
| units/omega-harness.PIN | omega-harness PIN | Compiler revision and Linux compiler hash used by the tests. |

The original Omega Browser unit used for the extraction has SHA-256 `eac4e2f87ab2c56ddba5c468439cede5f2579f2536a7b37f5c0d820b53066ce3`. See [versions.txt](receipts/versions.txt) for full revisions and the before-and-after hashes of the authority sources.

The [licenses folder](licenses/) contains the original Omega Browser license and notice, the original omega-mv license and notice and the GNU Affero General Public License version 3 text. The text was obtained from the pinned omega-mv source at src/source-aware/vendor/LICENSE. The assembled units incorporate their corresponding fragments and the demo application incorporates the authority action code.

Before any distribution, resolve the file-specific license terms, trademarks and intended licensing for the combined work, obtain the required approvals and preserve the appropriate notices and source access. Do not assume that a repository-level license overrides a different file header. No rights determination or public distribution is included in this review.
