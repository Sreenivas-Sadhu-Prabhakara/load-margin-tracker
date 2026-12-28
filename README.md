# Load Margin Tracker — does selling e-load actually pay?

A small offline phone app for sari-sari stores and Indian recharge retailers. Log each
load sale by network and denomination; the app works out the commission, keeps the
loading-wallet float balance, and shows the profit from load alone — today, this week,
by network and by denomination.

Explainer site: **<https://sreenivas-sadhu-prabhakara.github.io/load-margin-tracker/>** ·
part of [Open MSME](https://sreenivas-sadhu-prabhakara.github.io/openmsme/), open-source
tools for micro and small businesses in India and the Philippines.

## What it does

- **Log a sale in two taps.** Pick the network (Globe/TM, Smart/TNT, DITO, GCash cash-in,
  Jio, Airtel, Vi, BSNL, DTH — or your own), tap a denomination chip or type the amount.
  The price defaults to face value plus your markup and can be overridden per sale.
- **Commission made visible.** Each network has a commission % (from *your* retailer or
  distributor terms) and an optional flat markup. Before you save, the sheet shows the
  commission, the markup, the profit on this load, and what the wallet will hold after.
- **Frozen at the time of sale.** Commission, price and wallet debit are stored with each
  sale, so changing a rate later never rewrites last week's profit.
- **Wallet float.** One or more loading wallets (retailer SIM, multi-network e-load app,
  recharge portal, e-money store account). Balance = top-ups + rebates + corrections −
  live sales. Low-float alert, "lasts about N days" at the last-7-day pace, and
  **Match to app**: type the balance your loading app shows and the difference is booked
  as a visible correction.
- **Three ways commission is paid**, set per wallet:
  - *Taken off each sale* — wallet charged face − commission.
  - *Credited later as a rebate* — wallet charged full face; the app tracks commission
    earned but not yet credited.
  - *Discount when topping up* — wallet charged full face; you paid less cash than the float
    you got, and the report shows those top-up discounts.
- **Does load pay?** Report for today, yesterday, this week, last week, last 7 days and
  this month: loads sold, load value, cash collected, commission, markup, profit, margin on
  cash, profit per load; breakdown by network and **by denomination**; bars for the last 7
  days and the last 8 weeks (weeks start Monday).
- **Failed loads** can be marked void: kept in the list, counted nowhere.
- **CSV export** of sales and of wallet movements, copied to the clipboard.
- **Offline, private, no account.** One JSON document on the phone. No network calls.

## Who it's for

Sari-sari store owners reselling Globe/Smart/DITO load or doing GCash cash-in (Philippines),
and kirana/mobile shops doing prepaid recharge and DTH top-ups (India) — anyone for whom
load is a steady trickle of tiny sales whose thin margin is never added up.

## Worked example

Globe / TM at an **example** 5% commission (use your own rate) with a ₱1 markup, from a
wallet that takes commission off each sale. One day:

| Sold | Each: price · commission · profit | Profit |
| --- | --- | --- |
| 20 × ₱15 | ₱16 · ₱0.75 · ₱1.75 | ₱35.00 |
| 6 × ₱50 | ₱51 · ₱2.50 · ₱3.50 | ₱21.00 |
| 2 × ₱100 | ₱101 · ₱5.00 · ₱6.00 | ₱12.00 |
| **28 loads, ₱800 load value** | cash collected ₱828 | **₱68.00** |

Commission ₱40 + markup ₱28 = ₱68 profit, **8.21%** of cash collected. The wallet went down
by ₱760 (₱800 − ₱40). The ₱15 loads earned the most in total only because there were many
of them — the per-denomination table makes that visible. This exact example is a test in
`test/report_test.dart`.

## The rules it implements

| Rule | Where it comes from | What the app does |
| --- | --- | --- |
| Commission = face value × your rate | Your telco / distributor retailer terms (they differ and change — check yours) | Rate entered per network in basis points; commission rounded half-up to the centavo/paisa; frozen per sale |
| Profit = price − (face − commission) | Arithmetic | Shown per sale, per denomination, per network, per day and week |
| Wallet debit depends on how commission is paid | Your loading platform's terms | Three modes per wallet: per-sale, rebate later, top-up discount |
| Float = credits − debits, matched to the app | Bookkeeping | Running balance, low alert, days left, correction entries |
| E-money issuance and cash agents (PH) | E-money: BSP Circular No. 1166, Series of 2023 (reported issued 7 February 2023; in force 15 days after publication), which rewrote the e-money rules first set out in Circular No. 649 (2009) — <https://www.bsp.gov.ph/Regulations/Issuances/2023/1166.pdf> (checked 22 Dec 2026; a search on 29 Dec 2026 found no later amendment). Cash agents are covered by separate BSP rules this tool does not name — **check current rules** | **Context only.** GCash cash-in can be logged as a product and its fee as markup; the app performs no KYC, applies no limits and is not an agent system |
| Prepaid instruments and agent KYC (IN) | RBI Master Directions on Prepaid Payment Instruments (2021, listed by RBI as updated to 30 September 2026; a draft replacement was published in April 2026, final version not seen). KYC: RBI Know Your Customer Directions, 2025, issued separately for each type of bank, NBFC and other regulated institution; no 2025 KYC Direction was found for a non-bank wallet (PPI) issuer, so none is named for one; **check current rules** — <https://website.rbi.org.in/web/rbi/notifications/master-directions> (checked 22 Dec 2026) | **Context only.** The app does not perform or record KYC |

Whether you may charge a markup above face value depends on your telco or platform terms and
local rules — check them. No commission rate is preset: every network starts at 0% and the
home screen says so until you enter yours.

## Install and run

Flutter 3.44 or newer (Dart 3.12).

```sh
flutter pub get
flutter run                 # on a connected Android phone or emulator

flutter test                # all the margin, float and report rules
flutter analyze
dart format --output=none --set-exit-if-changed .

flutter build apk --release # Android
flutter build ios --release # iOS, on a Mac with Xcode
```

Code layout: `lib/domain/` is pure Dart (money, margin, float, report, export, presets — no
Flutter imports, enforced by a test); `lib/data/` stores the book; `lib/ui/` is the app.
One runtime dependency: `shared_preferences`, to keep the book on the phone.

## Scope and accuracy — what it does NOT do

- **Not connected to any telco, GCash, Maya, recharge portal or bank.** It does not sell
  load, read your wallet balance or verify a transaction; you log each sale, and "Match to
  app" is how the book is kept honest against the real wallet.
- **Rates are yours to enter.** The app knows no telco's commission schedule and presets
  none. Profit is only as right as the rate you type. Rounding is half-up per sale; your
  distributor may round differently (at most one centavo/paisa per sale).
- **Markup is flat per network.** Fees that step by amount bracket (e.g. cash-in fees per
  ₱500) are entered by overriding the price on the sale.
- **Profit from load alone.** It does not count your time, phone, electricity, or the
  opportunity cost of cash tied up in float.
- **No tax.** It computes no VAT, GST, percentage tax or withholding on commission income
  — commission may be taxable; ask your accountant.
- **No compliance.** No KYC, no e-money limits, no agent registration; regulations above
  are listed for context only.
- **One phone, no backup but yours.** No cloud, no sync, no multi-user. The CSV export is
  the backup; take it now and then. Restore from CSV is not provided.
- English-only interface; pesos or rupees.

MIT licensed. Part of Open MSME.
