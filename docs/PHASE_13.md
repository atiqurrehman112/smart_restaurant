# Smart Restaurant 1.1.0+11

This is a coordinated API, Web and Android update on `feature/free-cloud-deployment`.
Publishing a Git backup does not authorize deployment, a cloud build or signing.
The assistant is for menu discovery. **Table Services** still handles real waiter calls.

The conversation and quota patch follows the original 1.1.0+11 build.
Do not rerun its one-use Android workflow. A new APK needs a separately
approved higher build number, updated release checks and the existing signing key.

## What diners see

1. Open **Smart AI Waiter** from the round gold button. The chat fills a phone
   screen and floats at the bottom right on desktop. The camera tab and active
   checkout stay clear of the launcher. Choose English, اردو or Roman Urdu.
   The language chips set control labels and the default for the next reply.
   Clear Roman Urdu, Urdu script and English cues select the answer language
   for each message. Ambiguous replies use the last language. Previous bubbles
   retain their language. Menu text stays as published. Urdu uses right-to-left layout.
2. Try “chicken under PKR 900”, “۹۰۰ روپے تک چکن” or “900 rupay tak chicken”.
   Follow up with “compare them”, “what about the second one?” or “high protein”.
   Recommendations, comparisons and clarifying questions stay in the conversation.
   Use the sliders for optional **Preferences**. Previous constraints remain
   unless replaced, withdrawn or reset. Ingredient exclusions accumulate until
   you edit them manually or start over.
3. Review the matching live dishes, prices, sizes and base-serving information.
   Choose an available size where required, adjust portions and tap **Add to Cart**.
   The cart icon returns to the existing cart. Use its editor for extras and notes.
   No conversation can place an order or alter a price.
4. The budget applies to the current card selection in PKR before extras and
   charges. It is not a spending cap on the whole cart. Checkout still requires
   a valid table and a fresh server quote. Prices use integer paisa.

Use the arrows to page through recommendations inside the reply. Expand an
earlier reply with **View dishes**. **Minimize** keeps the conversation and
draft. **New conversation** resets the thread. **Close and clear chat** clears
and dismisses it. Neither action clears the cart. Chat retains at most 24 turns
in memory per customer. Logout, identity or restaurant changes and an app
restart clear it. Late responses cannot repopulate a cleared conversation.
The assistant reuses the signed-in customer's menu subscription. Availability,
prices and filters are evaluated locally on each menu update. Archived items,
unavailable sizes and foreign items are excluded. Cached or failed snapshots
are not offered as live results. If ordering is paused, adding is disabled.

Common greetings, identity questions, thank-yous, broad suggestions, simple
budgets, rankings and follow-ups such as “kuch aur” can be resolved locally. Try
“Assalam o alaikum”, “Ap ka nam kia hy?”, “Kuch acha suggest karo”,
“Haan” after an offer to compare, and “Doosra wala”. Only successful
provider turns can enter the next API history. No dish text is added to it.

### Refining a shortlist

- “Under Rs. 1000” sets a maximum of 100,000 paisa per selection. PKR,
  Rs., rupees, grouped thousands, two decimal places and localized digits
  are supported. The local parser matches whole requests so that a trailing
  restriction such as “without nuts” is never silently dropped by this shortcut.
- Chat shows at most four eligible dishes. Popularity results prioritize
  variety across categories. Price and nutrition sorts keep their order.
  **Discover more** advances to another group without cycling. It does not
  widen the budget or drop nutritional constraints.
- “Doosra wala dikhao” points to the second ID of the latest shortlist.
  The original order stays stable even if a new item appears first in the
  live catalogue. If the referenced dish is no longer eligible, the waiter
  explains that it cannot verify the selection.
- “Suggest something else” excludes the presented choices and cards viewed
  in that round. Dismissed IDs stay out of new recommendations until the
  conversation resets. Reopening a previous reply still checks the live menu.

