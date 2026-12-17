# System architecture

Smart Restaurant connects a diner's phone or browser to the restaurant's service team. The aim is to replace handwritten tickets while keeping the diner informed and keeping prices, staff authority and payment records under restaurant control.

## Application boundaries

| Layer | Responsibility |
| --- | --- |
| Flutter 3.50, Dart 3.14, Material 3 | Android and responsive web shells, forms, accessible controls and a shared charcoal and gold theme |
| lib/core | Explicit environment validation, named Firebase initialization, service endpoints and theme |
| lib/features/auth | Auth repository, recovery of partial profiles, verification, same-UID linking, session host and guarded routes |
| customer, catalog, cart | In-memory, owner-scoped selection and notes. Live menu snapshots provide estimates and availability. Licensed photos are local. |
| smart_waiter | Customer-scoped chat, contextual questions, optional preferences and inline cards from live menu records. Only explicit customer selections enter the existing cart controller. |
| tables | Invitation parsing, opt-in camera, paste fallback, table editor, printable PNG and coalesced session checks |
| orders, management | Quote, durable retry pointer, tracking, restricted queues, membership gate, staff, analytics and manual payment |
| notifications, hospitality | Private read markers, foreground alerts, table assistance, feedback and the stamp wallet |
| Firebase | Authentication, Firestore listeners and rules. Storage is closed. |
| Node.js 22 | Shared operations behind local Firebase callables and Express on Vercel. Only the validated production server can opt into Groq. |

[Phase 13](PHASE_13.md) separates table authorization from occupancy. Expiry
blocks a diner immediately. Open orders still hold the table until staff finish
service. Admin views derive both counts in one restaurant-scoped transaction.

The customer controller owns a bounded in-memory conversation. The floating
window and full-screen view use one customer-gated route. A minimized request
can complete in memory. Reset and identity changes invalidate old responses.
The shared backend interprets a turn without receiving the catalogue. Flutter
resolves comparisons and prior selections by ID against the existing menu
subscription. Cached records cannot power an Add to Cart action in chat.

Repositories separate services from widgets. Controllers use ChangeNotifier and scoped widgets. UID or privilege changes invalidate private routes, subscriptions and cart contents. Binding a guest to an email retains the UID. Logging out without linking can lose access to an anonymous identity. A cart is intentionally lost on reload. A pending checkout pointer survives so the same customer can check its outcome.

## From scan to service

1. The scanner or web invitation parser accepts only the configured origin, path and version. The reference is random. The backend compares its digest with the current active version. A scan alone cannot prove physical presence.
2. A same-table connection resumes its fixed expiry. Switching requires confirmation against the existing session ID. The server checks status, ownership, expiry, restaurant and table versions for protected operations. A timer refreshes presentation and shares an in-flight validation.
3. The customer selects live dish IDs and options. The server calculates integer paisa and issues a short-lived quote. A changed total requires confirmation. Order creation atomically consumes the quote, assigns a number, snapshots prices and creates history, projections, metrics and notifications.
4. Waiter or admin accepts. Kitchen or admin prepares and marks ready. Waiter or admin serves. Admin records money received at the counter and completes the order. Terminal rejection and cancellation require reasons. The customer watches real timestamps.
5. Completion creates an eligible stamp in the same transaction. A review is private. Redemption spends stamps against a policy version and creates a separate fulfilment task. Assistance follows requested → acknowledged → resolved independently.

## Callable map

| Service | Callable entry points |
| --- | --- |
| Table operations | createRestaurantTable, updateRestaurantTable, rotateTableQr, listRestaurantTables, connectTableSession, validateTableSession, endTableSession, revokeTableSession |
| Catalogue | saveMenuItem, saveMenuCategory, saveOrderingSettings |
| Checkout | createCheckoutQuote, submitOrder, getOrderOutcome |
| Staff and service | transitionOrder, confirmRestaurantPayment, getOperationsContext, saveOperationsSettings, inviteRestaurantStaff, setStaffAccess |
| Hospitality | createWaiterRequest, updateWaiterRequest, submitCustomerReview, saveLoyaltySettings, redeemLoyaltyReward, fulfilLoyaltyReward |

The callable wrapper checks account existence and disabled state. Each service validates its actor, inputs and business rules. The UI never supplies the acting role. Reads use scoped listeners and bounded queries. Operational queues omit financial and customer identity fields. Notifications are written transactionally to private or role audiences. Deterministic IDs keep retries quiet. The foreground adapter can play optional system sounds and never contacts FCM.

## Design choices for discussion

- A status update can race with another device. A transaction reads current state, membership and retry metadata before writing. Invalid prior states fail safely.
- Separate projections keep the kitchen from reading a customer's payment data. Hiding a column in Flutter would leave the document readable.
- The loyalty balance is the fast read model. Immutable credits and debits provide an audit trail. Previously issued rewards keep their original terms.
- Daily aggregates avoid full order scans. Defaults are Asia/Karachi and PKR. Submission day groups order counts. Payment day groups confirmed revenue and popular paid dishes. Preparation averages need two real samples. Date ranges are limited to 31 days. Display times for individual events use the device timezone.
