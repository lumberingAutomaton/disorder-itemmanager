# Plan: restructure Sediment into Disorder - Item Manager

Agreed with the user 2026-11-27. For players: a new name, one section fewer, no welcome screen. For the code:
smaller and clearer, and the saved data matches what the UI shows. Every phase ends with all checks passing,
then a stop for the user to try it in game; commits only when the user says so.

## Decisions

- [x] Name: **Disorder - Item Manager**. "Disorder" is the brand, "Item Manager" the product; the user's other
      addons may join the brand later (see "The Disorder family" below). In the game it's just "Disorder"
      where space is short (chat prefix, window title).
- [x] Folder `Disorder_ItemManager`, saved settings `DisorderItemManagerDB`, debug addon
      `Disorder_ItemManager_Debug` (user's OK, 2026-11-27).
- [x] Command: `/dim` (the initials; user, 2026-11-27). `/disorder` stays free for the family (a shared
      window one day); the pattern would give `/dqt`, `/dvf`, `/dpm` to the others.
- [x] Store the **Ordering** as a list instead of weight numbers.
- [x] Item entries keep their item's name in the saved data, so they never show as "item 6218" when the
      game hasn't loaded that item this session (seen in History's hover list, 2026-11-27).
- [x] Sections: **Ordering**, **Options** (Timing on top, then Special bags: the bags you have, the fill
      switch, the kept-out list), **History**.