These exact phrases need no model calls. Language detection uses common
words, so unusual transliterations and mixed-language sentences can be
ambiguous. The server interprets more complex requests within the existing
quota. Flutter always supplies the factual answer and resolves cards.

When none of the otherwise eligible items publish a requested ranking
metric, chat labels the suggestions unranked. It keeps every explicit
price, nutrition and ingredient restriction. A request for at least 20 g
of protein needs a verified value. Advanced filters retain strict matching.

## Conversation memory

The waiter keeps an ordered list of up to 24 recent selections separate
from the 24 displayed exchanges. The selected dish or combination, original
shortlist, size, course and current topic survive greetings, minimizing
the window and transcript trimming. The customer's active preferences keep
the spending cap, exclusions and nutrient limits. A new chat, closing the
window, changing accounts or changing restaurant clears private context.
Nothing is written to local storage or Firestore for chat memory.

The client captures the selection when a question is sent. Groq receives
only a [structural hint](API_REFERENCE.md) in addition to the existing
message history. It interprets the reference and can ask a short checked
question. Flutter fills the reply from current menu records when the
request finishes and again when the menu changes. The local fallback
builds the same plan from recognized concepts in English, Urdu and Roman
Urdu. It tolerates minor spelling errors without rewriting IDs or amounts.
It cannot reliably interpret unrestricted language. No second provider
call is needed. An unrecognized dietary edit needs clarification.

“What about its calories?” follows the chosen meal or the course just
discussed. Missing measurements are identified by item. A recorded zero
counts as a value. No protein classification threshold is assumed. “Make
it cheaper” uses a temporary ceiling one paisa below the current price.
“Replace the drink” locks the other item and size IDs and applies the
customer's original budget. Both operations change suggestions only.
Review the card before using the existing cart controls.

## Meal combinations

Try “a spicy dinner with a drink under Rs. 1500”, “Add fries” and
“Under Rs. 1600”. The existing interpreter can return separate meal
preferences. A local parser also recognizes common combinations and
budget refinements, including when the provider is unavailable or has
compressed a whole meal into one search term. Unknown restrictions need
clarification. No extra provider request is made to assemble the meal.

The current catalogue subscription supplies the components. Drinks and
starters or sides are recognized from category IDs and names. Desserts
and extras are excluded from mains. For new categories check this mapping
before publishing. Each course uses one portion and the least expensive
available size, displayed on the card. No optional extras are assumed.
The selection ceiling is the combined food subtotal before charges. It
does not limit the existing cart. Only the server can authorize checkout.

The planner checks the live restaurant, category, item, size and price.
It prefers explicit chilli or spicy wording on the main, with no guarantee
about heat. A less exact pairing is labelled. If the requested combination
does not fit, a main alone may be shown with a clear explanation.
Explicit nutrient limits require published values for every base serving.
Ingredient exclusions apply to every part. Missing details produce a
verification message. Check allergies with staff before ordering.

**Add Entire Meal** validates all lines against the same menu snapshot
and stages merges before updating the cart once. **Add to Cart** adds one
component. Using both intentionally adds the individual portion again.
Edit quantities or extras in the cart. There is no separate bundle price,
order type, Firestore schema change or automatic checkout.

### Diagnosing a reply

| Label | Interpretation |
| --- | --- |
| Groq | The API returned accepted structured preferences. Flutter matches current menu records. |
| Groq + local matching | The provider replied but supplied no separate courses. The app split the meal locally. |
| Local | A recognized follow-up, preference or shortcut required no provider call. |
| Local fallback | The app handled an unavailable, limited or unusable interpretation. Read any accompanying notice. |

Use the [API log fields](API_REFERENCE.md) to distinguish successful meal
interpretation from an API fallback. Logs do not establish which dishes were
available or which ones the customer saw.

## Publishing nutrition

Under **Admin → Menu Management**, add or edit a dish and expand
**Nutrition & allergens**. Use restaurant-approved values per **base serving**.
These values are not adjusted for portion size, add-ons or preparation changes.
Leave unknowns blank. No nutrition is seeded or estimated by the model.

