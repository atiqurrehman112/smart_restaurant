# Smart Restaurant API v1

All 27 Firebase exports in functions/index.js and the Express adapter in functions/api.js call the same eight factories in functions/services.js. Each operation below uses POST /v1/{exactName}. Only GET /health is public and returns {"ok":true} for process liveness. Browser OPTIONS is a transport preflight. No seeds, background jobs or database administration routes exist.

Send Content-Type application/json, Authorization Bearer followed by a current Firebase ID token, and a single JSON object such as `{"data":{}}`. Keep credentials out of URLs. Success returns HTTP 200 with `{"result":{...}}`. Errors have an error object with status (e.g. FAILED_PRECONDITION), message and optional details such as reason or a session switch challenge. Protocol errors include 400 malformed, 401 invalid token, 403 forbidden, 404 unknown, 409 conflict, 413 oversized, 429 limited, 500 internal and 504 deadline. Express applies a shared process limit of 600 requests per minute before authentication. An interrupted response can mean a committed transaction. Check authoritative state before repeating it.

The [Vercel entry](VERCEL.md) serves the same paths directly, without an /api prefix. Each warm worker has a separate request counter. Persistent limits and transaction checks remain in the services.

## Reading the inventory

- C means anonymous or verified customer. V requires a verified registered customer. A, W and K mean verified admin, waiter and kitchen with current versioned staffMembers membership in the assigned restaurant. UID is always derived from verified auth. A target UID is never the actor.
- T means a Firestore transaction. R means reads. Rate checks separately use _operationLimits. Staff transactions recheck membership. Admin changes may also write auditLogs. Menu, settings and loyalty account paths are children of restaurants. All use firebase-admin Firestore and shared HttpsError types. The local wrapper checks Auth account existence. HTTP uses Admin verifyIdToken with revocation and disabled-user checks. Only the staff account operations also mutate Auth.
- Each row gives inputs, returned result fields, primary collections and retry semantics. No notification unless stated. Order events create notifications for the owner and restaurantNotifications for admin, plus waiter for submitted/accepted/preparing/ready/served and kitchen for accepted/preparing/ready. Assistance and redemption events reach owner, waiter and admin. Earn/unlock events are private. Deterministic IDs and writes in the same transaction prevent duplicate notifications.
- Session means status, serverNow and nullable session with table, restaurant, validUntil (current deadline) and expiresAt (hard cap) in epoch milliseconds. Draft lines contain itemId, quantity, optional sizeId, addOnIds and notes. Monetary values are integer paisa.

