# Thought Meadow

Free, open-source, local notes for iPhone, in English and Arabic.

[Download free on the App Store](https://apps.apple.com/us/app/thought-meadow-private-notes/id6825094170) · [Support and privacy](https://alawyadnan.github.io/thought-meadow/)

Write notes, organize folders and tags, pin favorites, preview Markdown, use interactive checklists, and export backups through Files. Optional password encryption uses Apple's CryptoKit AES-256-GCM and CommonCrypto PBKDF2-SHA-256. The local notebook requires no account or network connection. The optional Plus workspace uses iCloud; the app includes no ads, analytics or developer-operated notes server.

## Source and building

Browse the complete SwiftUI source, Xcode project, app assets and native checks in [native/](native/). See its [build and test instructions](native/README.md). A ZIP snapshot of this source is also available as thought-meadow-ios-source.zip. Open native/Waraqa.xcodeproj and choose the Waraqa scheme; the internal project and bundle identifier retain the original development name for compatibility. iOS 17 or later, iPhone only.

The public release is 1.0.3 (7). The 1.1.0 (9) candidate adds optional iCloud notes and private checklist sharing through Thought Meadow Plus, configured for a one-week introductory trial for eligible users followed by US $5.00/month, with local storefront prices. Build 9 was uploaded on 11 November 2026, and build 8 remains in an unsubmitted draft App Store Connect submission; it has not been sent to App Review or released. The owner reported that the build 8 TestFlight trial and iCloud note save/reopen succeeded. Build 9 adds direct home-screen iCloud access. Sharing, cross-device conflicts and subscription lifecycle checks remain pending. The free local notebook remains available without Plus. The app has not had an independent security audit.

## Help and privacy

The static pages in this repository provide English and Arabic support and privacy information. Contact: allaw.68@gmail.com. Never send a password or sensitive notes.

## License and naming

Source is under the included MIT license. Apple platform components retain Apple's terms. This repository does not grant rights in another party's marks. A preliminary naming search found no matching Thought Meadow results in the checked US and EU registers; this is not a worldwide clearance guarantee or trademark registration.