The optional `nutrition` map on `restaurants/{rid}/menuItems/{id}` contains
only the following fields.

| Field | Accepted value | Filter |
| --- | --- | --- |
| calories | kcal | maximum |
| protein | grams | minimum |
| carbs, fat | grams | maximum |
| weight | serving grams, greater than zero | minimum |
| ingredients | up to 600 characters | keyword match |
| allergens | up to 300 characters | exclusion |

Numeric entries are finite, nonnegative and at most 10,000. An explicit zero
is different from an unknown. The API rechecks admin membership, restaurant
and category inside the write transaction. Older clients omit the map, which
preserves existing values on edit. An explicit empty map clears it. No bulk
backfill or security rule change is required.

Missing metrics exclude dishes from the corresponding filters and rankings.
Ingredient exclusions require both ingredient and allergen text and perform
literal, case-insensitive matching. They cannot detect synonyms, translations,
cross-contact or incomplete kitchen records. **Always confirm allergies with staff.**
Do not treat a result as medical advice or a safety certification.

## Expiration and release

A session without an open order expires after **10 minutes of inactivity**,
or **15 minutes** if the diner has an unsubmitted cart. The server measures
from the last accepted activity, initially the QR connection. The absolute
cap is still 120 minutes from connection by default. `TABLE_SESSION_MINUTES`
accepts an integer from 1 to 240 for new sessions. The earlier deadline wins.

Foreground taps, scrolling, key events and cart edits can send activity.
Ordinary input is coalesced for 20 seconds. Going from an empty to a nonempty
cart or back sends a prompt update. Quantity edits follow the ordinary limit.
The client sends
only the current session ID and a cart-present flag. The server checks ownership,
versions, status and expiry first and limits activity to 20 calls per UID per
minute. A fresh quote records a cart and successful submission clears the flag.
Passive checks, app resume and same-table resume requests grant no renewal.
Activity cannot revive an expired session or move its absolute deadline.

Both passive and activity requests use `validateTableSession`. On success,
the next passive check is due in 30 seconds for an active foreground session.
An unavailable session retries in 60 seconds. Background, disconnected and
terminal states have no periodic polling. Sign-in, foreground resume, explicit
refresh and deadlines can still trigger checks. A verified cart skips the
extra preflight before entering checkout. Checkout still refreshes the session,
and quote and submission each enforce it independently on the server.

At the idle boundary only a matching open order for that UID, session,
restaurant and table protects the diner from idle expiry. If the order closes
after the idle window, the next check releases the idle session immediately.
The hard cap, QR revocation and deactivation still end access. A fresh scan of
the current QR after expiry gives a new session ID. Requote any retained cart.
Old quotes and stale activity cannot authorize new orders or affect the new visit.

Authorization ends at the deadline even if every device is offline. The next
validation persists `expired` transactionally for that active record. No scheduled
cleanup, paid TTL, background worker or deletion is required.

Admin occupancy reads the assigned restaurant, tables, valid unexpired sessions
and open orders in one transaction. An active table is available only once
both counts reach zero. Pending, accepted, preparing, ready and served orders
hold it, including a served unpaid bill and a paid order awaiting completion.
Order processing and payment remain independent of the diner's expired session.
Rejected and cancelled orders are terminal and do not create outstanding bills.
Another valid diner continues to hold the table. Rotation and deactivation
invalidate access without rewriting financial records. Multiple diners may
still scan the same invitation. Occupancy does not grant access to their orders.

Visible admin overview and table screens refresh occupancy every minute.
Use Refresh for immediate confirmation. Counts are bounded to 200 tables,
1,000 candidate sessions and 1,000 open orders. An over-limit result fails
instead of showing partial availability. The queries use the existing
restaurant/status/expiry and restaurant/status/creation-time indexes. Individual
idle checks reuse the customer/status/creation-time index and fail closed above
100 open orders per customer.

