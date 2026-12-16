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

## Sync is not backup

Two different mechanisms that users — and developers — routinely conflate:

| | What it is |
|---|---|
| **CloudKit private database** | Live sync across the user's devices. Uses their iCloud storage quota. This is where cards live |
| **iCloud Backup / device backup** | A restore-only snapshot of the whole device. A safety net, not a sync mechanism |

Cards are on the device *and* in CloudKit. Both. The device copy is what
makes the app work offline; the CloudKit copy is what makes it appear on the
iPad.

### What actually happens, case by case

| Situation | Result |
|---|---|
| New iPhone, same Apple Account | Install, open, cards sync down. Nothing to restore, no login step |
| iPad, same Apple Account | Same library, live. Edit on one, it changes on the other |
| Different Apple Account | Empty tin. The cards belong to the Apple Account, not the app |
| iCloud switched off | Cards stay on that device only. Still included in device backup, so a restore returns them — but no live sync |
| App deleted | CloudKit data survives the uninstall. Reinstall and it comes back |
| A card deleted | Deleted everywhere, immediately. That is sync behaving correctly, and it is why export exists |
| iCloud storage full | Sync pauses. Cards stay safe on-device until there is room |

The first sync on a new device is not instant — a few hundred megabytes of
card images take a minute or two. The UI should say so rather than looking
broken.

---

## Stack — mostly platform, with two exceptions

| Need | What does it | Code we write |
|---|---|---|
| Multi-page capture session, auto-crop, de-skew | `VNDocumentCameraViewController` (VisionKit) | A ~30-line wrapper |
| Storage + cross-device sync | SwiftData + CloudKit | A model class |
| Text recognition + **positions** | `VNRecognizeTextRequest` (Vision) | One request, plus box storage |
| PDF export | PDFKit | A render loop |
| Share | `UIActivityViewController` | One line |
| Biometric lock | LocalAuthentication | One call |
| **Fold detection / page splitting** | — | **Ours. See below** |
| UI | SwiftUI | The actual work |

The scanner is the part people assume is hard. It is one system view
controller, and the capture *session* — shoot page after page, review the
stack, tap Save — is its native behaviour, not something we build. It also
handles auto-crop and perspective correction for free.

### Fold detection is the one genuinely custom piece

An open greeting card photographs as a two-page spread. We split it at the
fold so the card can be flipped through page by page, the way you would
holding it.

VisionKit will not do this. The approach: inside the already-rectified
document image, search a vertical band around the horizontal centre
(roughly ±15%) for the column with the strongest sustained horizontal
luminance gradient — the shadow or crease line of the fold. Split there.

<!-- ponytail: centre-band gradient scan. Fails on cards whose artwork has a
     strong vertical element near the middle, and on flat-lit cards with no
     crease shadow. Mitigated by the manual toggle and the draggable split
     line in Review, which is cheaper than being clever. If it misses too
     often, the upgrade is a Vision contour request over the same band. -->

Because it *will* sometimes be wrong, the Review screen shows the proposed
split line, lets the user drag it, and lets them turn splitting off to keep
the spread as one wide page. The heuristic is a suggestion, never a silent
transformation.

---

## Handwriting: positions, not transcripts

We run text recognition over every page, but **we never show the user a
transcript.** Showing someone a machine's flattened rendering of their
grandmother's handwriting is the opposite of the point.

Instead: search matches against the recognised text, and the result
highlights *where on the photograph* the words are. You read the words in
the hand that wrote them.

Vision returns a bounding box with every `VNRecognizedTextObservation`, in
normalised coordinates, so the highlight is free once the text is stored.

This also lowers the stakes on accuracy. A wobbly transcript shown to the
user is an embarrassment; a wobbly transcript used only to decide which card
to point at is just search working slightly less well.

---

## Data model