| Operation and purpose | Role | data fields | result | Storage and retry behavior |
|---|---|---|---|---|
| createRestaurantTable · add | A | label,capacity,active | tableId | T restaurants,tables. Refresh first, new ID per creation |
| updateRestaurantTable · edit | A | tableId,label,capacity,active | updated | T restaurants,tables. Inspect current version before repeating |
| rotateTableQr · replace invitation | A | tableId | reference,tableId,version | T tables,restaurants,tableQrReferences. Never replay automatically, revokes prior QR |
| connectTableSession · scan/resume | C | reference,requestId,optional replaceSessionId and hasCart | Session,resumed | T tableQrReferences,restaurants,tables,tableSessions,orders. Same table resumes without extension, switching requires confirmation. Rescan after expiry with a fresh requestId |
| validateTableSession · restore or report activity | C | {} for passive check or both sessionId and boolean hasCart | Session | T tableSessions,tables,restaurants,orders. Records observed expiry once. Only valid current-session activity updates the server clock for 10 or 15 idle minutes. Do not replay ambiguous activity |
| endTableSession · disconnect | C | sessionId | Session | T tableSessions. Only matching session |
| revokeTableSession · invalidate | A | uid,sessionId | revoked | T tableSessions. Refresh before retry |
| listRestaurantTables · overview | A | none | restaurant,serverNow,tables,sessions | T restaurants,tables,tableSessions,orders. Each table includes activeSessions and openOrders |
| saveMenuItem · publish/edit | A | id,categoryId,name,description,priceMinor,imageAsset,preparationMinutes,available,featured,popular,chefSpecial,archived,options,optional nutrition | saved,id | T menuItems,menuCategories,menuMetadata. Same ID replaces, revision advances |
| saveMenuCategory · organize | A | id,name,sortOrder,archived | saved,id | T menuCategories,menuMetadata. Revision advances |
| saveOrderingSettings · charges | A | enabled,chargesMinor,currency | saved,id | T orderingSettings,menuMetadata. Revision advances |
| interpretMenuRequest | C | message (1–300 characters), optionally both language and turns | state, optional filters and dialogue fields | T _operationLimits. One provider attempt at most per invocation. No automatic retries |
| createCheckoutQuote · price draft | C | restaurantId,sessionId,lines,instructions | quoteId,restaurantId,restaurantName,tableId,tableLabel,sessionId,items,instructions,subtotalMinor,chargesMinor,totalMinor,currency,expiresAt,serverNow | T session,table,restaurant,menu,orderingSettings,_checkoutQuotes. New quote, no order |
| submitOrder · place | C | quoteId,key | order | T reprice as above, _orderRequests,_orderCounters,orders/statusHistory,operationalOrders,restaurantDaily. Same UID/key and quote return original. Submitted event |
| getOrderOutcome · recover | C | quoteId,key | state,order if confirmed | R _orderRequests,orders. Repeat same intent |
| transitionOrder · advance | A/W/K | orderId,requestId,from,to,reason | applied,orderId,status | T _staffActions,orders/statusHistory,operationalOrders,restaurantDaily,restaurantPayments. Key bound to action even for no-op. Status event. Completion checks loyaltySettings, writes eligible loyaltyAccounts,loyaltyTransactions,restaurantLoyaltyStats and earn/unlock events |
| confirmRestaurantPayment · record counter payment | A | orderId,requestId,method,note | applied,orderId,status | T _staffActions,orders/statusHistory,restaurantPayments,operationalOrders,restaurantDaily. One payment per served order, same key on retry. Payment event |
| getOperationsContext · business day | A/W/K | none | restaurantId,name,timeZone,currency,today,serverNow | R restaurants. Repeatable |
| saveOperationsSettings · set zone | A | timeZone | saved | T restaurants,_orderCounters. Locked after ordering |
| inviteRestaurantStaff - assign existing verified employee | A | uid,email,role (waiter or kitchen) | state assigned or unchanged | T staffMembers,auditLogs plus Auth revocation and merged claims. Inactive reservation, identical retry after two minutes if interrupted. Local-only alternative displayName,email,role creates an emulator account and returns uid,passwordResetSent |
| setStaffAccess · disable/change role | A | uid,role,active | updated | T staffMembers before/after Auth revocation, claims and account change. Refresh before repeating, version advances |
| createWaiterRequest · assistance | C | restaurantId,sessionId,type,message,key | requestId | T session,table,restaurant,_assistanceActions,_assistanceLocks,waiterRequests. Same key per intent, requested event |
| updateWaiterRequest · acknowledge/resolve/cancel | A/W or C owner cancel | id,to | applied | T waiterRequests. Same state no-op, change event |
| submitCustomerReview · private feedback | V | orderId,overall,ratings,comment | reviewId | T orders,restaurantPayments,reviews,restaurantReviewStats. One matching fingerprint per order |
| saveLoyaltySettings · configure | A | enabled,requiredStamps,minimumTotalMinor,rewardName,description,menuItemId | saved | T menuItems,loyaltySettings. Policy version advances |
| redeemLoyaltyReward · spend | V | restaurantId,sessionId,configVersion,key | redemptionId | T session,table,restaurant,menuItems,loyaltySettings,loyaltyAccounts,loyaltyTransactions,_redemptionAttempts,_rewardLocks,rewardRedemptions,restaurantLoyaltyStats. Same key per intent, redeemed event |
| fulfilLoyaltyReward · deliver | A/W | id | applied | T rewardRedemptions,restaurantLoyaltyStats. Fulfilled once, event |

See the [Phase 13 guide](PHASE_13.md) for units, validation and quotas.
The waiter returns state ok with a subset of term, avoid, budget (PKR),
calories, protein, carbs, fat, weight and sort in filters. The other states
are clarify, limited and unavailable. No nutrition data or recommendations
are stored by this endpoint.

| Condition | Response |
| --- | --- |
| Application waiter throttle | HTTP 429 or callable resource-exhausted. Error details carry `source=app`, `reason` (user-minute, user-day, global-minute or global-day) and `retryAfterSeconds`. The separate Express process guard can also return 429 without details. |
| Upstream 429 or active shared cooldown | HTTP 200 result with `state=limited`, `source=groq` and `retryAfterSeconds`. No automatic replay. |
| Provider disabled, timeout or connection failure | HTTP 200 result with `state=unavailable`. Local menu tools remain available. |

