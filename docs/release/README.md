# Putting GODSEED on Google Play

What is ready and what only Saba can do. Written 25 Dec 2026; check Google's own pages before each step, rules change.

## Only Saba can do these
1. **Developer account** in the Google Play Console (one-time fee, identity check). Decide whose name publishes it. Selling inside the
   game makes the publisher a *trader* for Google's EU rules: name, address, phone and e-mail are then shown on the store page.
   Saba has no registered business: ask an accountant or the tax office first whether the sales need one (Claude is no lawyer).
2. **Payments profile** in the Play Console (bank account, tax details).
3. **An e-mail address for players**, needed on the store page and in `privacy.md` (marked `<contact e-mail>`), and the publisher's name (`<publisher>`).
4. **A web address for the privacy policy** (any public page with the text of `privacy.md`). Then set `AboutCard.PRIVACY_URL`.
5. **Upload key**: made once, kept by Saba, stored as GitHub secrets for the release workflow. Never in the repository.
6. **Closed test**: personal accounts made after 13 Nov 2023 need at least 12 testers for 14 days in a row before production.
7. **Name check** for GODSEED: a trade mark search at EUIPO and a search in the stores.

## In-app products (one-time products, exactly these ids; the prices are proposals)
| Id | EUR | What |
|---|---|---|
| ichor_80 | 0.99 | 80 Ichor |
| ichor_450 | 4.99 | 450 Ichor |
| ichor_1000 | 9.99 | 1000 Ichor |
| ichor_2200 | 19.99 | 2200 Ichor |
| ichor_6000 | 49.99 | 6000 Ichor |
| ichor_13000 | 99.99 | 13,000 Ichor |
| starter_pact | 1.99 | Starter Pact |
| temple_tithe | 4.99 | Temple Tithe (30 days, no renewal) |
| season_pass | 9.99 | Season Pass |
| look_ember | 4.99 | Blue Flame |
| look_tide | 4.99 | Blood Tide |
| look_verdant | 4.99 | Autumn Court |
| look_umbra | 4.99 | Ghostlight |
| look_aurum | 4.99 | Moonsilver |
| looks_all | 14.99 | All five looks |

## Answers for the Play Console's forms (one-player version)
- **Data safety**: no data collected, none shared. The game has no account, no analytics, no advertising. Purchases are handled by Google Play
  (Google's own processing does not count as collection by the app). Data stays on the phone and goes with the app. *Fill it in again
  before the online version: accounts, names and chat are collected data.* **The online client is in the code since 25 Dec 2026, but no player can
  reach it while the project setting `godseed/online/url` is empty.** Before an address goes in: declare a user-chosen name, chat messages and
  an account number (collected, needed for the game, encrypted on the way, deletable in the app: Settings > Online account), and give Google a web
  address where deletion can be asked for without the app; `privacy.md` needs the same (server/README.md "Personal data").
- **Ads**: no. **App access**: everything is open, no login.
- **Content rating (IARC)**: strategy game; fantasy violence without blood; no sexual content, no drugs, no strong language; no gambling and no
  paid random items; digital purchases: yes; no user interaction in the one-player version (*yes with the online version: chat*).
- **Target audience**: 13 and over (not made for children; the shop asks for the age and caps spending under 18).
- **Category**: Game, Strategy. **AI content**: pictures, voices and music were made with AI tools; Google asks about AI only where the app itself
  generates content for the player, which this one does not.
- **Permissions**: internet, notifications (asked for in the game), start after reboot (planned notifications), billing.

## Files here
`privacy.md` (privacy policy), `store_listing.md` (title, short and full text in seven languages, picture list).
