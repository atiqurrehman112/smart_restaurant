# Smart Restaurant v1.1.1 — Android release notes

- **Version:** 1.1.1 (build 12)
- **Package:** `com.smartrestaurant.smart_restaurant`
- **Architecture:** ARM64-v8a
- **Minimum Android:** 7.0 (API 24)
- **Target SDK:** 36
- **Application source:** `cc2e365`
- **Release build commit:** `faa218771ad6d5f2147bd8aad049351ffe623738`
**CI:** [Successful unsigned ARM64 build](https://github.com/atiqurrehman112/smart_restaurant/actions/runs/50541595283)

## Highlights

- Floating AI Waiter with conversation memory and multilingual follow-ups.
- Budget-based recommendations, meal combinations and safe cart additions.
- Explicit missing-nutrition explanations and current-menu price checks.
- 10-/15-minute table inactivity expiry and protection of active orders and unpaid bills.
- Responsive dining and staff workflows.

## APK publication

The owner reports verifying the signed APK. The signed file is not currently in GitHub Releases. Before publishing, the owner must use the existing local verifier and check version 1.1.1, version code 12, package ID, ARM64 ABI, alignment, and the original certificate.

Expected signer SHA-256:
```text
8C1967291C6B5B6ADFD9AFD514DE8A57E8294292CF1DE2DFA0B9E0110EC6242B
```

Publish only the actual verified, signed file `SmartRestaurant-1.1.1-12-arm64.apk`, not an unsigned APK, debug APK, source ZIP, or keystore. Record the **signed file's actual SHA-256** alongside the release asset. Do not use the unsigned artifact hash for the signed file.

The public APK connects to the production demo services. Test on an authorized demo table; submitted orders and requests may affect live data. Use an in-place upgrade only if the previous installation shares the original release signer. Stop on a signature mismatch. Do not uninstall an existing app without reviewing account access.

See the [owner signing procedure](ANDROID_UNSIGNED_CI.md) and [deployment guide](DEPLOYMENT_GUIDE.md). Publishing a GitHub asset does not authorize a backend or Firebase deployment.

## Known limitations

- Published nutrition must be provided by the restaurant.
- Groq availability and shared quotas can vary; supported local fallback remains.
- Hosted provider behavior and physical device checks are separate from automated emulator testing.
- Payment in this project is recorded manually at the restaurant; no online payment gateway is included.
