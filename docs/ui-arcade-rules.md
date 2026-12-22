# Arcade UI rules (Highway Race)

Short research pass, 2026-12-18. Feeds the Figma file "Highway Race – Arcade UI" and
`src/Abdur/Client/UiKit.luau`. Sources are at the bottom.

## What we looked at

- **Top Roblox driving / simulator games** (Driving Empire, Car Dealership Tycoon, Pet
  Simulator style shops, Tower Defense Simulator, as cited in Roblox's own UI guide): fat,
  rounded, high-saturation buttons with a dark outline and a darker "lip" under them so they
  look pressable; currency top-centre or top-left; one big call-to-action per screen; shop
  cards in a grid with the price on a coloured pill; red price when you can't afford it;
  close is always a square red X, top-right of the dialog. [1]
- **Readability / click-through**: touch targets of at least 44 pt (iOS) / 48 dp (Android),
  with space between them; spacing matters as much as size. [2][3] Text needs 4.5:1 contrast,
  large/bold text 3:1, and button edges/icons 3:1 against what's behind them. [4] On phones
  the bottom-left (thumbstick) and bottom-right (jump / our car buttons) are taken, so put
  actions top or centre-bottom, never in those corners. [1][5] Every action should work by
  touch, key and gamepad. [5] Keep the HUD to the essentials; more than ~5 permanent pieces
  is clutter. [6]
- **Juice**: give more feedback than the input needs, but fast: react on the same frame as
  the press. [7][8] A pressed button reads as a squash; a spring brings it back. [9][10]
  Things that appear should ease out (decelerate into place). [8] Every interaction gets a
  sound. [8] Juice must echo the game (here: speed, neon, arcade cabinets), and when a popup
  is up the rest of the UI should step back. [8][11]

## Rules

1. **One hero button per screen**, in the brand yellow. Everything else is secondary
   (dark) or ghost. Danger (sell, reset) is red. Close is a square red X, top-right.
2. **Chunky buttons**: 3 px dark outline, a 4 px darker lip under the face, rounded 10 px,
   heavy font (Fredoka One / Builder Sans Black), ALL CAPS, short labels (1–2 words).
3. **Size**: at least 44×44 px on phones (48 preferred), 8 px between buttons. Text at
   least 14 px on phone, 16 px on desktop.
4. **Contrast**: dark text on yellow/lime, white text on dark, red and blue. Never grey on
   grey. Disabled = 45 % opacity and no lip, so it looks flat and un-pressable.
5. **States**: idle, hover (lift 4 %, brighter), pressed (squash to 92 %, lip gone, face
   drops 3 px), disabled (flat, faded). Selected = yellow outline.
6. **Motion**: press in 60–80 ms (Quad out); release springs back in ~250 ms (Back out,
   small overshoot); hover 120 ms. Panels open by scaling 0.9 → 1 with Back out in 200 ms.
   No motion longer than 300 ms on anything you click often.
7. **Sound**: every action has one, all from `UiKit.Sounds` (one matched family, own "Menus"
   volume in Settings). Buttons pick theirs by their words (Select, Confirm, Back, Toggle);
   set the attribute `UiSound` to choose another. Disabled buttons play Denied, panels Open /
   Close, text boxes Type, lists Scroll. Small random pitch so repeats don't grate. Only
   Roblox-provided or licensed sounds.
8. **Haptics**: light pulse on gamepads where supported; nothing on phones yet (Roblox
   haptics on touch are not reliable across devices).
9. **Phone safe zones**: nothing in the bottom-left thumbstick area or the bottom-right
   car-camera / touch-button area (keep ~170 px from right and ~150 px from bottom clear).
   Menus open from the top-right MENU button.
10. **HUD**: speed is the biggest number on screen (bottom-centre); cash top-left;
    wanted stars top-centre; score/combo under them; minimap top-right (desktop) or
    behind the MAP button (phone). Panels hide the HUD while they're open.
11. **Shop / garage cards**: picture, name, one stat bar, price pill. Locked = dim with a
    lock; can't afford = red price; owned = green tick.
12. **Rewards**: crate reveals and level-ups get the big juice (glow, burst, count-up),
    ordinary buttons only get the small juice. Don't shake the whole screen for a click.
13. **No lag**: one UIScale per button, tweens only on press/hover, no per-frame loops.

## The arcade racer look (2026-12-22)

Abdur's call: arcade, alive, good to use, never childish. (A cartoon road-sign look was tried
the same day and dropped.) Built from `src/Abdur/Client/ArcadeKit.luau`.