After approval, update the API first, then Web and Android together. Older
records use `startedAt` when `lastActivityAt` is missing. Older clients cannot
signal browsing or local cart edits and may require a new scan after ten minutes.
No migration, new index or rules change is needed for the timeout correction.

## Groq boundary and cost controls

Both transports expose `interpretMenuRequest`. The server accepts a food
preference message of up to 300 characters from an authenticated guest or
verified customer. The conversational request also includes a language and
up to three prior successful user messages with the corresponding dialogue
intent and validated follow-up question. The server assigns roles and rejects
unknown fields, staff callers and some obvious personal details. Never include
contact information, secrets or medical history. User-entered text is shared
with a third party. The app stores no transcripts in Firestore and sends no
account, order, table, menu records or manual preference forms to Groq.

The server uses [GPT-OSS 20B](https://console.groq.com/docs/model/openai/gpt-oss-20b)
in JSON mode with an eight-second timeout and no redirects. The server
validates dialogue intents, optional ordinals and preference edits. Only
short questions passing a restricted vocabulary and language check can appear
as model text. Other phrasing falls back to localized prompts. Flutter supplies
factual answers from the current menu, keeping references by dish ID. The
model cannot supply prices, nutrition facts, image URLs or executable actions.
The message-only contract remains supported for earlier clients.
Groq's [published free limits](https://console.groq.com/docs/rate-limits) for
`openai/gpt-oss-20b` are 10 requests and 8,000 tokens per minute, 100 requests
and 200,000 tokens per day. Check the actual organization's limits before
rollout. A 30-day usage total cannot rule out bursts or other applications.

The original per-UID window rejected the fourth request within 60 seconds.
The revised endpoint admits eight per UID per 60-second window. An independent
Firestore transaction in `functions/waiter_quota.js` reserves space before
each provider call, even with multiple serverless instances.

| Scope | Maximum |
| --- | --- |
| Customer | 20 provider attempts per UTC day |
| Shared, rolling minute | 8 attempts and 7,500 estimated tokens |
| Shared, rolling 24 hours | 100 attempts and 190,000 estimated tokens |
| Shared, UTC day | Existing 100-attempt counter retained |

The shared `_operationLimits/ai-global` document stores timestamps, random
reservation IDs, token costs and a provider cooldown. The token estimate
uses serialized UTF-8 bytes, framing allowance and maximum output. Reported
Groq usage replaces the estimate. Missing usage or a failed reconciliation
leaves the reservation in place. Long messages, overlapping requests or other
customers can therefore exhaust the shared allowance before turn eight.
The new rolling ledger starts at rollout. Avoid overlap with the previous API
and check earlier provider usage. Only the provider sees organization-wide usage.

An endpoint throttle returns HTTP 429 with app details. A provider 429
returns a successful transport response with `state=limited` and a shared
cooldown from Retry-After (60 seconds by default). See [API errors](API_REFERENCE.md).
Check `limitSource` in structured API logs without recording messages or tokens.

Emulators never call Groq. Missing opt-in, a timeout or quota exhaustion leaves
manual filters usable. A small local parser handles simple price, dish and sort
phrases, including Urdu digits. Unsupported prompts keep current filters with
an explanatory notice. Natural-language interpretation can be wrong.
The assistant does not automatically retry a provider failure.

## Local validation

Use Node 22 and the project's Flutter 3.50 toolchain. See [demo setup](DEMO_GUIDE.md)
for dependencies and local staff. Use separate terminals for long-running commands.

```powershell
npm run emulators
```

```powershell
$env:FIRESTORE_EMULATOR_HOST='127.0.0.1:8085'
$env:FIREBASE_AUTH_EMULATOR_HOST='127.0.0.1:9099'
npm run seed:tables
npm run seed:menu
npm run seed:operations
npm run seed:hospitality
flutter run -d chrome --web-port=5001 --no-web-resources-cdn --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

```powershell
flutter run -d emulator-5554 --dart-define=FIREBASE_ENV=emulator --dart-define=QR_WEB_BASE_URL=http://localhost:5001
```

Run the suites sequentially in a fresh shell without demo service variables.
The backend tests use a separate disposable project. See [results](TESTING_REPORT.md).

```powershell
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze --no-pub
flutter test --no-pub --concurrency=2 -r expanded
node --test test/*.test.mjs
npm run test:security
npm run test:http
npm run test:vercel
git diff --check
```

## Release sequence after separate owner approval

1. Check the reviewed feature SHA, last good Vercel and Hosting releases,
   free quotas, privacy disclosure and eligibility for non-commercial Hobby use.
   Stop at a payment prompt. Leave main, signing credentials and cloud data alone.
2. For live AI, confirm the model is enabled on a free Groq project. In the
   existing **smart-restaurant-api** project keep the configured `GROQ_API_KEY`
   as a sensitive **Production only** server variable and `GROQ_ENABLED=true`
   in Production only. Do not copy or regenerate credentials for this UI change.
   No Preview, Development, client define, GitHub secret or source file gets the key.
   Keep the current Firebase variables. Without opt-in the local fallback remains.
3. Deploy the **API first** from the approved feature commit using Vercel's
   manual Create Deployment for Production. Keep root `functions`, Express,
   Node 22, `npm ci --omit=dev` and automatic Git deployments disabled.
   Confirm the SHA and `https://smart-restaurant-api-theta.vercel.app/health`.
   The new chat client sends a symbolic `focus` after the first selection.
   Earlier API versions reject this field. The newer API accepts both clients.
   A health response alone cannot prove token checks, Groq access or Firestore
   IAM. Test permission denial and approved customer requests separately.
   The old API rejects nutrition writes. No Firebase Functions, rules, indexes,
   IAM, billing or database migration is part of this release.
4. After approval, make a **fresh** Web build. Never publish emulator output.
   Verify the HTTPS origins and client configuration before the Hosting-only step.

```powershell
flutter build web --release --no-web-resources-cdn --dart-define=FIREBASE_ENV=production --dart-define=BACKEND=vercel --dart-define=API_URL=https://smart-restaurant-api-theta.vercel.app --dart-define=QR_WEB_BASE_URL=https://smart-restaurant-cfc8a.web.app
if ($LASTEXITCODE) { throw 'Build failed. Do not publish.' }
# Only after separate approval for Hosting
firebase deploy --only hosting --project smart-restaurant-cfc8a
```

5. **Hold Android builds for live web review.** Start a new chat and request
   “A spicy dinner with a drink under Rs. 1500”. Check the current menu total
   and source label. In sequence send “is this high protein”, “what about
   its calories”, “you suggested me before”, “make it cheaper” and “replace
   the drink”. Check that missing data is explained, the cheaper total is
   lower, and the swap preserves the main and side or explains why it cannot.
   Try a different carousel choice, then “iski calories kitni hain” and
   “مشروب بدل دیں”. Check the same selection and language. No order is needed.
   Live labels distinguish provider interpretation from local matching.
   Only after owner approval follow [the ARM64 runbook](ANDROID_UNSIGNED_CI.md).
   Verify free allowance and the unused `ci/phase13-arm64-11` ref. Check the
   unsigned digest, package, ABI, version and plugin registration. Use only
   the original owner identity locally after signing approval. Verify the
   public certificate and test an in-place upgrade on a compatible device.
   Never reuse a previous build's pinned signing wrapper or uninstall a debug app.
6. Verify all three languages, no-data and quota states, price changes, cart,
   QR rotation, multiple diners, expiry during service and bill completion
   using approved test data. Publish verified nutrition only with restaurant
   authorization. This checklist does not authorize live test orders.

For a chat rollback restore the previous Hosting version before reverting
an API that accepts `focus`. For a provider outage disable the Groq switch
and manually redeploy the approved API only if authorized. Keep the
nutrition-aware API in place for installed clients. If a full backend rollback
is necessary, pause menu edits first because older writers can drop nutrition.
Never reset the database or replace the signing identity during rollback.
