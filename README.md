# Biscuit Tin

An iOS app for keeping physical greeting cards. Scan a card, keep it forever,
throw the paper away without feeling like a monster.

**Status: planning.** No app code yet — this repo currently holds the design
and the plan.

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

## Next

Build phase: SwiftData + CloudKit model, VisionKit scanner, SwiftUI screens,
PDFKit export. Most of the app is platform frameworks — the scanner everyone
assumes is hard is one system view controller.
