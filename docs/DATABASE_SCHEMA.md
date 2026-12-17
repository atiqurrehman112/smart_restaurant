# Firestore data model

IDs and references join these records. All money is integer paisa. All authoritative creation and transition timestamps come from the backend or rules-validated server timestamps. Ordinary clients cannot modify business records directly.

| Document path | Contents and relationships |
| --- | --- |
| users/{uid} | UID, displayName, email, createdAt, updatedAt. No privileges. |
| staffMembers/{uid} | Restaurant ID, role, version, active, protected and staff contact information. Must match verified claims. |
| restaurants/{rid} | Name, active, authVersion, timezone and currency configuration. |
| restaurants/{rid}/menuCategories/{id} | Stable category ID, name, sortOrder, archived. |
| restaurants/{rid}/menuItems/{id} | Category, name, description, imageAsset, priceMinor, preparationMinutes, display flags, availability, archive flag and embedded size/add-on options with priceDeltaMinor. Optional [nutrition](PHASE_13.md#publishing-nutrition) includes calories, protein, carbs, fat, weight, ingredients and allergens. |
| restaurants/{rid}/orderingSettings/current | Enabled, chargesMinor and PKR currency. Internal menuMetadata/current tracks revisions. |
| tables/{id} | Restaurant ID, label, capacity, active, authVersion and reference hash. |
| tableQrReferences/{digest} | SHA-256 reference lookup, table, restaurant, version and active/revoked state. Backend only. |
| tableSessions/{uid} | Independent sessionId, UID, restaurant/table IDs, versions, status, startedAt, lastActivityAt, hasCart and fixed expiresAt. Server derives validUntil from activity (10 minutes empty, 15 with cart), same-visit open orders and the hard cap. Older documents use startedAt and an empty cart. Validation persists observed expiry. Admin activeSessions and openOrders are independent derived counts. |
| _operationLimits/{id} | Private request counters. Smart Waiter reserves per-user and global windows transactionally. No message history. |
| orders/{id} | Customer, session, restaurant and table snapshots, orderNumber, dish lines/options/notes, instructions, totals, currency, status and payment snapshot. |
| orders/{id}/statusHistory/{event} | Creation, transitions or payment, actor, previous/current status, reason and timestamp. |
| operationalOrders/{id} | Restricted service projection for the assigned staff queue. |
| restaurantPayments/{orderId} | Unique manual receipt, amount, currency, method, staff and time. |
| restaurantDaily/{id} | Restaurant business day counts, paid sales, popular items and actual preparation samples. |
| notifications/{id}, restaurantNotifications/{id} | Deterministic event, one customer or one restaurant/role, target type/ID and display metadata. |
| notificationState/{uid}, notificationState/{uid}/reads/{id} | Private scope and mark-all cursor or one server-time receipt. |
| waiterRequests/{id} | Session, owner, restaurant/table, type, message, status, staff and event times. |
| reviews/{orderId}, restaurantReviewStats/{rid} | One immutable private review per order. Atomic totals, distribution and optional dimension sums/counts. |
| restaurants/{rid}/loyaltySettings/current | Enabled, version, minimumTotalMinor, requiredStamps, reward name, description, menuItemId and currency. |
| restaurants/{rid}/loyaltyAccounts/{uid} | Balance, totalEarned and totalSpent for one restaurant. |
| loyaltyTransactions/{id} | earn-{orderId} or redeem-{redemptionId}, signed stamps, owner, restaurant, source and balanceAfter. |
| rewardRedemptions/{id} | Policy/item/cost snapshot, customer, session and table. Pending until authorized fulfilment. |
| restaurantLoyaltyStats/{rid} | Earned, spent, issued, pending and fulfilled totals. |
| auditLogs/{id} | Protected staff actions with actor, resource and server time. |

Private collections such as _checkoutQuotes, _orderCounters, _orderRequests, _staffActions, _operationLimits, _assistanceActions, _assistanceLocks, _redemptionAttempts and _rewardLocks have no client access. A quote lasts five minutes. Recovery records bind the authenticated account to its submission. Never remove retry records or ledgers during demo setup.

Composite index definitions are in [firestore.indexes.json](../firestore.indexes.json). Query scopes include restaurant/status/date, customer/date, role/restaurant/date and session-specific assistance. Emulator execution alone cannot certify production index availability.
