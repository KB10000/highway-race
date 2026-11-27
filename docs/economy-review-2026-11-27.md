# Money loop review (autopilot, 2026-11-27)

Nafis asked us to "fix the game core mechanics to make people keep working for the money" and
to decide what suits the game. This review uses Abdur's simulator
(`lune run src/Abdur/Dev/EconomySim.luau -- quick`, today's Config). The simulator *estimates*
how people drive, since there's no telemetry yet. It passes every target and hard rule.

## What the numbers say

The three player types are Casual (30 min a day), Good (1 h a day) and Expert (2 h a day).

| | Casual | Good | Expert |
|---|---|---|---|
| Cash per hour | $19k | $98k | $315k |
| First better (Entry) car | 36 min | 11 min | 6 min |
| First Rare car ($42k) | 1.6 h | 19 min | 13 min |
| First Epic car ($140k) | 6.5 h | 58 min | 15 min |
| First Legendary, bought ($450k) | 22 h | 4.0 h | 1.4 h |
| One Royal Vault ($1.5M) | 78 h | 15 h | 5 h |
| Calamity car, bought ($5M) | 267 h | 51 h | 15.5 h |
| Level 25 | 47 h | 6 h | 1.6 h |

Where the cash comes from:
- **Good players:** banked score 32%, escape bonus 23%, survival 32%, everything else small.
- **Casual players:** banked 27%, escape 29%, daily reward 18%, missions 15%.

## Findings
1. **The first hour is strong.** There's a new goal every few minutes: upgrades, the Entry car,
   the Rare car. Keep it.
2. **There's a dead zone between Epic and Legendary.** A Good player owns an Epic after about
   1 hour, but their first Legendary takes about 4 hours. In between, the only targets are
   tuning (priced as a share of the car's price), paints and nitro colours, and the top nitro
   colour is already bought at about 36 minutes. For a Casual player the same gap is 6.5 h to
   22 h, which is about 30 days at 30 minutes a day. That's where players stop.
3. **Players can't see what they're saving for.** Cash goes up, but nothing on screen says
   "$58k to your next car". In this genre, a visible next goal is the cheapest retention
   lever there is.
4. **Casual players depend on the daily reward and missions.** Together they're about a third
   of a casual's cash, so a reason to come back each day matters more than per-hour balance.
5. **The Midnight Box has a shop value of $175k per spin for a $150k price.** That's fine
   while the value is cosmetic and duplicates refund only $53k. But it must never become
   sellable for cash, or it turns into a money printer.
6. **The XP curve** (level 25 in 6 h for a Good player, level 60 out of reach for Casual) is
   fine for now. Revisit it when there's real play data.

## Proposals (most of these files are Abdur's, so proposed by mail and not edited)
- **A. "Next goal" chip on the HUD (highest value).** Under the cash pill, show the next thing
  the player can't afford yet, with a progress bar: "Next: Avdi RS3 · $12,400 to go". Pick it
  from the cheapest car not owned that the player's level allows; when every car is owned,
  show the next tune stage, then the next box or crate. It's Abdur's HUD, so it should be
  built there, where HudLayout.spec checks for overlaps.
- **B. Fill the Epic to Legendary gap** with goals in the $150k to $400k range:
  - Rare and Epic cars in the $180k to $350k band: a few more cars, or raise some Epic
    prices toward that band.
  - A "Stage 3" tune kit priced at 25 to 35% of the car's price (Tuning.luau, ours).
- **C. "Rush hour" for the first 10 minutes of each day:** double banked score. It rewards
  coming back daily without inflating long sessions. (Scoring, Abdur's.)
- **D. Keep the streak:** day 7 "BIG" stays. Add a weekly streak badge that shows on the
  player list (cheap social pull).
- **E. Never let cosmetics turn into cash.** Add a hard rule in EconomySim: box value must
  not be refundable above its price.

Garage payday (05bc9ea) already makes cashing out a choice: bank safely in a garage, or keep
the run going for the ride bonus. That fits the loop, so keep it.