- [x] No welcome screen. The first time Ordering opens with nothing in it, it lays out the default order by
      itself (what Start Fresh does now, without asking: there's nothing to lose yet), including turning on
      the Combined Backpack. The ? button goes with it. `Start Fresh` stays at the bottom of Ordering.
- [x] Rename at the same time as the file split.
- [x] Old saves: the main addon never reads them. No backward compatibility at all (user, 2026-11-28): the
      list version neither reads nor converts the weights, and there's no converter; the player rebuilds the
      order (Start Fresh). The rules in the weights format, from Disorder's and Sediment's saves, are backed up
      in the SedimentSort repo (`backups/2026-11-28`, 7e3914b).
- [x] Work on a feature branch, `disorder`, checked out in its own folder (see Phase 0).
- [x] Its own repo (user, 2026-11-28), instead of renaming SedimentSort: Disorder is a new product (name,
      folder, saved settings, command), and Sediment stays frozen. See Phase 0.

## Phase 0: working setup

The game loads the addon straight from the repo folder (the AddOns symlink), so switching branches in that
folder would hand the game a half-built addon. A second checkout of the same repo keeps the old one playable.

- [x] Create the branch `disorder` and check it out in a second folder, `~/Source/Disorder-wip` (a git
      worktree: same repo, same history, its own folder).
- [x] After Phase 1 creates its `.toc`: link the new addon folder and its debug addon into AddOns.
- [ ] The rule while both exist: enable only one of Sediment and Disorder in the AddOns list. Two sorters at
      once would fight over the bags.
- [x] Own repo (2026-11-28): github.com/lumberingAutomaton/disorder-itemmanager, checked out in
      `~/Source/disorder-itemmanager`, with the whole history (Sediment's commits included: NOTES.md refers to
      them). `main` there is the `disorder` branch as it was (a1180b8). The AddOns links `Disorder_ItemManager`
      and `Disorder_ItemManager_Debug` point at it. Sediment's last release is tagged `sediment-0.20.0`
      (695fdb3) in the SedimentSort repo.

## Phase 1: rename and split (no change in behaviour)

- [x] New `.toc` (title "Disorder - Item Manager", version 0.21.0, saved settings `DisorderItemManagerDB`),
      `/dim`, window and frame names, the debug addon (`Disorder_ItemManager_Debug`), the addon's name in
      Text.lua.
- [x] One file per feature (load order): `Text.lua`, `Rules.lua` (from Weights.lua), `Bags.lua`, `Sound.lua`,
      `Sort.lua`, `AutoSort.lua`, `Settings.lua` (only the window: frame, section list, placement, closing in
      combat, shared helpers in `Settings.UI`), `Overlays.lua` (Select Mode and the outlines, from
      Settings.lua), `Popup.lua` (the popup only), `Ordering.lua` (from Order.lua), `Options.lua` (Timing and
      Special bags, still two sections until Phase 2), `History.lua` (the section), `Debug.lua`,
      `SortButton.lua` (the sort button, the gear, the sweep), `Core.lua` (start-up, events, /dim).
- [x] Each section registers itself with the window (`Settings.AddPage`: build, onShow, onHide,
      onWindowHide, refresh), so the window knows nothing about what's in them.
- Differences from the plan, all to keep this phase mechanical:
  - [x] `Debug.lua` is new: the Debug group's sections, the test bench and the bag scan, gathered from
        Settings.lua, Popup.lua and Sediment.lua. It moves into the debug addon in Phase 3.
  - [x] History's saves stay in `Rules.lua` for now; they move to `History.lua` with the data change
        (Phase 4), which rewrites them anyway.
  - [x] The rules module keeps its code name `ns.Weights` until Phase 4 renames it with the data change.
- [x] Tests and dev scripts follow the new file and frame names; nothing else in them changed. All checks
      and the simulator pass.
- [x] The user tries it in game ("basically an in place copy and code split"); commit. The Sediment AddOns
      links were removed at the user's request; the game loads only Disorder now.

## Phase 2: the player-facing changes

- [x] One **Options** section: Timing (wait after changes, smoothness) on top, then Special bags. The section
      list is Ordering, Options, History (and the Debug group with the debug addon).
- [x] No welcome screen and no ? button: the first open with nothing ordered lays out the default order (what
      Start Fresh does, without asking), once per install (`DisorderItemManagerDB.laidOut`), so a list
      emptied on purpose stays empty. The welcome's Close word went from Text.lua.
- [x] README (Getting started, Options), help text and the click-through test follow (the test now also
      checks that an emptied list stays empty, and stops visiting the long-gone "Sorting" section).
- [x] All checks and the simulator pass.
- [x] Also, from the user's in-game review: Start Fresh (and the first open) lays out only Hearthstone, the Empty
      Space and Gray Quality; a removed row's Undo stays until Ordering closes, under the row that was above it.
- [x] Bug found while testing (it predates the refactor: Sediment 0.19 did the same; see NOTES.md, "Moving an
      item again mid-flight"): fast edits made the game drop moves and leave items locked until a client
      restart, and the sort then waited for ever. Fixed: one swap waiting for the game at a time, for every sort
      (auto-sort already worked that way); locked slots are sorted around quietly; edits settle 0.5 s before
      sorting. Debug addon: a sort trace, and a red overlay on any locked item.
- [x] The user tried it in game ("so far, so good"); commit.

## Phase 3: debug code into the debug addon

Order of work (triage with the user, 2026-11-28; TODO.md): the swap lanes work first, then Phase 4, then this
phase, so the final debug tools move once. Review, 2026-11-28: the lane defaults first, then Phase 4's leftovers
(below Phase 4), then this phase, so the code that moves already has its final names. Then Phase 3b (simplify),
then Phase 6.

Built 2026-11-29:
- [x] The settings window lets another addon add a group of sections (`Settings.AddGroup`, before or after the
      window is built); the built-in Debug group and `Settings.DebugOn` are gone.
- [x] The sort engine gets small hooks: `Sort.Watch(fn)`, called at a sort's start and finish (with what it did).
      Frame timing needs no hook: the debug addon times frames itself and asks `Sort.IsRunning()`. The test lanes
      are two fields the debug addon sets (`Sort.testLanes`, `Sort.testOnePerFrame`), nil for players.
- [x] Moved into the debug addon (`Debug.lua`, `Bench.lua`): the test bench (scrambles, recent sorts, the status
      line under the bag's search box), frame-time tracking, the Testing, Tools and Files sections, Scan bags,
      Mute test, Auto-sort status (on `AutoSort.Blockers()`, which auto-sort's own check now uses too), the sort
      trace, the red overlay on locked items. Kept in the engine: `Sort.Scramble`, the sort toward a given layout
      (it's woven into the sort loop).
- [x] The debug addon has its own save (`DisorderItemManagerDebugDB`); its first load moves the debug data out of
      the Item Manager's save. It reaches the Item Manager through one global, `DisorderItemManager`.
- [x] Its own repo (user, 2026-11-29: testers will clone or pull, and a clone mustn't carry the debugger; no
      build step): `~/Source/disorder-itemmanager-debug`, the addon's files at its root, with `dev/trace_report.lua`.
      The AddOns link `Disorder_ItemManager_Debug` points at it. The Item Manager's checks cover it when it's
      checked out beside this repo (or `DISORDER_DEBUG`), and skip it otherwise. GitHub repo: the user's call.
- [x] The main addon keeps only what players use (`Debug.lua` is gone from it). `dev/files_check.lua` covers both
      `.toc` files; `dev/check_globals.sh` and `dev/text_check.lua` cover the debug addon too.
- [x] Checked: without the debug addon, nothing of it runs or saves. The only OnUpdate handlers left in the main
      addon run while they're needed (the sweep, the sender, a drag); dev/sim.lua, which runs without the debug
      addon, asserts that no debug data reaches the player's save.
- [ ] All checks pass; the user tries it in game; commit.

### Phase 3b: simplify (user, 2026-11-28; after Phase 3, before Phase 6)

The restructure so far moved and renamed more than it removed: the main addon grew from 5,268 lines
(Sediment 0.20.0) to 5,845 (2026-11-28). This pass is for smaller, tighter code, with nothing players use removed
and no change in behaviour.
- [ ] Measure: code lines in the main addon, comments and blank lines left out (comments are Phase 6's job), so
      the number shows the code itself: `cat *.lua | grep -vE '^\s*(--|$)' | wc -l` from the addon folder.
      4,782 on 2026-11-28; **4,256 after Phase 3** (2026-11-29): the baseline.
- [ ] Target: at least 15% fewer code lines than that baseline: 3,617 or fewer.
- [ ] Look first at: the Ordering section (`Ordering.lua`, the largest file after `Sort.lua`), `Settings.lua`
      and its shared UI helpers, History (`History.lua` and History's half of `Rules.lua`), and what's left of
      the code written for the weights or for problems that are gone (the per-file load marks and the login
      check for missing files, and anything only the old data or old settings needed).
- [ ] What to look for: duplicated code, code kept for features or settings that were removed, special cases a
      simpler shape would make unnecessary, and helpers used once.
- [ ] Each cut goes past the user first when it changes anything a player sees or a check covers; checks are
      only changed to follow code that moved, never to make a cut pass.
- [ ] All checks pass; the user tries it in game; commit.

## Phase 4: the Ordering list becomes the data

Done 2026-11-28, and the user's call: the list version is `main` ("let's commit to it", after trying it in game).
The last weights version is tagged `disorder-weighted`.

Two candidates (user, 2026-11-28): `main` keeps the weights (the working version); Phase 4 is built on a
branch, `listed`, in a second worktree. If listed looks good it becomes `main`; if not, `main` stays weighted.
- No backward compatibility (user, 2026-11-28): listed keeps its list in its own saved key and ignores the
  weights entirely (it doesn't read, convert or clear them), so they stay in the save untouched and switching
  back to `main` happens to keep working. Back up the WTF file before switching anyway.
- Shared work (lane defaults, fixes, Phase 3) goes on `main` and is merged into `listed`, never the other way,
  so the comparison stays fair.
- Switch in game by pointing the AddOns links at the other checkout (/reload if both have the same files,
  otherwise restart).
- Looking good means: the equivalence check passes (the same rules give the same order), measurably less code,
  and it feels the same or better in game.

- [x] New saved format: the Ordering as an ordered list of entries, the Empty Space being one of them; an
      entry can hold more than one rule (Quest Items holds the quest flag and the Quest group). An item entry
      also keeps the item's name (and icon), updated whenever the game tells us the name. Keep out of special
      bags as today. History saves hold the same list, names included; History starts empty (old History saves
      are in the weights format: backed up, not converted).
- [x] An item's place = the position of the entry that decides it (most specific match: item, flag,
      group/part, group). Above the Empty Space packs from the top, below it from the bottom; items not
      ordered yet stay next to the Empty Space, as today. Inside an entry, the partial order as today (items keep
      their order, identical stacks together, groups rotated between the ends).
- [x] **Equivalence check before deleting anything:** a dev check that runs the old code (kept in dev/ only)
      and the new code on thousands of random rule sets and real bag scans, and requires the same item
      order every time. (Behavior only; saved data isn't carried over.)
- [x] Move onto the list: Ordering (drag, x and Undo, Select Mode adds, "Sort X as"), Start Fresh's default
      order, the popup (what decides, Add), History (save, Load, summary, tooltip).
- [x] Remove: weight numbers, `sinkLine`, renumbering after every move, the tie and Empty Space special
      cases that numbers needed, every migration and old-layout conversion, the clearing of retired
      settings.
- [x] The simulator and checks move to the new format (resolve, ranking, rules, the click-through test).
- [x] All checks pass; the user tries it in game; commit.

### Phase 4 leftovers (review, 2026-11-28; before Phase 3)

- [x] Rename the rules module: `ns.Weights` was to be renamed with the data change (Phase 1 note) and wasn't.
      Also `Weights.SinkLine()`, `item.weight`, and the weights and sink line wording in `Sort.lua`'s header and
      comments. Names follow the list: positions and the Empty Space. Done 2026-11-28: `ns.Rules`,
      `Rules.EmptySpace()`, `item.place` (and the popup levels' `place`); `Settings.UI`'s `WeightChanged` and
      `FormatWeight` became `RulesChanged` and `FormatNumber`; "weight popup" is "popup" in comments and checks.
- [x] Delete `dev/old_rules.lua` and `dev/equivalence_check.lua`: they were for the switch (equivalence passed,
      3000 random orders) and the list version is settled. The weights version stays in history
      (tag `disorder-weighted`). `dev/sim.lua`'s SIM_KEEP_RULES no longer reads weights-format saves either.
- [ ] All checks pass; the user tries it in game; commit.

## Phase 5: the converter: dropped

No backward compatibility (user, 2026-11-28): no converter. The old rules are backed up in the SedimentSort
repo; the player rebuilds the order with Start Fresh.

## Phase 6: comments and docs

- [ ] Comments say what the code does and why; the dated conversation notes move into NOTES.md.
- [ ] README (name, install, the debug addon), NOTES.md (How it works, version log), TODO.md (done items out).
- [ ] Leftovers from the review (2026-11-28): TODO.md still lists Phase 5, the converter (dropped); `Text.lua`'s
      header still says Sediment; `dev/sim.lua`'s usage still says `/sed scan`; `Rules.lua`'s fallback for a
      missing `Text.lua` (from 0.17.1) can go.
- [ ] All checks pass; commit.

## Phase 7: switch over

- [ ] Close the game; back up the WTF saves.
- [ ] Remove the old `AddOns/SedimentSort` and `AddOns/SedimentSort_Debug` links.
- [x] Pick `main` or `listed` (Phase 4): listed won (2026-11-28) and is `main`; the second worktree is gone.
- [x] Own repo and folder, AddOns links pointed at it (2026-11-28, instead of renaming the old ones).
- [ ] Archive the SedimentSort repo on GitHub (read-only; the user's call).
- [ ] Start the game and check everything once more.
- [ ] Packaging, before sharing: what a player's download holds. Today a zip of the repo brings `dev/` and the
      notes along (harmless, the game loads only what the `.toc` lists, but not for players).

## Risks

- Both addons enabled at once: they fight over the bags. Only one at a time.
- Lane defaults above 1: every lockup had several swaps waiting for the game at once, and one at a time was the
  fix. Test the stress case before shipping more (see TODO.md, group 1).
- The new data placing an item differently from the old: caught by the equivalence check in Phase 4.
- Things only the game shows (frames, events, timing): the user tries it in game after every phase.
- Converting a save while the game runs: the game overwrites it on exit. The converter checks for that.

## The Disorder family (idea, not part of this plan)

The user's other addons could share the brand: Disorder - Item Manager (this one), Disorder - Quest Tracker
(Marquee), Disorder - Vendor Filter, Disorder - Pet Manager (CheapFeed, Name Hider). Each stays its own addon
(folder, saved settings, repo). Later, possibly: a shared look (the words and colour conventions in Text.lua),
and one Disorder settings window where each installed addon adds its own group of sections (the same
mechanism Phase 3 builds for the debug addon).
