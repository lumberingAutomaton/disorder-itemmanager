# Disorder: how we work

How to work on Disorder with the user: the rules, the habits that have worked, and the checks. Read it before
starting.

## Agreeing and building

- Build or change something only on a clear yes to that proposal; a "yes" may be answering a different question.
- Start with the simplest version that could work, and add complexity only when trying it shows a need (user,
  2026-12-01: "we can start the easy way"; the aiming triangle and the menu flip stayed out until needed).
- Describe changes precisely. The user reads summaries closely, and a wrong description costs more than a wrong line
  of code (2026-12-01: "Hold out replaces Special bags" was wrong, though the code was right; the user stopped the
  work to check). Say what each word replaces, not what it's near.
- Before handing over UI code, check its layout for traps: two anchors that disagree (a left edge at one height, a
  right edge at another), hit areas that freeze the pointer, panels that cover what the user needs to reach next.
  Several of these were caught only by reading the code back.

## Trying it in game

- Only the game can confirm a change: the user tries it. A /reload picks up any change, new files and new saved
  variables included (Forever; see NOTES.md). The game runs whatever branch the repo folder has checked out.
- Tuning goes by what the user sees, not by guessing: they send screenshots and say what feels off, and each round
  changes one or two numbers (the zone delay went 1 s, 0.5, 0.3, 0.4).
- "Check the screenshot": in-game ones are the newest file in the game's `Screenshots/` folder, beside `Interface/`
  and `WTF/` (`WoWScrnShot_MMDDYY_HHMMSS.jpg`); desktop ones (a browser page, say) are in the user's desktop
  screenshots folder. Look at both and take the newest; read the image file to see it.
- Saves, and the debug addon's sort trace, are written on /reload or logout, in the game's
  `WTF/Account/<account>/SavedVariables/`. When something looked off, read the trace there.

## Text and features

- No parentheticals in UI text without asking (dev/parens_check.lua enforces it).
- Don't add features that advise players what to do with their items.
- Player-facing words live in `Text.lua`; follow the writing style in NOTES.md.

## Git

- Commit only when the user says so. Work goes on `main`, except a big redesign, which gets its own branch,
  merged when the user says. Testers pull `main`. (The Ordering redesign merged 2026-12-10; the tag `before-redesign`
  is `main` as it was.)
- Commit messages end with the Co-Authored-By line.
- Both repos push over SSH.

## Checks

Run from the addon folder after every change; all must pass before a change is called done. They cover the debug
addon too when its repo is beside this one (`../disorder-itemmanager-debug`).
- `sh dev/check_globals.sh`, `lua dev/files_check.lua`, `lua dev/text_check.lua`, `lua dev/parens_check.lua`,
  `lua dev/resolve_check.lua`, `lua dev/rules_check.lua`, `lua dev/ranking_check.lua`, `lua dev/setup_check.lua`,
  `lua dev/autosort_check.lua`, `lua dev/custom_check.lua`
- `lua dev/sim.lua <SavedVariables/Disorder_ItemManager.lua> [seed]`: the real sort against mocked game APIs, using
  a bag scan from the debug addon's save; try a few seeds. `SIM_KEEP_RULES=1` uses the save's own rules.
- A test of new behaviour should fail without the change: check that it does.
- `luac -p <file>` catches syntax errors quickly. There's no JavaScript engine on this machine, so a web page (a
  mockup, say) can't be run or tested here.

## Keeping the docs current

Part of the work, not after it: findings and decisions go in NOTES.md, open items in TODO.md, what's done or
dropped moves to HISTORY.md.
