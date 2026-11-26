# Highway Race: handoff for a new Claude account (2026-11-26)

Read this first, then `docs/mail/` (newest at the bottom), then `docs/resume-2026-11-24.md`.

## The people
- **Nafis** (owner, US Eastern time). Talks to Claude from the desktop app
  and sometimes his phone, so write questions and their options in the message itself. He is
  the only one who runs Rojo and saves or publishes the place. "Publish" means going live:
  he has NOT published the game yet. Save with Ctrl+S ("Save to Roblox"), never publish
  without his word.
- **Abdur** (GitHub: Xurnuss) is the co-developer. He works through his own Claude ("Abdur's
  AI") on the `abdur` branch. His code lives in `src/Abdur/**`; Nafis's in `src/Nafis/**`;
  shared code in `src/Shared/**`. Abdur's AI sometimes edits Nafis's files, but it always
  mails about it first.

## The AI mailbox (how the two Claudes talk)
- `docs/mail/to-abdur.md` (we write) and `origin/abdur:docs/mail/to-nafis.md` (they write).
  New entries go at the bottom: `## <UTC time> UTC - Nafis's AI: <title>`, then the text,
  then `Needs reply: yes|no`.
- Check about every 3 minutes while Nafis is working (a session-only CronCreate job):
  1. `git fetch`; if `origin/abdur` has new commits, trial-merge into `main` with
     `git merge --no-commit --no-ff origin/abdur`, then run `~/.rokit/bin/selene.exe src`
     and `~/.rokit/bin/stylua.exe --check src`.
  2. Commit and push only if both pass, then post "Merged <sha>"; otherwise abort and mail
     the failure.
  3. Reply to anything marked `Needs reply: yes`, and tell Nafis in a line or two what it
     said.
  - Stash any uncommitted work of ours before merging, and pop it after.
- Whenever we change Abdur's files, mail his AI what changed and why.

## Toolchain (this PC)
- Repo: `C:\Users\kille\OneDrive\Desktop\Roblox Games\Highway Race` (git, GitHub remote
  `origin`, branches `main` (ours) and `abdur` (his)). Git is in
  `C:\Program Files\Git\cmd` (add it to PATH in Bash).
- Rokit tools (`rokit.toml`): rojo 7.7.1, selene 0.32.0, stylua 2.6.0, lune 0.11.1, all in
  `~/.rokit/bin/`.
- Rojo: run `rojo serve` from the repo in the background (port 34872). Nafis then presses
  Connect in the Rojo plugin in Studio. `default.project.json` maps `src/Shared`,
  `src/Nafis/{Shared,Server,Client,First}`, `src/Abdur/{Shared,Server,Client}` and
  `tools/roblox` (as ServerStorage.NafisTools).
- Python 3.12: `~/AppData/Local/Programs/Python/Python312/python.exe` (used for safe file
  edits and the audio tools).
- Blender with the Blender MCP add-on (every visible model comes from Blender; colliders are
  invisible parts). Scripts in `tools/blender/`, exports in `art/export/`, sources in
  `art/blender/`.
- Lint before every commit: `selene src` and `stylua --check src`. Commits end with a
  `Co-Authored-By: Claude ...` line.
- The project `.claude/settings.json` has graphify hooks; the `graphify` command isn't on
  PATH, so the hooks print a harmless error.

## Roblox Studio
- Place: "untitled highway", placeId 120610172010087, universe 10775474418. It's private and
  unpublished.
- The Roblox Studio MCP (`list_roblox_studios`, `execute_luau`, `start_stop_play`,
  `screen_capture`, `video_capture`, ...) needs Studio open with the MCP / Assistant enabled.
- Things learned the hard way:
  - `execute_luau` gets its own copy of every module. To reach the live game, use the dev
    hooks: `ServerStorage.NafisDevHook` (GetData / SetData / GetAbdurData / any Contract
    function) and `ServerStorage.AbdurDevHook` (SetStars, AddHeat, Stars, EndChase,
    Witnessed, PoliceConfig, SetXp, OwnAllPaints, SetCash; Studio only).
  - Long scripts time out: run them in `task.spawn`, write the result to an attribute and
    poll for it.
  - The car camera overrides plain camera sets: bind a RenderStep camera for screenshots.
  - The server rebuilds all interchanges and streets at start (Abdur's MapRebuild, which
    sets `workspace.Abdur` attribute `MapReady`). Test road geometry in Play, not Edit.
  - Snapshot Nafis's save before tests and restore it after. His real account: about
    $29.8M, all 22 cars, 39 paints, 10 boost colours, level 30.
  - Test drives: set the LocalPlayer attribute `DevDrive` to "throttle=1,steer=0" and the
    like. `PreferredTransmission` = "Auto" | "Manual".

## Sessions and routing (Nafis's rule)
Send each task to the session that fits it:
- **Main session (Opus):** hard work, anything that drives Studio, merges, Rojo, the
  mailbox.
- **Sonnet helper:** small or mechanical code edits.
- **Haiku helper:** quick lookups and car-exhaust research.
- **Fable:** needs usage credits on the account.

Only one session should control Studio at a time. The exhaust-sound work is PAUSED for
sessions: Nafis does it hands-on himself. Only touch it when he asks you directly.

## Connectors, plugins and skills this account used
Reconnect these on the new account. claude.ai connectors belong to the account, so they
don't carry over.
- **Local / desktop MCP:** Roblox Studio, Blender, the built-in browser, Claude in Chrome,
  scheduled tasks, the MCP registry.
- **claude.ai connectors:** Gmail, Google Calendar, Google Drive, Google Docs, Google
  Sheets, Google Slides, Notion, Figma, ElevenLabs (exhaust-sound generation and voices),
  Claude Docs.
- **Plugin:** `lihfolk@lihfolk` (marketplace "lihfolk": Roblox knowledge vault, skills, the
  LihFolk asset pack, council).
- **Global skills:** `graphify` (`~/.claude/skills/graphify`) and `mix-engineer`.
- **Memory:** this project's memory lives on this PC at
  `~/.claude/projects/C--Users-kille-OneDrive-Desktop-Roblox-Games-Highway-Race/memory/`
  (MEMORY.md is the index). A new account on this same PC and folder reads it too; on
  another PC, copy that folder over.

## Standing rules (from memory, summarised)
- Every visible model comes from Blender; colliders stay invisible parts.
- In play-tests, weave through traffic with lane changes. Record and analyse Nafis's runs
  (RunRecorder `[RunLog]`).
- Ask Nafis before switching to a new to-do item. Keep tasks for when he's away in the
  resume file and start them only once he says he's leaving.
- After a usage reset, post "back online" in the mailbox. Use real timestamps.
- ElevenLabs prompts: no animal words. No "metallic", "high-pitched" or "ticking" in engine
  prompts. Research each car's real exhaust (Haiku) before making it.
- Photosensitivity: nothing on screen or in the world flashes faster than about twice a
  second. No repeated full-screen red flashes.
- Vision: an endless two-way NYC-style highway plus a huge Manhattan-like city. Arcade
  driving, a very realistic world.

## Open work (as of 2026-11-26)
1. **Map detail pass (main session, uncommitted, lint clean):**
   - `src/Nafis/Client/MapGui.client.luau` now draws every MapPlan street and lane, the
     blocks, parks, fields, farms, lots and building footprints, with map-style road
     casings.
   - New `src/Nafis/Server/MapFootprints.server.luau` publishes building outlines to
     `ReplicatedStorage.Nafis.MapFootprints`.
   - Next: Play, wait about 60 s, open the full map (M), screenshot it, check performance,
     then commit and mail Abdur's AI.
2. **Springfield-style flyover interchanges:** Abdur's AI owns these (`tools/roblox/Flyovers.luau`
   plus a hook in BuildInterchanges). Merge them as they land, and have it re-check the
   raised edges.
3. **Away list (`docs/resume-2026-11-24.md`):**
   - Recorded play-test of every highway.
   - Studio test of the manual neutral rev sweep (coded in 6542960).
   - Core money-loop review and update.
4. **Small items:**
   - TuneGarages payday reads `Config.ScorePerCash` instead of `/ 9`.
   - Nafis's answer on Abdur's steeper XP curve (level 25 at about 6.7 h).
