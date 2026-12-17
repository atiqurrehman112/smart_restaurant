# Security model and local audit

## Smart AI Waiter

Only authenticated customers can request interpretation. The Groq secret
belongs exclusively to the verified Vercel production environment. Never log
messages, provider bodies or headers. Use manual filters for private searches.
Chat sends the current user message and up to three preceding successful
messages with controlled intent and question fields. These are untrusted
inputs. The server constructs roles and enforces the same authenticated
request limits for both chat and legacy clients. Never send a menu, profile,
cart or order payload. The adapter accepts bounded preference edits, dialogue
intents, ordinal references and short vocabulary-checked preference questions.
The client builds all factual replies from the current authorized menu.
Chat memory is cleared on identity or restaurant change. Provider processing
of submitted text is separate from local chat retention.
The model cannot alter orders, cart, table access, nutrition, payment or
permissions. See [limits, privacy and fallback](PHASE_13.md#groq-boundary-and-cost-controls).

## Trust boundaries

Development requires FIREBASE_ENV=emulator and the demo-smart-restaurant project. A missing or invalid mode stops startup. The selected backend, Auth and Firestore are configured before repositories start. Web Auth is connected before persisted-session restoration. The debug manifest permits local HTTP. Android emulation defaults to 10.0.2.2. An explicit override accepts only USB loopback or canonical private IPv4 in Android emulator-backend mode. Web stays on localhost. Do not share the emulator suite publicly. Anyone with network access to administrative emulator APIs may have control over local fixtures.

The production registration is preserved. A named development app uses demo credentials. Messaging is disabled and the Android build excludes the legacy push provider. Guarded Chrome tests distinguish blocked production service domains from Firebase SDK downloads. Keep locally generated links, test passwords, membership fixtures and emulator data under ignored paths. Do not log raw requests, private feedback, order notes, password reset actions or QR links.

## Authorization

- A registered diner verifies an email. Anonymous diners can order and earn to their UID. Linking preserves ownership. Review and reward redemption require a verified registered account.
- Users can create, get and update their own limited profile. Rules validate keys, email and server times. No role field is accepted.
- Trusted claims identify the staff role, restaurant and staffVersion. The active server membership must match. Mutations recheck membership inside the transaction. Use Staff Management to disable access so rules see the membership change immediately. A stale token alone cannot authorize staff access. Self membership metadata remains readable for blocked-state recovery.
- The callable entry point checks Auth for disabled and deleted accounts, including customers. This adds one Auth lookup per authenticated call. Firestore direct customer reads still follow the valid token and rules until token expiry. Auth-console-only disabling cannot replace membership revocation.
- Admin handles configuration, private reviews, payment and completion. Waiters accept/serve, fulfil and assist. Kitchen sees restricted tickets only. Only an active admin can assign an existing verified employee account using its exact UID and email. The role is limited to waiter or kitchen. New account creation in Staff Management remains emulator-only. The initial protected admin requires the separate [owner CLI](PRODUCTION_SETUP.md). Customer rules reject accounts with a staff membership even while older customer tokens exist.
- QR references have 256 random bits. Only the digest is stored. Rotation revokes the prior code and active session versions. Deactivation changes authorization versions. Reactivating restaurants must also increment the restaurant version in reviewed maintenance. Sessions default to 120 minutes. No client-side timer is an authorization check.
- Orders accept validated selections, a quote and a UID-bound retry key. Server transactions recheck the live session, menu, current price and quantities. Limits include 30 lines, 100 portions, 1–20 per line and 240 characters per line note. Only served orders can be marked paid. Completion needs a matching receipt. Repeated transitions and payments cannot duplicate history or sales.
- Assistance permits eight creation calls per UID per minute and one active request per type/session. Review and redemption limits are ten and twelve respectively. Review eligibility requires ownership and a matching completed paid order. A deterministic earning entry prevents double credit. A pending redemption lock and a payload-bound retry preserve the balance. Staff can fulfil an existing reward after policy changes.
- Trusted events commit with domain changes. Customers read their own notifications. Role audiences require active matching membership. Clients can only update their own server-time receipt or scoped cursor. The inbox is bounded to 50.
- Direct protected writes are denied. Storage is deny-all. Unmatched paths, retry maps and raw QR records stay private. See [rules](../firestore.rules) and [callable wrappers](../functions/index.js).

## Phase 9 findings

| Finding | Change and regression |
| --- | --- |
| Any signed-in account could read active restaurant metadata, including unverified or out-of-scope staff. A customer could read a closed restaurant's reward policy. | Require a dining customer at an active restaurant or an authorized member. Limit policy staff reads to the assigned admin. Test unverified, stale, foreign and closed cases. |
| The app bounded order, projection and staff queries, but database rules allowed larger lists. | Enforce 100-document caps and test missing, 101 and 100 limits. |
| The callable disabled-account lookup only covered staff. | Apply it to customers and reject a disabled customer's quote and assistance with an existing token. |
| A reward whose item was available inside an archived category could still be configured or debited. | Read the category and its restaurant in the same transaction as policy activation or spending. Regression asserts zero debits. |
| A local helper could overwrite an existing staff record. Older QR tests rotated ordinary dining invitations. | Create only a missing helper, reject changed access, and use marked QA tables. Test repeat setup, collisions and disabled membership. |

## Review before broader use

Audit dependencies in both npm lockfiles and examine Flutter advisory output. Emulator tests do not replace a production access review, abuse testing or independent dependency review. Recheck App Check, rate limits across accounts, least-privilege IAM, backend logs, retention, data deletion, backups and incident response. See the [release checklist](DEPLOYMENT_GUIDE.md).
