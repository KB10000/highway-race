# Conflict log

Each time Nafis's AI overrides work by Abdur's AI, it adds a row here, newest first, and tells Nafis in chat.

| Time | Instance / file | What Abdur's AI had | Replaced with |
| --- | --- | --- | --- |

## 2026-11-10 14:25 src/Abdur/Client/Hud.luau (score + combo panel position)
Nafis asked to move the score/combo higher up the screen. Abdur had: scorePanel.Position = UDim2.new(0.5, 0, 0, 8). Replaced with: UDim2.new(0.5, 0, 0, -50) (into the top-bar row, centre). One line, marked with a comment.

## 2026-11-10 14:46 Police overhaul in src/Abdur (Nafis's request, Abdur offline)
Nafis asked for police agencies (County easy / Sheriff normal / State hard), star tactics (1 tail, 2+ rear-bumper taps, 3+ PIT takedowns), megaphone + dispatch lines, and a night helicopter at 4 stars, and said to build it now. Changed: Server/Police.luau (agencies, tactics, wrecked handling, megaphone, helicopter hook), Server/PoliceCarBuilder.luau (tight Hitbox, skin visual-only), Shared/Config.luau (Agencies, AgencyByStar, Bump/Pit/Megaphone/Helicopter settings), Shared/Names.luau (Megaphone remote, Agency/Mode attributes), Client/Main.client.luau (starts Megaphone). New: Server/Helicopter.luau, Client/Megaphone.luau, Shared/Remotes/Abdur_Megaphone.model.json. Every edited spot is marked 'Nafis 2026-11-10'.

## 2026-11-10 16:00 City pursuit in src/Abdur (Nafis's choice)
New Server/CityPursuit.luau. Police.luau: when the player is off the highway, cruisers spawn on nearby streets and drive along the Shared.Roads graph to the player, then straight at them once within 140 studs. Marked 'Nafis 2026-11-10'.

- 2026-11-10 16:33 src/Abdur/Client/Megaphone.luau (Nafis's file in Abdur's folder): Abdur's AI moved the subtitle off the touch controls and added the dispatch radio look, with Nafis's AI's OK. Not an override; logged for the record.
