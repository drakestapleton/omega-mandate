# Private service profiles

## Where authorization lives

Mandate records what the owner authorized before an effect. The service checks the exact prepared action against the active occurrence, the currently allowed actor, the rule version, hold state, service scope and applicable evidence. Presenting an access lease never substitutes for that authorization. The extra intent and result messages are private tests. They are not part of Halo's public protocol.

The implementation uses [Halo](../vendor/halo/REVISION) with an isolated test audience. It reproduces the signed OMEN01 challenge and submission and verifies the actual LABS witness with the supplied Halo solver and admission policy. The test uses Halo's Base profile and a fixed example clock. Existing credits, prefix use, active leases, previous strikes and previously consumed service nonces start at zero. The local journal blocks a second admission of the occurrence. This tests one isolated transcript. No network service, production identity, live nonce store or multi-node replay test is involved.

## Exact authenticated bytes

The synthetic example is in [attestations.om](../src/attestations.om). Fields are little endian. Ranges include their first byte and exclude their last. Test principals are deliberately public and anyone can reproduce them. Never trust these identities outside the private conformance test.

| Bytes in the 821-byte example | Verification |
| --- | --- |
| 0–117 | OMEN01 challenge response. Service signs the actor public value and challenge body under the Halo challenge domain. |
| 118–308 | OMEN01 submission with 45 witness bytes, no reward increment and no promotion. The example droid signs the body. |
| 309–500 | 192-byte OMPR01 certificate. The example owner binds the actor and the declared layout. |
| 501–692 | 192-byte OMHLV1 lease. The example service binds actor, issuer, validity, Base lane and quota. |
| 693–756 | Owner signs the 32-word canonical request followed by SHA-256 of bytes [0,501). |
| 757–820 | Service signs the same normalized action followed by SHA-256 of bytes [0,757). |

Messages have the named domain, one zero byte and the indicated body. See [profile.om](../src/profile.om) and [verify.om](../src/verify.om). The proof-of-membership fixture separately binds an issuer, a fixed reader, one yes/no fact, a purpose, a local actor identifier and a challenge to the exact request. The reader learns that actor reference. This is a scoped signed claim, with no claim to anonymity or zero knowledge.

The analyzer checks the decision again at service acceptance. The only available credentials belong to the first example generation. A replacement needs a fresh credential. The fixture refuses to silently issue one. A pause before service acceptance invalidates the old grant. A pause after acceptance still allows recording the original result.

## Independent verification

The [test generator](../tests/profiles/generate.om) operates on fixed public byte counters. The pinned compiler and Mac compiler reproduced the same bytes. Only the generator links the fixture signer. As a second implementation, OpenSSL verified each Ed25519 signature on messages reconstructed from the emitted request journals and frame offsets. Appending one byte to each message must fail. The output is filed with the release.

The signing example has no secret, trusted key storage or authenticated connection. No production action uses it. A real deployment requires independent origin and issuer validation, isolated approval and confirmation channels, a durable provider-side occurrence store, verification against independently held keys and new challenges. See [RFC 8032](https://www.rfc-editor.org/rfc/rfc8032.html) and [OWASP transaction authorization](https://cheatsheetseries.owasp.org/cheatsheets/Transaction_Authorization_Cheat_Sheet.html#28-system-should-check-each-transaction-execution-and-make-sure-it-has-been-properly-authorized).