Express adds `limitSource` (app or groq) to its completion log when limited.
Only the latter indicates a known provider throttle or its cached cooldown.

For HTTP 200, the API now logs only the allowlisted interpretation outcome
as `waiterState` alongside the usual operation, status, timing and optional
limit source. No messages or dish IDs are logged. `ok` means the server
accepted structured model output. `clarify` means it could not use that
output. `unavailable` includes disabled, missing or unreachable providers.
A 200 alone cannot establish model usage. Local shortcuts and client cooldown
responses generate no HTTP request. The in-memory Flutter turn distinguishes
Groq, local shortcut and fallback. A simple known term can still resolve
locally if a valid model response asks for clarification.

Message-only clients retain the original response. Chat requests include
`language` (`english`, `urdu` or `roman`) and `turns` (zero to three preceding
user messages, oldest first). Each turn contains `message`, `intent` and an
optional validated `question`. The server constructs chat roles. A client
cannot supply system instructions, assistant prose, dish records or actions
as additional fields.

When a recommendation is in focus, a chat client can include an optional
`focus` alongside `turns`. Example for the second meal in a carousel

```json
{"kind":"main+drink","selected":2,"part":"whole","previous":true,"topic":"protein"}
```

`kind` is one of `dish`, `main`, `main+drink`, `main+side` or
`main+drink+side`. The one-based selection is bounded to 1–4. The boolean
`previous` indicates another selection exists. `part` identifies the whole,
main, drink or side. Optional `topic` is a metric key. No menu ID or value
belongs here. These hints grant no authority.

With focus, a `details` reply can contain a validated `followUp` instead of a
new search. For example

```json
{"intent":"details","followUp":{"operation":"inspect","part":"drink","metric":"calories"}}
```

Operations are `inspect`, `recall`, `cheaper` and `replace`. Only inspection
takes a metric (protein, calories, carbs, fat, weight or price). Replacement
requires a single course. The optional boolean `previous` targets the prior
distinct selection. A plan cannot include filter edits, meal generation or
free-form facts. Flutter resolves the references locally. Update the API
before publishing a client that sends `focus` because older servers reject
unknown request fields. Existing clients can continue omitting the field.

A successful conversational reply includes `intent` (greet, identity, recommend, details,
compare, alternative, clarify, thanks or boundary), `filters` (changes only),
`remove` (explicit withdrawals, never exclusions), `position` (0 for no
ordinal or 1–4 for a previous pick) and `question` (short preference question
or empty). Flutter resolves dish IDs and facts from the live menu. Nothing in
this response authorizes a cart mutation, order, table session or payment.

For a conversational recommendation or alternative, an optional `meal` object
describes a main with a drink, side or both. A component is a short English
keyword or `any`. Omit an unrequested course. The optional `spicy` flag is
boolean. The only accepted fields are `main`, `drink`, `side` and `spicy`.
The ordinary budget in `filters` applies once to the entire combination.

```json
{"state":"ok","intent":"recommend","meal":{"main":"any","drink":"any","spicy":true},"filters":{"budget":1500},"position":0,"remove":[],"question":""}
```

Express records `waiterMode=meal` for validated structured meal responses.
The existing `waiterState=ok` indicates successful interpretation only.
The server never receives a final match count or the customer's local
selection through this operation. Older replies can still be separated
into courses by the app. No new endpoints, permissions or quotas are needed.

Options contain id,name,kind,priceDeltaMinor,available. Assistance types are waiter,water,bill,other. Ratings can include food,service,cleanliness,ambience. Payment methods are cash,card_counter,other. Waiters can accept or serve. Kitchen can start preparation or mark ready. Admin can perform those steps, reject pending or cancel eligible unpaid orders with a reason and complete paid served orders. See [schema](DATABASE_SCHEMA.md) for relationships.

No callable needs a deployed trigger, Storage, scheduler, extension, phone authentication or FCM. The Firebase Functions library remains installed for local callable registration and typed errors. App Check is not enforced by Express. Cloud staff assignment requires an exact existing verified account. The account creation variant is emulator-only. The first administrator is provisioned outside the API. See [operator guide](PRODUCTION_SETUP.md). See [rollout constraints](FREE_CLOUD_DEPLOYMENT.md).
