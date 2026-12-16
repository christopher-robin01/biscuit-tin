# Biscuit Tin — Design & Architecture

A private archive for physical greeting cards. Scan a card, keep it forever,
throw the paper away without feeling like a monster.

---

## The one decision everything else follows from

**There is no backend.**

Cards are stored in the user's own iCloud via CloudKit's *private database*,
which bills against **their** iCloud quota, not ours. Our marginal cost per
user is zero — storage, bandwidth, all of it.

Consequences, all good:

- No servers, no deploys, no on-call
- No accounts, no passwords, no reset flow, no OAuth
- No user data in our custody, so no GDPR data-controller exposure
- Nothing to moderate, because nothing is public
- Works offline; sync is a background nicety, not a dependency

Fixed cost to run Biscuit Tin at any scale: **$99/year** for the Apple
Developer Program.

This is why the free tier can be genuinely free forever rather than a trial
with a countdown. Competitors gate basic features behind IAP because they
are paying for storage. We aren't.

---

## Stack — almost entirely platform

| Need | What does it | Code we write |
|---|---|---|
| Scan, auto-crop, de-skew | `VNDocumentCameraViewController` (VisionKit) | A ~30-line wrapper |
| Storage + cross-device sync | SwiftData + CloudKit | A model class |
| Handwriting → searchable text | Vision / Live Text | One request |
| PDF export | PDFKit | A render loop |
| Share | `UIActivityViewController` | One line |
| Biometric lock | LocalAuthentication | One call |
| UI | SwiftUI | The actual work |

The scanner is the part people assume is hard. It is one system view
controller: edge detection, perspective correction, multi-page capture and
retake are all free.

---

## Data model

```
Card
  id            UUID
  pages         [Data]     — front, inside, back; external storage
  sender        String?    — who it's from
  occasion      String?    — birthday, christmas, wedding, sympathy…
  receivedDate  Date?
  notes         String?
  transcript    String?    — OCR of the handwriting, for search
  tags          [String]
  createdAt     Date
  isFavourite   Bool
```

Flat and deliberately so. No `Person` entity, no `Occasion` entity, no join
tables — `sender` is a string with autocomplete over existing values. If
someone one day wants a real contact graph, that's a migration, not a
foundation we need today.

### SwiftData + CloudKit constraints worth knowing up front

CloudKit sync imposes real rules on the model, and violating them fails at
runtime rather than compile time:

- Every property must be **optional or have a default value**
- **No `@Attribute(.unique)`** — unique constraints are unsupported
- Relationships must be optional, and inverses must be declared

<!-- ponytail: images stored as external-storage Data on the Card itself.
     Fine to a few hundred cards. If libraries get big, move to file-system
     storage with CKAsset references and keep only paths in the model. -->

---

## Screens

| Screen | Does |
|---|---|
| **Library** | Grid of cards. Home. Search and filter live here |
| **Empty state** | First run — one big friendly invitation to scan |
| **Scan** | System document camera, multi-page |
| **Review** | Confirm crop, order pages, assign front/inside |
| **Card detail** | Full-bleed card, swipe between pages, details beneath |
| **Edit details** | Sender, occasion, date, notes, tags |
| **Search** | By person, occasion, year, or words in the handwriting |
| **Export** | PDF or image, out through the share sheet |
| **Settings** | iCloud status, Face ID lock, storage used, about |

---

## Scope: what the free tier is, and what it isn't

**In (free forever):** unlimited cards, scanning, iCloud sync, search,
handwriting OCR, PDF/image export, Face ID lock, favourites, tags.

**Out, deliberately:**

- **No ads.** The arithmetic doesn't work — a card app opens maybe 15 times a
  year, which is roughly $0.10/user/year at realistic eCPM — and an advert for
  a mobile game under a card from someone's late grandmother is the review
  that kills the app.
- **No accounts.** There is nothing to log in to.
- **No public share links.** Export produces a *file*, through the share
  sheet. A tappable web link means hosting, egress that scales with
  virality, moderation and abuse handling — which is exactly why it belongs
  in the paid tier later, not here.
- **No ecards / card design.** Different app.

### Where money comes from later

Charge for what costs *us* something; give away what doesn't.

- One-time IAP (~$5–10) for hosted share links, video montages, themes
- Affiliate on physical prints and photo books — someone archiving 200 cards
  from their mother is a buyer

One-time over subscription. Nobody subscribes to a shoebox.

---

## Naming

Project, repo and bundle ID: **Biscuit Tin** / `biscuit-tin`.

Verified clear on the App Store — the nearest match is *Biscuiteers*, a
biscuit gift retailer in a different trademark class. "Biscuit tin" is also a
generic term for a physical object, which makes it both hard to own and hard
to enforce.

The App Store *display* name is a separate, later decision — it's one line in
`Info.plist`. Reserve it in App Store Connect early; reserving is free with
the developer account and holds the name.

Full trademark clearance before shipping needs an attorney. Several `SHOEBOX`
marks in Class 9 (downloadable software), owned by Kodak and Ancestry, could
not be verified live or dead — which is part of why that name was dropped.
