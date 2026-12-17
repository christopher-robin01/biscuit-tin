# Publishing Biscuit Tin

What it actually takes to get this app from a signed build onto the App
Store. Written 18 December 2026; Apple moves the goalposts, so the dated
requirements at the bottom are worth re-reading before you submit.

## The shape of it

| Stage | Cost | Who | Roughly how long |
|---|---|---|---|
| Enrol in the Developer Program | $99/yr | you | hours to a few days |
| Agreements, tax, banking | — | you, as Account Holder | an afternoon |
| App ID + CloudKit container | — | either | minutes |
| Make the build submittable | — | me | done, mostly |
| App Store Connect listing | — | both | a day, mostly writing |
| TestFlight | — | both | as long as you want |
| Review | — | Apple | 1–2 days, sometimes much longer |

Nothing here is hard. It's mostly forms, and the forms have an order.

## 1. Enrol

developer.apple.com → Account → Enrol. As an **individual** you need an
Apple Account with two-factor on, a card, and nothing else — no D-U-N-S
number, no company paperwork. Individual approval is usually same-day to
about two days.

The cost of individual enrolment is that **your legal name becomes the
seller name** on the store listing. If you'd rather it said something else,
that's an Organization enrolment, which needs a D-U-N-S number and takes one
to two weeks. For a card-keeping app, your name is fine.

## 2. The money plumbing

This has to be done before the tip jar can exist at all, and it's the part
people forget.

1. **Paid Apps Agreement** — App Store Connect → Business. Only the
   **Account Holder** can sign it, which for an individual is you.
2. **Tax forms** — can only be filled in *after* the agreement is signed.
   Everyone completes a US tax form, wherever you live.
3. **Banking** — where the money lands.

Until the Paid Apps Agreement is active you cannot create an in-app purchase
product, so you cannot submit the tip jar, so the three consumables in
`Sources/TipJar.swift` have nothing behind them. The free tier would still
ship. Do this early; it's slow for no good reason.

## 3. App ID and the CloudKit container

In Xcode, **Signing & Capabilities** does both for you: pick your team, and
Xcode registers `com.christopherrobin.biscuittin` and offers to create the
iCloud container `iCloud.com.christopherrobin.biscuittin` that
`Resources/BiscuitTin.entitlements` already names.

### The CloudKit gotcha worth knowing now

SwiftData creates your CloudKit schema in the **Development** environment the
first time the app runs. The App Store build talks to **Production**, which
starts empty. Apple's own SwiftData documentation is explicit: you must
promote the schema to production before releasing, or the shipped app syncs
nothing while working perfectly for you.

CloudKit Console → your container → **Deploy Schema Changes**.

And the sting: *"Once promoted, you're unable to delete model types or change
existing model attributes."* Production is additive-only forever. So the
`Card` and `Page` models in `Sources/Models.swift` should be the shape you
want to live with before you press that button. Adding fields later is fine;
removing or retyping them is not.

## 4. What the build has to satisfy

Current hard requirements, from Apple's own upcoming-requirements page:

| Since | Requirement | Us |
|---|---|---|
| 28 Apr 2026 | Built with Xcode 26+ and an iOS 26 SDK | yes — iOS 26.5 SDK |
| 9 Sep 2026 | Deployment target iOS 13 or later | yes — iOS 17.0 |
| 1 May 2024 | Required-reason APIs declared in a privacy manifest | yes — added, see below |
| 31 Jan 2026 | Updated age-rating questions answered | to do, in App Store Connect |
| 17 Feb 2025 | DSA trader status, for EU distribution | to do, or no EU store |

The DSA one removes your app from the EU App Store if you skip it rather than
failing review, which makes it easy to miss.

### The privacy manifest

`Resources/PrivacyInfo.xcprivacy` now ships in the bundle. It exists because
`@AppStorage` is `UserDefaults` underneath, and `UserDefaults` is a
required-reason API — four keys, declared in six places. Without the
declaration, **App Store Connect rejects the upload itself**, before any
human review.

It declares `CA92.1`: read and write information only the app can see. No app
group, so the other codes don't apply. Tracking is false and the collected-data
array is empty, both stated explicitly rather than left out, because an absent
answer reads as an unanswered one.

## 5. The App Store Connect listing

Create the app record, then fill in:

**Text** — name (30 chars), subtitle (30), description (4000), keywords
(100, comma-separated, no spaces), support URL, and a **privacy policy URL**.
That last one is required even though this app collects nothing, so you need
a page somewhere saying exactly that. A GitHub Pages file is acceptable.

**Screenshots** — at least one, up to ten per size:

| Size | Pixels | Needed? |
|---|---|---|
| iPhone, Dynamic Island (medium) | 1179×2556 or 1206×2622 | required |
| iPad 13-inch | 2064×2752 or 2048×2732 | required, because we support iPad |

The thirteen screenshots already taken are **1206×2622** — the mandatory
iPhone size exactly, straight out of the iPhone 17 Pro simulator. The iPad
set doesn't exist yet; `TARGETED_DEVICE_FAMILY` is `"1,2"`, so either produce
them or drop iPad support.

**App icon** — 1024×1024, no transparency, no rounded corners (the system
rounds them). **This app has none.** There is now an asset catalog, but
`AppIcon.appiconset` is empty and `ASSETCATALOG_COMPILER_APPICON_NAME` is
deliberately blank so the build doesn't fail on it. This is the one asset
still genuinely missing.

**App Privacy** — the nutrition label. For this app the honest answers are
the short ones: no data collected, no tracking, no third-party SDKs. There
are none to disclose because `project.yml` declares no dependencies at all.
Cards live in the user's own iCloud, which is not "collection" — we never
receive them.

**Age rating** — the new, more granular questionnaire. Nothing in a card
organizer should push it above 4+.

**Account deletion** — required since 2022 for any app with accounts. This
app has none, so it doesn't apply. Worth knowing why, in case a reviewer asks.

## 6. TestFlight

Archive, upload, and the build appears for internal testers within an hour or
so. Internal testing (up to 100 of your own devices) needs no review.
External testing does, but it's a lighter review than the store.

This is where the tip jar gets its first real test with actual sandbox
purchases, and where CloudKit sync between two devices either works or
doesn't.

## 7. Review

Apple publishes that most submissions are reviewed in under 24 hours, and the
common experience is one to two days. First submissions are the exception —
developer forums through 2026 have plenty of first-time apps sitting in
"Waiting for Review" for one to three weeks, which Apple does not explain.
Budget for it rather than planning a launch date around 48 hours.

A rejection restarts the clock, so the cheap wins are the obvious ones: every
feature reachable without an account, no placeholder text, no prices visible
in screenshots, and a description that matches what the app does.

### What might actually get flagged here

- **The tip jar.** Guideline 3.2.2(iv) bars in-app fundraising outside
  registered nonprofits; a developer tip under 3.1.1 is allowed. The word in
  the UI is *tip*, never *donation*, which is why the build is checked for
  that word by `Scripts/check-copy.sh`. Run it before a
  submission; it is deliberately not a git hook. Keep the word out.
- **Handwriting search.** Make the description promise finding, not reading,
  because that's what it does.
- **"Free forever."** Fine to say, as long as it stays true. It is: the free
  tier has no server behind it to pay for.

## What this app still needs

- [ ] App icon, 1024×1024 — the only missing asset
- [ ] iPad screenshots at 2064×2752, or drop iPad
- [ ] Privacy policy URL hosted somewhere
- [ ] Age-rating questionnaire answered
- [ ] DSA trader status, if you want the EU
- [ ] CloudKit schema promoted to Production before release
- [ ] Paid Apps Agreement, tax, banking — before the tip jar is real
- [x] Privacy manifest declaring UserDefaults
- [x] Camera and Face ID usage strings
- [x] Xcode 26 / iOS 26 SDK, deployment target iOS 17

## Where these dates come from

The dated requirements in section 4, the CloudKit production rule, and the
`CA92.1` reason code are from Apple's own pages, read directly:
[upcoming requirements](https://developer.apple.com/news/upcoming-requirements/),
[required reason API](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api),
[NSPrivacyAccessedAPIType](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype),
[syncing model data](https://developer.apple.com/documentation/swiftdata/syncing-model-data-across-a-persons-devices).

Enrolment timing, review timing and the screenshot pixel tables are
second-hand — developer forums and vendor guides — because Apple either
doesn't publish them or renders the page in a way that resists reading.
Treat those three as approximate and check them on the day.