- **Shapes**: near-black slabs, corners 4 to 10 px, ends cut on a slant (`ArcadeKit.Slant`). No
  tilted panels, no cream paper, no fat cartoon outlines.
- **Colour**: one hot colour per thing on a dark base: a strip, an edge, a block. Cyan = go here,
  orange = warning, lime = done or safe, red = trouble, yellow = money and the main button.
- **Type**: Montserrat heavy italic for titles and buttons, Sarpanch for money, Roboto Condensed
  italic for shortcuts and clocks, Builder Sans for reading, Press Start 2P for tiny captions only.
- **Alive**: something always moves, slowly: the light round a panel's edge, stripes on card
  headers, a blinking caption. Run loops through `ArcadeKit.WhileShown` so closed panels cost
  nothing. New orders flash and slide in, totals count up, results get a rank.

## Palette and type

| Token | Hex | Use |
|---|---|---|
| Night | #0D0B1A | panel fill |
| Panel | #1A1730 | cards, rows |
| Line | #2E2A4D | outlines inside panels |
| Ink | #0A0814 | button outline, text on bright |
| Yellow | #FFD60A | hero / brand |
| Pink | #FF3D8B | combo, EXOTIC, highlights |
| Cyan | #2EE6FF | nitro, info, selected tab |
| Lime | #7CFF4F | money gained, owned, go |
| Red | #FF4545 | close, danger, wanted |
| White | #FFFFFF | text |
| Muted | #A9A3C9 | secondary text |

Type: **Fredoka One** for titles and buttons (Roblox built-in), **Builder Sans
Bold/SemiBold** for body, **Builder Mono** for numbers that tick (speed, cash).

## Sources

1. Roblox Creator Hub, "UI and UX design": https://create.roblox.com/docs/production/game-design/ui-ux-design
2. Google Android accessibility help, "Touch target size": https://support.google.com/accessibility/android/answer/7101858
3. Smashing Magazine, "Finger-Friendly Design: Ideal Mobile Touchscreen Target Sizes": https://www.smashingmagazine.com/2012/02/finger-friendly-design-ideal-mobile-touchscreen-target-sizes/
4. WebAIM, "Contrast and Color Accessibility": https://webaim.org/articles/contrast/ and W3C, "Understanding SC 1.4.3": https://www.w3.org/WAI/WCAG22/Understanding/contrast-minimum.html
5. Roblox Creator Hub, "Adaptive design guidelines": https://create.roblox.com/docs/production/publishing/adaptive-design
6. creation.dev, "Roblox UI design best practices": https://www.creation.dev/blog/roblox-ui-design-best-practices
7. Pichlmair & Johansen, "Designing Game Feel. A Survey" (arXiv 2011.09201): https://arxiv.org/pdf/2011.09201
8. GameAnalytics, "Squeezing more juice out of your game design": https://www.gameanalytics.com/blog/squeezing-more-juice-out-of-your-game-design
9. Dribbble, "Disney principles of animation in UI interactions": https://dribbble.com/stories/2020/07/27/disney-principles-of-animation-ui-interactions
10. Game Developer, "Instant game feel – springs explained": https://gamedeveloper.com/game-platforms/instant-game-feel---springs-explained
11. Game Developer, "6 mistakes that'll drain the juice out of your game": https://gamedeveloper.com/design/6-mistakes-that-ll-drain-the-juice-out-of-your-game

## Sound credits

UI sounds: "Material Design sound resources" by Google, licensed under CC BY 4.0
(https://creativecommons.org/licenses/by/4.0/), used from the Roblox Creator Store with pitch and
volume changes. The two whooshes are from Roblox's own UI sound pack.
