# Thought Meadow native iPhone app

This directory contains the browsable SwiftUI source, Xcode project, app assets, privacy manifest and native checks for Thought Meadow. The main branch includes maintenance changes that may not yet be in an App Store release. The code is under MIT. The free local notebook requires no account. The app has no analytics, ads or developer-operated notes server. The optional Plus workspace uses iCloud.

[App Store](https://apps.apple.com/us/app/thought-meadow-private-notes/id6825094170) · [Support and privacy](https://alawyadnan.github.io/thought-meadow/)

## Thought Meadow Plus — 1.1.0 release candidate

Plus adds a separate, optional iCloud workspace. A visible iCloud button on the main notebook screen opens it directly; Settings retains Plus subscription management. A verified StoreKit subscription allows creating and editing owned iCloud notes and starting private checklist shares. Invited participants can join for free. Users can copy individual notes from an unencrypted local notebook into iCloud, and save a local copy of a cloud item. Reopening or refreshing the workspace fetches the latest saved version. CloudKit revision checks prevent stale edits from overwriting concurrent changes.

App Store Connect is configured for US $5.00 monthly with a one-week introductory trial for eligible customers, localized across 175 storefronts. The StoreKit file is for testing. App Store Connect controls the actual offer, price and eligibility. The local notebook and its password lock are independent of the iCloud workspace. See [Plus release checks](Tests/PlusReleaseChecks.md) for required StoreKit, device and CloudKit verification.

On 11 November 2026, build 8, the monthly product and its group were added to one App Store Connect draft submission. The owner reported that the build 8 TestFlight trial and fictional iCloud note save/reopen succeeded. Build 9 improves home-screen access and passed English/Arabic simulator navigation; it was archived and uploaded successfully on 11 November at 20:16 Asia/Riyadh. Build 8 remains in the unsubmitted review draft until the new build is selected. They have not been sent to App Review. CloudKit schema `MeadowItem.encryptedContent` (Encrypted Bytes) was deployed to Production with no public-database grants for this record type. Cross-device sharing and sandbox purchase lifecycle checks remain pending.

## Feedback maintenance — 3 November 2026 (unreleased)

Arabic search now ignores harakat in both the query and searchable title/body/tag copies. Stored note text remains unchanged. A quiet line beside save status shows the last completed full-export age and opens Settings. Only a successful Files exporter completion records the timestamp; preparing/cancelling/failing an export or exporting a single Markdown note does not reset it. Older exports are untracked. The timestamp does not establish that the file still exists or is stored outside the device.

Import completion reports the actual added notes and newly created folders after the notebook is saved, keeping existing notes and imported Archive/Trash states. The existing duplicate-import warning remains.

The 21 targeted feedback checks, 26 native checks and 14 checklist checks passed on macOS. Unsigned iOS and Simulator builds passed. Interactive UI verification of these changes and the existing physical-iPhone editor/VoiceOver cases remain pending. These changes are included in build 1.1.0 (8), uploaded on 10 November 2026.

```sh
xcrun swiftc -parse-as-library -O -module-cache-path /tmp/ThoughtMeadowFeedbackCache Waraqa/Models.swift Waraqa/VaultCrypto.swift Waraqa/NotebookStore.swift Tests/FeedbackChecks.swift -o /tmp/thought-meadow-feedback-checks
/tmp/thought-meadow-feedback-checks
```

## Maintenance 1.0.3 (7) — submitted 28 October 2026

At the 28 October submission, version 1.0.3 (7) showed **Waiting for Review** at Apple; submission does not mean the update is approved or live. Version 1.0.2 was the public release at that check.

This update adds a permanent backup reminder next to Export in English/Arabic and the `thought-meadow-backup.json` filename. It also applies the selected locale and direction to Settings, refreshing only its Form when direction changes so the root/editor identity is retained. The 26 existing native checks and unsigned iOS/Simulator builds passed. On iPhone 17e Simulator / iOS 26.4.1, Settings stayed open and aligned correctly in both directions; the Files export sheet saved a fictional sample without error. Physical-iPhone editor and VoiceOver checks remain pending in the interaction matrix.

Read [product principles](PRODUCT_PRINCIPLES.md) and [working guidance](AGENTS.md) before changing the experience. Preserve immediate writing, a calm usable interface, lightweight optional organization and equal Arabic/English support.

## Build

Open `Waraqa.xcodeproj` in Xcode and choose the `Waraqa` scheme. The app requires iOS 17 or later and targets iPhone. The internal name and bundle identifier retain the original development name for data compatibility. For your own signed build, select your own development team and bundle identifier.

An unsigned build can be checked from this directory with:

```sh
xcodebuild -project Waraqa.xcodeproj -scheme Waraqa -configuration Debug -destination 'generic/platform=iOS' -derivedDataPath /tmp/ThoughtMeadowBuild CODE_SIGNING_ALLOWED=NO build
```

## Native data checks on macOS

```sh
xcrun swiftc -parse-as-library -O -module-cache-path /tmp/ThoughtMeadowModuleCache Waraqa/Models.swift Waraqa/VaultCrypto.swift Waraqa/NotebookStore.swift Tests/NativeChecks.swift -o /tmp/thought-meadow-native-checks
/tmp/thought-meadow-native-checks
xcrun swiftc -parse-as-library -O -module-cache-path /tmp/ThoughtMeadowModuleCache Waraqa/Models.swift Waraqa/VaultCrypto.swift Waraqa/NotebookStore.swift Tests/ScaleChecks.swift -o /tmp/thought-meadow-scale-checks
/tmp/thought-meadow-scale-checks
```

The scale checks create 500 fictional notes and verify save/reopen, search, tag filtering, encryption/lock/unlock and encrypted-backup import into a fresh notebook. They passed on macOS on 22 October 2026. This measures the data layer; it does not measure iPhone UI frame rate or Markdown rendering latency.

## Storage and encryption

Notes are stored locally using atomic writes and iOS complete file protection. Optional notebook encryption uses AES-256-GCM with PBKDF2-SHA-256 and 600,000 iterations. A password cannot be recovered. Notes are excluded from automatic device backups: export copies regularly through Files and keep them outside the device; deleting the app can delete local notes. The app has not had an independent security audit. The 1.1.0 candidate adds optional iCloud notes, shared checklists and a StoreKit subscription. They remain under verification and are not in the public 1.0.3 release.


## Checklist and language maintenance — 24 October 2026

The preview and edit action now share a task-line parser. Indented tasks preserve their spaces/tabs, text, punctuation and line endings when the checkbox is changed. Language changes update view inputs instead of replacing the root identity, so navigation and sheet state can be retained.

```sh
xcrun swiftc -parse-as-library -O -module-cache-path /tmp/ThoughtMeadowChecklistCache Waraqa/Models.swift Waraqa/VaultCrypto.swift Waraqa/NotebookStore.swift Tests/ChecklistChecks.swift -o /tmp/thought-meadow-checklists
/tmp/thought-meadow-checklists
```

The 14 checklist checks and 26 existing native checks passed on macOS. The iOS Simulator build succeeded. After Device Hub recovered, interactive checks passed on iPhone 17 Pro Max Simulator (iOS 26.4.1): the settings sheet stayed open while switching to Arabic and back to English; three task controls rendered from top-level, space-indented and tab-indented lines; toggling the Arabic subtask preserved the raw source and remained checked after leaving and reopening the note. See [the interaction matrix](Tests/EditorInteractionChecks.md) for exact scope and the remaining physical-phone cursor, scroll, undo, software-keyboard and VoiceOver checks. TextEditor has not been replaced based on an unverified scrolling issue. These maintenance changes are included in App Store version 1.0.2, confirmed on the public listing on 25 October 2026. The interaction matrix includes the additional English-leading/Arabic-ending checklist fixture and its narrowly scoped simulator results.
