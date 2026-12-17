# Biscuit Tin

An iOS app for keeping physical greeting cards. Scan a card, keep it forever,
throw the paper away without feeling like a monster.

**Status: written, not yet built.** The app source is here and complete for
the free tier. It has never been compiled — see [Building](#building).

---

## Why it can be free forever

There is no backend. Cards live in the user's own iCloud via CloudKit's
private database, which bills **their** quota, not ours. Marginal cost per
user is zero; fixed cost to run the whole thing is the $99/year Apple
Developer Program.

Competitors gate basic features behind in-app purchases because they pay for
storage. We don't, so we don't have to.

No ads — a card app opens maybe fifteen times a year, which is roughly
$0.10/user/year at realistic rates, and an advert for a mobile game under a
card from someone's late grandmother is the review that kills the app.

There is a tip jar — three consumable IAPs, after a few cards, unlocking
nothing. It's a **tip**, never a "donation": Apple permits the first and
bars the second outside registered nonprofits.

Other paid features come later, and only for things that cost us something:
hosted share links, video montages, print affiliates.

---

## What's here

| | |
|---|---|
| [docs/architecture.md](docs/architecture.md) | How it's built and why. Stack, data model, scope, the no-backend decision |
| [docs/user-manual.md](docs/user-manual.md) | Every feature, written as if the app already shipped |
| [design/project/](design/project/) | Twelve screen designs — source for the design canvas |

The designs are an Artifact canvas: <https://claude.ai/artifact/VUoZkArAVzUY67RdZXnXRt>

Laid out in three rows, in the order you meet them:

- **First time you open it** — two welcome screens, empty tin
- **Finding and reading your cards** — library, search, card detail, edit details
- **Getting cards in, and back out** — scan session, review and fold-split, export, settings, tip jar

Three things the designs commit to that are worth arguing with before any
code gets written:

- **The library is groups, not cards.** Bordered tiles with the cards fanned
  inside, grouped by person, occasion or year. Groups are a query, not a
  schema — typing a new sender name creates one, with no code behind it.
- **Open cards get split at the fold** so you can flip through them. This is
  the one piece VisionKit won't do for us.
- **Search highlights words on the photograph** rather than showing a
  transcript. You read the handwriting in the hand that wrote it.

---

## The look

Shortbread cream, jam pink, pistachio, custard, blueberry, cocoa for text.
Everything round — 28–40px radii, squircle thumbnails, organic blobs behind
the content. Fredoka for UI, Nunito for body.

---

## Name

**Biscuit Tin** — verified clear on the App Store. Nearest match is
*Biscuiteers*, a biscuit gift retailer in a different trademark class, and
"biscuit tin" is a generic term for a physical object, which makes it both
hard to own and hard to enforce.

The App Store *display* name is a separate, later decision — one line in
`Info.plist`. Reserve it in App Store Connect early; reserving is free with
the developer account.

Full clearance before shipping needs an attorney.

---

## Building

Built against Xcode 26.6 / iOS 26.5 SDK. **Run on an iPhone 17 Pro simulator**
and walked screen by screen. Verified working:

- Onboarding, empty tin, library with groups, group view, card detail, edit
  details, search, export, settings, tip jar
- SwiftData opens and the model survives CloudKit's runtime validation
- Cards persist across relaunches
- Handwriting search: Vision reads the card, and the highlight lands on the
  words — the bottom-left to top-left coordinate flip is right
- PDF export produces a real document through the system share sheet
- The fold detector passes 16 checks — see below

**Not verified, and each needs something this machine hasn't got:**

| What | Why not |
|---|---|
| Scanning, and the fold split | `VNDocumentCameraViewController` needs a real camera. The app now says so instead of crashing |
| iCloud sync | Xcode strips the iCloud entitlement without a signing team, so CloudKit can't run here at all |
| Buying a tip | Needs Run from Xcode, which applies `Resources/BiscuitTin.storekit` |

To put sample cards in on a simulator, where there is no camera:

```bash
xcrun simctl launch <device> com.christopherrobin.biscuittin -seedSampleCards
```

That path is `#if DEBUG` only and never reaches a release build.

```bash
# 1. Point the tools at Xcode
#    (or prefix commands with DEVELOPER_DIR=... to skip the sudo)
sudo xcode-select -s /Applications/Xcode.app/Contents/Developer

# 2. Download the iOS platform. The SDK alone cannot run a simulator (~10 GB)
xcodebuild -downloadPlatform iOS

# 3. Generate the project
brew install xcodegen && xcodegen generate

# 4. Open it
open BiscuitTin.xcodeproj
```

To type-check without opening Xcode, which is much faster while iterating:

```bash
xcrun swiftc -typecheck -swift-version 5 \
  -sdk "$(xcrun --sdk iphonesimulator --show-sdk-path)" \
  -target arm64-apple-ios17.0-simulator Sources/*.swift
```

### Signing, and which Apple account you need

The simulator needs no account at all — everything above runs unsigned. A
**real device** needs one, and which one you have decides what works:

| | Free Apple ID | Paid Developer Program |
|---|---|---|
| Install on your own device | yes, 7-day builds | yes |
| Camera, scanning, fold split | yes | yes |
| iCloud sync | **no** | yes |
| TestFlight, App Store | no | yes |

A free Apple ID gives you a *Personal Team*, which cannot sign the iCloud or
push entitlements this app declares — so the build **fails outright** rather
than quietly shipping without sync. `project.yml` says where to comment the
entitlements out if that's the trade you want.

With a paid team, in Xcode:

- **Signing & Capabilities** → pick your team. Xcode offers to register the
  CloudKit container `iCloud.com.christopherrobin.biscuittin` for you
- Put the Team ID in `project.yml` too, or `xcodegen generate` will lose it.
  It isn't a secret — it ships inside every signed app

Either way the scanner needs real hardware: `VNDocumentCameraViewController`
does not run in any simulator. The rest of the app does.

### The one test

The fold detector is the only genuinely novel logic in the app, so it has a
check — and because the maths lives in plain Foundation, it runs without
Xcode at all:

```bash
swiftc -O Sources/FoldMath.swift Tests/FoldMathTests.swift -o /tmp/foldtest && /tmp/foldtest
```

It covers a centred fold, an off-centre one, a faint one, and the four ways
to get a false positive: flat paper, sensor noise, uneven lighting, and a
dark band outside the search area.

## Layout

```
Sources/
  BiscuitTinApp.swift    @main, the CloudKit container, root routing
  Models.swift           Card, Page, TextBox, grouping
  Theme.swift            Palette, radii, stable per-group colours
  Images.swift           Thumbnails, encoding, page drawing
  Scanner.swift          VisionKit document camera
  FoldMath.swift         Fold detection, pure arithmetic — tested
  FoldSplitter.swift     The imaging around it
  TextRecognition.swift  Vision OCR, kept as positions not prose
  LibraryView.swift      Groups, fans, empty state, scan flow
  ReviewView.swift       Fold line, split toggle, page order
  CardDetailView.swift   Reading a card, editing its details
  SearchView.swift       Matching, and highlighting on the photo
  Export.swift           PDF and images, out through the share sheet
  SettingsView.swift     Sync status, lock, storage, where cards live
  TipJar.swift           Three consumables, StoreKit 2
  WelcomeView.swift      Onboarding, and the lock screen
```

## License

[MIT](LICENSE) — the code, the docs, and the artboards in `design/`.

MIT grants copyright permissions, not trademark rights, so **"Biscuit Tin"
itself isn't licensed**. Fork the code, ship your own thing, give it your own
name.

Not GPL, deliberately. GPL's prohibition on "further restrictions" sits badly
with Apple's distribution terms — VLC was pulled from the App Store in 2011
over exactly that, and only returned once relicensed under LGPL. The argument
was never fully settled in law, which is itself the reason to avoid it: a
copyleft licence makes shipping this app an open legal question, and a
permissive one doesn't.
