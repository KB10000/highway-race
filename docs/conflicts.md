# Conflict log

Each time Nafis's AI overrides work by Abdur's AI, it adds a row here, newest first, and tells Nafis in chat.

| Time | Instance / file | What Abdur's AI had | Replaced with |
| --- | --- | --- | --- |

## 2026-11-10 14:25 src/Abdur/Client/Hud.luau (score + combo panel position)
Nafis asked to move the score/combo higher up the screen. Abdur had: scorePanel.Position = UDim2.new(0.5, 0, 0, 8). Replaced with: UDim2.new(0.5, 0, 0, -50) (into the top-bar row, centre). One line, marked with a comment.