```
Card
  id            UUID
  sender        String?    — who it's from
  occasion      String?    — birthday, christmas, wedding, sympathy…
  receivedDate  Date?
  notes         String?
  tags          [String]
  isFavourite   Bool
  createdAt     Date
  pages         [Page]

Page
  id            UUID
  image         Data       — external storage
  order         Int
  kind          String?    — cover / insideLeft / insideRight / back / envelope
  searchText    String?    — flat concatenation, for matching
  textBoxes     Data?      — JSON [{text, x, y, w, h}], normalised, for highlighting
```

Two entities, and deliberately not three. Text boxes are a Codable blob on
the page rather than their own entity: we search the flat `searchText`, then
decode the boxes only for the page we are about to show. Nothing ever queries
a text box independently, so nothing justifies a table of them.

### Groups are a query, not a schema

The library groups cards by person, occasion or year. There is no `Person`
entity and no join table — a group is `Dictionary(grouping: cards, by: \.sender)`,
computed at display time.

This is why "adding a new person creates a new group" needs no code: type a
sender name that has never been used, and the grouping produces a new bucket
on the next render. The feature is emergent, not implemented.

`sender` is a plain string with autocomplete over existing values, which
keeps "Mum" from becoming "mum". If someone one day wants a real contact
graph, that's a migration, not a foundation we need today.

### SwiftData + CloudKit constraints worth knowing up front

CloudKit sync imposes real rules, and violating them fails at runtime rather
than compile time:

- Every property must be **optional or have a default value**
- **No `@Attribute(.unique)`** — unique constraints are unsupported
- Relationships must be optional, and inverses must be declared

<!-- ponytail: page images as external-storage Data. Fine to a few hundred
     cards. If libraries get big, move to file-system storage with CKAsset
     references and keep only paths in the model. -->

---

## Screens

| Screen | Does |
|---|---|
| **Library** | Groups as bordered tiles, each showing a fan of the cards inside. Group by person, occasion or year |
| **Empty state** | First run — one big friendly invitation to scan |
| **Scan** | System document camera as a running session: shoot page after page, filmstrip fills, tap Done |
| **Review** | Proposed fold split with a draggable line, page ordering, crop, retake |
| **Card detail** | Full-bleed card, swipe between pages, details beneath |
| **Edit details** | Sender (new names become groups), occasion, date, notes, tags |
| **Search** | Matches highlighted on the photograph, never transcribed |
| **Export** | PDF or image, out through the share sheet |
| **Settings** | iCloud status, Face ID lock, storage, where cards live |

---

## Scope: what the free tier is, and what it isn't

**In (free forever):** unlimited cards, the capture session, auto-crop, fold
splitting, iCloud sync, grouping, search with on-photo highlighting, PDF and
image export, Face ID lock, favourites, tags.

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

---

## Money

Charge for what costs *us* something; give away what doesn't.

### The tip jar — ships with v1

After a few cards, once the app has visibly done its job, offer a tip. Three
consumable IAPs: **a biscuit** (£1.99), **a packet** (£4.99), **the whole
tin** (£9.99).

A tip unlocks nothing. Saying so plainly, on the sheet, is what makes a tip
jar work — the moment it buys a feature it stops being a thank-you and
starts being a paywall people resent.

**Call it a tip, never a donation.** This is a shipping requirement, not a
style note:

- A **tip to the developer** is explicitly permitted and must go through
  in-app purchase as a consumable (Guideline 3.1.1)
- A **donation** invokes the charity rules — Guideline 3.2.2(iv) bars
  collecting funds in-app for charities and fundraisers unless you are a
  registered nonprofit, in which case the money has to be collected outside
  the app entirely

Same feature, same money, and one of the two framings gets rejected. The
word "donation" must not appear in the app, the App Store listing, or the
IAP product names.

Apple takes 15% under the Small Business Program (under $1M/year), not 30%.

Rules on timing, which matter more than the design:

- **Never blocks anything.** It's a sheet with "Maybe later", not a gate
- **Asked once**, then only reachable from Settings
- **Trigger on a moment of success**, not on arrival. Roughly five or six
  cards in, or just after a search found something — the point is that the
  app has already proved useful. Asking at launch is a toll booth

### Later, if it's worth building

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

Full trademark clearance before shipping needs an attorney.
