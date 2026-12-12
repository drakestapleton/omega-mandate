# Owner transfer rehearsal

**Keep 1Password authoritative.** Only public examples are compiled into this test. The program exposes no import path for a personal file and no text field for a credential. A droid has no role in moving the owner’s records.

## Which route to qualify

1Password describes a direct Credential Exchange path on iOS and also describes the desktop export formats. The [1PUX format](https://support.1password.com/1pux-format/) is an unencrypted archive. Do not hand one to a model, copy one to this workspace or create one to run the pilot. Follow [1Password’s transfer documentation](https://support.1password.com/export/) to check supported routes before any future migration decision.

My recommendation is to qualify an owner-to-owner credential provider transfer first. [Apple’s export manager](https://developer.apple.com/documentation/authenticationservices/ascredentialexportmanager) and [import manager](https://developer.apple.com/documentation/authenticationservices/ascredentialimportmanager) describe the platform handoff. The real extension, platform capability, device authorization, negotiated versions, provider interoperability and secure record storage remain untested. Never infer support for a passkey from a successful login example.

## What the button runs

**Accounts → Create examples → Check exchange** uses a fixed subset of the [FIDO Credential Exchange Format 1.0 proposed standard](https://fidoalliance.org/specs/cx/cxf-v1.0-ps-20250814.html). This is a format rehearsal. No Apple or 1Password API runs. The protocol that protects a live transfer is separate work.

The in-memory header describes one example account, two collections and three items. Each collection links to distinct item identifiers. Two items are scoped logins and one is a note. The reader validates object shape, decoded key names, exact field types and values, origin, collection links, uniqueness, version and the closed list of example subjects. It maps each supported symbol into the exercise’s normalized fields. The same item number in two different source vaults remains distinct.

The return check opens the three sealed test records, compares their fields to that projection, emits a canonical document from the recognized vocabulary, reads it again and compares the result. The two orders differ. Reordering keys in an otherwise supported document also succeeds. A new field, repeated known key, missing item, changed scope, unsupported credential, damaged envelope or unrecognized value blocks the batch. Unchanged output buffers are checked after rejected inputs. A real importer would require much broader semantics, safe handling of unknown data, independent source and destination authentication and a per-item exception report.

The sample file uses a public deterministic fixture. It cannot protect secrets. The three successes and ten exclusions were selected to exercise cases. They say nothing about the fraction of a person’s vault that would migrate.

- [Public test values](../src/exchange-values.om), [reader and return check](../src/exchange.om), [test cases](../tests/exchange.om)
- [Inventory](../src/inventory.om), [sample-only record envelope](../src/capsule.om), [refusal tests](../tests/capsule.om)

The first release decision requires a separately authorized transfer with a supported provider and a tested reverse route. Until then, leave unsupported categories and all real credentials in the current manager.
