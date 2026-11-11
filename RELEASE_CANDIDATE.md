# Thought Meadow Plus 1.1.0 (9)

Prepared 11 November 2026. Not sent to App Review and not publicly released.

- Existing public release: 1.0.3 (7). The free local notebook remains offline and account-free.
- Optional separate iCloud notebook and invitation-only shared checklists; invited participants can join without Plus.
- App Store Connect subscription: `com.alawyadnan.waraqa.plus.monthly`, Apple ID 6833156344, group 22565954. US $5.00/month with one week free for eligible subscribers, configured for 175 storefronts with local prices.
- Build 9 was archived and uploaded on 11 November at 20:16 Asia/Riyadh. Build 8, the product and group remain together in an unsubmitted Ready for Review draft until build 9 is processed and selected. Release is manual.
- The `iCloud.com.alawyadnan.waraqa` container schema includes `MeadowItem.encryptedContent` (Encrypted Bytes), deployed to Production on 11 November. No public-database role has access to `MeadowItem`. App code uses only private/shared databases.
- Existing data checks (61) and unsigned builds passed on 10 November. A local Xcode StoreKit purchase showed the free week and $5.00/month; successful purchase unlocked the local test entitlement. Missing iCloud sign-in displayed the expected message.
- The owner reported successful TestFlight build 8 trial and fictional iCloud note save/reopen. Build 9 adds a visible iCloud button on the main screen; English/Arabic navigation and local-note preservation passed on iPhone 17e Simulator. Two-device access, invitations and the App Store Connect sandbox subscription lifecycle are not yet verified. Complete [the release checks](native/Tests/PlusReleaseChecks.md) before review.

The source archive contains the same candidate source as `native/`. No notes, account credentials, signing keys or provisioning profiles are included.
