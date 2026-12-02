# Disorder - Item Manager

A bag-sorting addon for WoW: Forever (a Classic-era client): the player ranks kinds of items in a list (the
Ordering), and the bags sort themselves into that order. Lua, no build step: the game loads this folder as
`Interface/AddOns/Disorder_ItemManager`. Developer tools are a separate addon in a separate repo, checked out
beside this one: `../disorder-itemmanager-debug` (players never get it).

## Read first, and what to skip

The docs are in `docs/`; only this file and the README are at the root.

- `docs/NOTES.md`: how it works now, the writing style, what the game does, decisions in force. Read it first.
- `docs/TODO.md`: what's next, in order, and everything still open.
- `docs/REDESIGN.md`: the agreed drag-and-drop redesign of the Ordering window, not built yet.
- `docs/HISTORY.md`: lookup only. Old designs, the version log, benchmarks, dropped ideas in full. Most of it describes
  code that no longer exists. Don't read it through; search it when a question needs the past ("why didn't we...").
- `README.md`: the player's guide, then a short developer section with the checks.

## Checks

Run from this folder after every change; all must pass before a change is called done. They cover the debug
addon too when its repo is beside this one.
- `sh dev/check_globals.sh`, `lua dev/files_check.lua`, `lua dev/text_check.lua`, `lua dev/parens_check.lua`,
  `lua dev/resolve_check.lua`,
  `lua dev/rules_check.lua`, `lua dev/ranking_check.lua`, `lua dev/setup_check.lua`
- `lua dev/sim.lua <SavedVariables/Disorder_ItemManager.lua> [seed]`: the real sort against mocked game APIs,
  using a bag scan from the debug addon's save; try a few seeds. `SIM_KEEP_RULES=1` uses the save's own rules.
- A test of new behaviour should fail without the change: check that it does.

## Working with the user

- Build or change something only on a clear yes to that proposal; a "yes" may be answering a different question.
- Commit only when the user says so. Work goes on `main`, except a big redesign, which gets its own branch (the
  Ordering redesign is on `redesign`), merged when the user says. The game runs whatever branch the folder has checked
  out. Commit messages end with the Co-Authored-By line.
- Only the game can confirm a change: the user tries it in game. A /reload picks up any change, new files and new
  saved variables included (Forever; see docs/NOTES.md). Their saves (and the debug addon's sort trace) are
  written on /reload or logout, in the game's `WTF/Account/<account>/SavedVariables/`: read the trace there when
  something looked off.
- "Check the screenshot" means the newest file in the game's `Screenshots/` folder, beside `Interface/` and `WTF/`
  (`WoWScrnShot_MMDDYY_HHMMSS.jpg`). The user takes them in game; they don't arrive as attachments. Read the image file
  to see it.
- No parentheticals in UI text without asking. Don't add features that advise players what to do with their items.
- Player-facing words live in `Text.lua`; follow the writing style in `docs/NOTES.md`.
- Keep these docs current as part of the work: findings and decisions go in `docs/NOTES.md`, open items in
  `docs/TODO.md`, and what's done or dropped moves to `docs/HISTORY.md`.
