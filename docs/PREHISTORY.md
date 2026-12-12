# Disorder: prehistory

For lookup only. The sorter era, when Disorder (and Sediment before it) moved items to put the bags in order: what
was built, tried, decided or dropped, and why, from the first Sediment probe (2026-11-20) to the doc split
(2026-12-01), plus the drag-and-drop redesign. From the view-based version on (2026-12-11, the `managed-slots`
branch), see HISTORY.md. Not a guide to the code as it is: that's NOTES.md; what's next is TODO.md. Search it for
a name or a date rather than reading it through; most of it describes code that no longer exists (weights, the
sink line, Setup, the welcome, /sed commands, the debug code inside the main addon).

Kept verbatim from the files they came from, newest material first. Section names in parentheses say where each part
lived before the split.

## Redesign step 2: the switch (2026-12-02, redesign branch)

Removed: Select Mode and the outlines on the real bags (Overlays.lua), selecting an entry and its "Sort X as"
choices, Apply and `Sort.HoldEdits` / `StartSoon`, the Alt+right-click popup (Popup.lua), the Ordering help paragraph,
sort button sorts and their cancel click, edit sorts, the "edit" and "button" swap lanes, a button sort's restart
after combat (`Sort.OnCombatEnd`), the Settings window's placement beside the bags. Settled with the user the same
day: closing the window sorts at once only if the bags are closed and unchanged; a sort running when the window
opens carries on out of sight (Your Bags shows the result anyway); with no entries nothing sorts and Your Bags shows
the bags as they are; the bag menu's Clean Up Bags is left alone. Dropped from TODO.md with it:
- **Orange outlines any time** (the not-ordered outlines outside Ordering, as a switch): the outlines are gone.
- **Sort when Ordering closes** (considered with Apply): built in its place, as closing the window.

## Disorder log (2026-11-27 to 12-01)

What each step did; the commits have the details. Sediment's log, up to 0.20.0, is further down (Version log).
- 2026-11-27 `65d3973`, `df0184f`, `af311e5`: the plan; renamed to Disorder - Item Manager and split into one file
  per feature; Options replaces Timing and Special bags, no welcome screen, one swap waiting for the game at a
  time (the lockup fix), the red overlay on locked items.
- 2026-11-28 `b240e77` to `a1180b8`: swap lanes and the trace report for testing; the partial order back for every
  sort; Apply in Ordering (nothing moves while Ordering is open).
- 2026-11-28 `a8c4429` to `d635e55`: its own repo; no backward compatibility; Phase 4, the Ordering list as the
  saved data (weights gone; the last weights version is tagged `disorder-weighted`).
- 2026-11-29 `cccec4f`: players get 6 lanes, one swap per frame; `ns.Weights` became `ns.Rules`; auto-sort waits
  out the end of a battleground; a swap the game ignores is left for the next sort.
- 2026-11-29 `2037a6c`: class bags left alone inside; spare bags never sent into special bags; the combat stop is
  silent.
- 2026-11-30 `3477138`: Phase 3, the debug addon out of the main addon and into its own repo,
  disorder-itemmanager-debug (`ef82d18`), with its own save.
- 2026-12-01: the docs split into NOTES.md (now), TODO.md (next) and HISTORY.md (this file, renamed PREHISTORY.md
  2026-12-11); PLAN.md retired;
  CLAUDE.md added.

## The restructure: Sediment into Disorder (PLAN.md, 2026-11-27 to 30)

Done except Phase 3b, 6 and the SedimentSort archive, which moved to TODO.md.

Agreed with the user 2026-11-27. For players: a new name, one section fewer, no welcome screen. For the code:
smaller and clearer, and the saved data matches what the UI shows. Every phase ends with all checks passing,
then a stop for the user to try it in game; commits only when the user says so.

### Decisions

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

### Phase 0: working setup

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

### Phase 1: rename and split (no change in behaviour)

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

### Phase 2: the player-facing changes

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

### Phase 3: debug code into the debug addon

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

#### Phase 3b: simplify (user, 2026-11-28; after Phase 3, before Phase 6)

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

### Phase 4: the Ordering list becomes the data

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

#### Phase 4 leftovers (review, 2026-11-28; before Phase 3)

- [x] Rename the rules module: `ns.Weights` was to be renamed with the data change (Phase 1 note) and wasn't.
      Also `Weights.SinkLine()`, `item.weight`, and the weights and sink line wording in `Sort.lua`'s header and
      comments. Names follow the list: positions and the Empty Space. Done 2026-11-28: `ns.Rules`,
      `Rules.EmptySpace()`, `item.place` (and the popup levels' `place`); `Settings.UI`'s `WeightChanged` and
      `FormatWeight` became `RulesChanged` and `FormatNumber`; "weight popup" is "popup" in comments and checks.
- [x] Delete `dev/old_rules.lua` and `dev/equivalence_check.lua`: they were for the switch (equivalence passed,
      3000 random orders) and the list version is settled. The weights version stays in history
      (tag `disorder-weighted`). `dev/sim.lua`'s SIM_KEEP_RULES no longer reads weights-format saves either.
- [ ] All checks pass; the user tries it in game; commit.

### Phase 5: the converter: dropped

No backward compatibility (user, 2026-11-28): no converter. The old rules are backed up in the SedimentSort
repo; the player rebuilds the order with Start Fresh.

### Phase 6: comments and docs

- [ ] Comments say what the code does and why; the dated conversation notes move into NOTES.md.
- [ ] README (name, install, the debug addon), NOTES.md (How it works, version log), TODO.md (done items out).
- [ ] Leftovers from the review (2026-11-28): TODO.md still lists Phase 5, the converter (dropped); `Text.lua`'s
      header still says Sediment; `dev/sim.lua`'s usage still says `/sed scan`; `Rules.lua`'s fallback for a
      missing `Text.lua` (from 0.17.1) can go.
- [ ] All checks pass; commit.

### Phase 7: switch over

- [ ] Close the game; back up the WTF saves.
- [ ] Remove the old `AddOns/SedimentSort` and `AddOns/SedimentSort_Debug` links.
- [x] Pick `main` or `listed` (Phase 4): listed won (2026-11-28) and is `main`; the second worktree is gone.
- [x] Own repo and folder, AddOns links pointed at it (2026-11-28, instead of renaming the old ones).
- [ ] Archive the SedimentSort repo on GitHub (read-only; the user's call).
- [ ] Start the game and check everything once more.
- [ ] Packaging, before sharing: what a player's download holds. Today a zip of the repo brings `dev/` and the
      notes along (harmless, the game loads only what the `.toc` lists, but not for players).

### Risks

- Both addons enabled at once: they fight over the bags. Only one at a time.
- Lane defaults above 1: every lockup had several swaps waiting for the game at once, and one at a time was the
  fix. Test the stress case before shipping more (see TODO.md, group 1).
- The new data placing an item differently from the old: caught by the equivalence check in Phase 4.
- Things only the game shows (frames, events, timing): the user tries it in game after every phase.
- Converting a save while the game runs: the game overwrites it on exit. The converter checks for that.

### The Disorder family (idea, not part of this plan)

The user's other addons could share the brand: Disorder - Item Manager (this one), Disorder - Quest Tracker
(Marquee), Disorder - Vendor Filter, Disorder - Pet Manager (CheapFeed, Name Hider). Each stays its own addon
(folder, saved settings, repo). Later, possibly: a shared look (the words and colour conventions in Text.lua),
and one Disorder settings window where each installed addon adds its own group of sections (the same
mechanism Phase 3 builds for the debug addon).

## The to-do list as it stood at the split (TODO.md, 2026-12-01)

What's still open moved to the new TODO.md; this is the record of the triage and the done items.

The parking lot: what's agreed to build, and ideas waiting for a decision. Findings, research, test results
and dropped ideas live in NOTES.md; the restructure's phases live in PLAN.md.

Triaged with the user 2026-11-28: work through the groups in this order.

### 1. Stability: swap lanes (next)

Sorts are stable with one swap waiting for the game at a time, but slow (about 4.5 swaps a second). Swap lanes
(Debug > Tools, 2026-11-27) let more wait at once; four lanes pulled the frame rate down in a crowded city,
because several swaps can go out in one frame. Small, and fresh: finish it before the data change.
- **One send per frame,** a debug setting next to the lanes: up to N swaps waiting for the game, but each
  sent in its own frame, so no single frame carries several swaps' work. Not serializing: a lane frees up as
  soon as its own swap is answered, and the next swap goes out on the next frame.
- **Lanes per behavior,** debug settings: auto-sort with the bags closed, auto-sort finishing when the bags
  open, Ordering edits, the sort button. The user's starting guess: 2, 6, 4.
- Both built 2026-11-28 (Debug > Tools; dev/trace_report.lua reads the results).
- **Picked 2026-11-28: 6 lanes, one per frame, for every kind** (user: "6x1 seems solid so far"). Done below
  unless the stress test turns something up.
- **Test and pick the defaults** from the traces (dev/trace_report.lua): lanes per behavior, and whether one
  send per frame is needed. Players then get those numbers; the debug settings stay for later testing.
- **Stress test before more than 1 lane ships** (review, 2026-11-28): every lockup had several swaps waiting at
  once. Apply removed the edit sorts they all came from, and one send per frame spreads the load, but test the
  case that broke: fast changes while a sort runs, with the bags open and with the sort button. Then look in the
  trace for "gave up on swap: stuck". A sort nobody watches (auto-sort, bags closed) can stay at 1 lane.

### 2. The data change (PLAN.md, Phase 4)

- **The Ordering stored as a list** instead of weight numbers, item names kept in the save, History saved as
  lists. The biggest simplification, and several features below (export/import, name rules, flags, the
  category browser, presets) would otherwise be built on the numbers and then rebuilt. Done before Phase 3.

### 3. Finish the restructure (PLAN.md)

- **Phase 4 leftovers** (review, 2026-11-28; before Phase 3): rename `ns.Weights` and the weights and sink line
  wording to match the list; delete `dev/old_rules.lua` and `dev/equivalence_check.lua`. Done 2026-11-28 (PLAN.md), waiting for the
  in-game try.
- **Phase 3, the debug code into the debug addon.** After group 1, so the final debug tools move once. Then check
  that without the debug addon, the frame-time tracker doesn't run and no recent sorts are saved. Built 2026-11-29 (PLAN.md), waiting for the
  in-game try.
- **Phase 3b, simplify** (user, 2026-11-28): after Phase 3, before Phase 6. At least 15% fewer code lines in the
  main addon (comments and blank lines not counted), nothing players use removed. See PLAN.md.
- **Phase 5, the converter** from the old Sediment save (a dev script).
- **Phase 6, comments and docs.** Plus the review's leftovers: this list's Phase 5 entry, Sediment in
  `Text.lua`'s header, `/sed scan` in `dev/sim.lua`, `Rules.lua`'s fallback for a missing `Text.lua`.
- **Phase 7, switch over:** merge to main, rename the folder and the GitHub repo.
- **Packaging** before sharing: a player's download without `dev/` and the notes.

### 4. Player-facing polish (small, no new features)

- **Keep out names.** The popup's Keep out of special bags checkbox says "all Other" for Consumable/Other, a
  part without its group (seen on Waylaid Crate: Earthly Expert Herbs, 2026-11-26), and the Special bags
  section's kept-out list shows the same "all Cloth" style. Name them like the rows: "Consumable/Other", no
  "all".
- **No "row" in player-facing text** (user, 2026-11-26: "users won't know what a row is"). The popup's hint
  "Add gives it a row; arrange rows in Order." is unwieldy; "row" is also in the Order help paragraph and
  the welcome text. The README says "entry" instead (0.20) until the game's word is decided. "Add to Order"
  as the button was considered and set aside (wider popup).
- **Leftover UI parentheticals** (the user's rule: none without asking). Needs discussion, one by one
  (rechecked 2026-11-26 after 0.20 removed the commands list, /sed why and the Sorting choices):
  - Special bags: "(removed)" after a removed keep-out rule; "none right now (reagent bags and profession
    bags like herb or mining bags)".
  - Timing: "Wait after changes (seconds)", "Smoothness (ms per frame)".
  - History: "(deleted)" after a save marked with x.
  - Ordering popup, Keep out tooltips: "(when there's room)", "(every stack of it)".
  - The login warning about a missing file: "(a /reload isn't enough for new files)".
  - Debug only: Testing's "Status text in the bag (last sort's cost)"; Files' "(the version in the .toc)",
    "missing (restart the game)"; the status line's tooltip, "Worst second: -26% (80 fps, normally 107)",
    "Worst frame: 44ms (normally 9ms)".
- **Readable help.** The Order help paragraph is small (GameFontHighlightSmall) and dense; nobody reads it.
  Quick win: a normal-size font. Full answer: a guided tour of callouts, one thing at a time (parked
  2026-11-26; the discussion, suggested steps and open decisions are in NOTES.md, "Idea details: Guided tour").
  User, 2026-11-28: Apply took away Ordering's live, interactive feel (the bags no longer move as you edit), so a
  tutorial is needed at some point.
- **Options > AddOns entry.** Disorder isn't in Blizzard's AddOns settings list, where players look first. An
  entry there that opens the settings window.

### 5. Features (each its own discussion)

- **Building an order without chasing items:** built 2026-11-28 as Apply (while Ordering is open, nothing moves
  until Apply; every stuck swap had come from sorts started by Ordering edits). Not built: sorting when Ordering
  closes (closing keeps the changes; the next sort uses them).
- **Category browser** (a dictionary of types to pull into the order; user, 2026-11-27). Add entries for kinds of
  items you don't carry yet, from a list of every group, group/part and flag, without needing the items in the
  bags; today Ordering only knows what's in the bags or already has an entry. Also the nicer way to build an
  order from scratch (nothing moves). Liked, but a lot of work; much easier after the data change (Ordering
  stored as a list: the browser is a second list next to it).
- **Buff food and Drink flags, and name patterns.** Buff food from the tooltip's "well fed", Drink from the
  use spell (details in NOTES.md, "Idea details: Buff food and Drink flags"). Also, user 2026-11-26: rules
  matched by name, e.g. name contains "Waylaid" for the Waylaid Crates the game files under
  Consumable/Other. Open: how a pattern rule is made and named in Order, and where it sits in the cascade
  (with the flags?).
- **Rules export / import.** Copy the rules (weights, flags, keep-out, Empty Space) as a text string to share
  or back up; paste one to load it. Open: replace or merge on import; rules only, or the Sorting options too.
  An import would save to History first, like Load.
- **Presets for lazy folk.** A few selectable layouts, e.g. "Junk on top", "Junk on bottom", "Junk in the
  middle". (Replaces the old Reverse layout idea, which isn't needed.)
- **Per-character History.** Instead of profiles (several named setups to switch between): a per-character
  History, or just a per-character pinned entry.
- **Orange outlines any time.** The not-set outlines outside Order too (today only while Order shows), as a
  switch. Settings.SetHighlight already does the drawing.

### Housekeeping

- Untested in game: Start Fresh turning on the Combined Backpack when it's off (the CVar call Blizzard's bag
  menu makes).

## Moving an item again mid-flight (2026-11-27) (NOTES.md)
- Seen in game (user, Disorder phase 2): after Start Fresh, removing most rows quickly made a big reshuffle;
  the sort hung ("Sorting... click to cancel", 40 moves in 10 rounds over 163 s, never finished), the game
  said "internal bag error", and 8 backpack items (slots 10-19) stayed locked through /reload until a full
  client restart. Our sort then waited for ever: it never plans while any slot is locked, with no time limit.
- The user's diagnosis, which the code supports: we moved an item (or into a slot) again before its previous
  move had landed. After a round, the sort waited for the game's "bags changed" signal (or 2 s) and relied on
  the game's locked flags to show what was still in flight; the signal can come when only part of a round
  has landed, and if an in-flight item isn't flagged locked at that moment, the next round plans from a
  half-finished picture.
- Then (same day): the A/B test showed Sediment 0.19 locks up the same way when rows are cleared quickly, so
  the cause predates the refactor: edit-triggered sorts sent whole rounds in one frame, edit after edit, and the
  game dropped a move now and then (the trace showed no double move: the last failure was one ordinary swap in a
  9-swap burst, 0.9 s after a 19-swap sort). Auto-sort, which streams its moves, never failed (user). Bag Master
  (Ironhide; studied 2026-11-27) steps 4 moves every 0.1 s and plans around locked slots.
- The fix, after a first version that misfired (it called a slot "stuck" after 2 s and wrote to chat for each
  one, and an earlier 5 s limit stopped auto-sorts outright; user: "you think that's the solution? to spam the chat
  window"): Bag Master's approach, for every sort including auto-sort, since auto-sort got caught too.
  (1) Locked slots, whatever the reason, are left out of each plan: no waiting, no timer, no message; they're
  planned again once they unlock. (2) At most MAX_IN_FLIGHT (4) of our swaps wait for the game at once; the sender
  waits for them to land (both slots hold what they should and are unlocked) up to LAND_WAIT (2 s), then carries
  on around whatever is still locked. (3) A slot that got locked after planning drops the rest of the round and it
  is planned again. (4) Sort.StartSoon waits SETTLE (0.5 s) after the last edit. Every round goes through the
  streaming sender; auto-sort keeps its smoothness pacing on top. Cost: sorts wait for the game's answers, so a
  48-move sort takes ~2 s in the simulator instead of 0.2 s.
  dev/sim.lua now unlocks each moved slot 0.1 s after the move (like the server) instead of at the end of a round,
  checks that no more than 4 swaps (8 slots) ever wait for the game at once, and that a never-unlocking slot is
  sorted around without any chat message.
- Earlier fixes, kept in spirit: (1) in flight (now Sort.lua Fly / Land): every move sent records what its two slots should
  hold; nothing new is planned until all of them do (3 s, then re-read and re-plan if nothing is locked);
  dev/sim.lua fails if any move doesn't land as predicted (0 misses over five seeds and the user's rules).
  (2) The sort trace (debug addon): every step in DisorderItemManagerDB.sortTrace.

## The name: Disorder - Item Manager (2026-11-26 to 27) (NOTES.md)

Decided 2026-11-27: "Disorder - Item Manager", folder Disorder_ItemManager, saved settings
DisorderItemManagerDB, /dim; "Disorder" as a brand the user's other addons may share (PLAN.md). "Sediment"
came from the float/sink model, which the UI no longer shows. The search before it:
- LootLadder is taken: an active CurseForge addon (gear comparison from raider.io data, Oct 2026) using
  /ladder, and an old SourceForge raid loot-distribution project; "loot ladder" also names that kind of
  raid loot system. "LootLadder - Bag Manager" would still need its own folder name (WoW identifies addons
  by folder; two with one folder can't both be installed), its own saved settings and slash command.
- BagLadder: rejected by the user (reads as "bladder").
- Searched 2026-11-26 (web search, not CurseForge's own search): Packing Order (Claude's pick; rejected by
  the user: "sounds like I'm going to send mail"; "order" in a name reads as shipping or crafting orders;
  Pecking Order, also Claude's, is out for the same reason). Standing
  Order: nothing found, but retail crafting/work orders give "order" a WoW meaning. Rank & File: nothing
  found, but "rank" means guild/PvP ranks in addon names (e.g. Rank Command, a Forever PvP tracker).
  Quartermaster: taken twice ("Quartermaster", "The Quartermaster"). Settris (user's idea, "item setting
  tetris"): no addon, but a released 2023 block-placement puzzle game of that name (Zoo Corporation;
  Steam, consoles, Android); "inventory tetris" means fitting shapes into a grid, which WoW bags don't
  have, and "set" reads as equipment sets in WoW. Disorder (user's idea): nothing found; memorable and
  names the problem it fixes, but says the opposite of what it does at a glance, and the everyday
  meaning is medical; a subtitle ("Disorder - Bag Sorter") would fix the first. Unsearched: Top Shelf,
  Rungs, Loot Rungs.
- With a ladder name, the words could follow: Order becomes Ladder, "Add to Ladder" in the popup (no
  "row" for players to learn; the user dislikes "row" in player-facing text).

## Verified in game (NOTES.md)
Settings rework, select mode incl. the reagent bag, windows closing in combat (2026-11-24;
the combat close had been cut short by the same select-mode error); editing safety (2026-11-24); gliding sweep and combat mid-sort (2026-11-24); dropped the identical-copy-in-a-set test (the
set flag is read per slot from the game and is part of an item's identity, so it can't land on the wrong copy); herb bag character (2026-11-24); quest items with a 1.1s delay, now the default (was 2s;
checks run every 0.25s, so 1.1 waits 1.1-1.35s); Alt+right-click on bank items; Task Manager off (no change); partial stacks last; GCD sweep (first version); bags-open pause;
pause keeps the plan (cloak); reagent bag (silk); test bench; partial order (ring case); settings window.

2026-11-25 / 26 (0.18-0.19, user's screenshots and reports): the Order section and its list; dragging rows by
pressing anywhere (user: "the new drag and drop code is really good"); the weight popup's "Sorted as" with
Add only above the winner (Okra and Dusty Letter screenshots); the popup above the bag window, solid, over the
settings window (Waylaid Crate screenshot). Not seen in game yet: the Select Mode: On / Off button; Start
Fresh turning on the Combined Backpack when it's off.

## Decided, built or dropped (moved out of the to-do list, 2026-11-26) (NOTES.md)
The parking lot is TODO.md now; these are the records that were in it.

Built or decided:
- Setup redesign: BUILT in 0.18.0 (2026-11-25) as described below, except the last point:
  - Setup becomes just "Your order": the kinds of items in your bags in plain by-type order (no opinions),
    plus the Empty Space row; Move Up / Move Down; click a row to outline its items; the bag sorts on each
    move. The per-category questions (layout, hearthstone, neighbours, gray, trade goods, specials,
    generated classes) go; single items are placed afterwards with Select Mode.
  - The Empty Space row is movable, and its position is the layout: at the top = everything packs toward
    the bottom; at the bottom = packed from the top; in between = float above / sink below. No layout
    question, no float/sink or higher/lower wording. Underneath, one layout: the stored number stays 50 and
    the divider's position does the rest (the 0 / 100 packed values go away).
  - Unset items stay attached to the Empty Space (user: agreed), on the side that has items: just below it
    when it's at the very top, just above it otherwise. Not a movable row (a movable "Everything else" was
    tried and rejected the day before); add a movable "Not set" row only if someone asks.
  - NOT the user's request (Claude suggested it and recorded it here as agreed by mistake): Empty Space
    Move Up / Move Down buttons on the Weights page. Built, then removed the same day: the user didn't ask
    for them, and the Empty Space already moves there by its number.
  - Root cause noted by the user: the tester mostly wanted simple, and the old rules weren't consistent
    (the hammer and pick had Weights, the skinning knife didn't). Idea then: a "Profession tools" flag from
    a fixed item-ID list, since WoW files tools under unrelated categories (dropped 2026-11-26, below).
- Setup review (user, 2026-11-25): clicking a row outlines its items in the bag gold (items whose winning
  rule is in that row). The Empty Space row is just "Empty Space" (a parenthetical was removed; the user's
  rule: no parentheticals in UI text without asking). Then open, from the same feedback, all overtaken by Order
  in 0.19 (the remaining parentheticals are listed in TODO.md): "Higher up / Lower down"
  says nothing about "than what" in the packed layouts (options: name the bag edges, use the Empty Space as
  the reference, or skip float/sink there and order in the review); "Quest" (item class) and "Quest item"
  (the game's flag) look like duplicates (proposed: one question and row). Other UI parentheticals
  ("Not set (default)", "(question 4 of 9)", "(the version in the .toc)", "missing (restart the game)",
  "(removed)", "(deleted)") left for now, pending the user.
- History simplified (user, 2026-11-25), replacing everything below about names, Save Rules and several pins:
  two kinds of entry, Created (made at Setup's Done; since 0.19 by Start Fresh; always new) and Snapshot (logout via PLAYER_LOGOUT, before Load
  and Start Fresh, and a login safety net; only if no entry holds the rules in use); titles "<character> —
  <kind> — Nov 25, 10:32" (EntryTitle), the date no longer in the summary line; one pin (pinning moves it);
  newest 20 unpinned kept. Removed: Save Rules and the name box, names, the Pin dialog. Upgrade keeps the
  most recently pinned entry; older entries show their name or reason in place of the character.
- History, 2026-11-25 (user): Load has no "are you sure?" (it's safe; Load clicks are ignored for 0.3s after
  the list redraws, so a double-click can't load the save it just made). No save is made when any save
  already holds the rules in use (was: only the newest). Active / Previous are tracked by save id
  (SedimentDB.activeSaveId / previousSaveId, NoteActive): Previous = the save Active before the current one,
  or the last Active one while edited rules match no save.
- History preview: dropped (user, 2026-11-25): Load already saves the rules first, so it's a safe way to
  try a save; History marks the save to roll back to as Previous instead.
- Weight versions: built as History (0.17.0). Ranking instead of numbers: built as the Order list (0.18-0.19).
- Highlight items with nothing set: built as Order's orange outlines (only while Order shows); a switch for
  any time is in TODO.md, Later.

Dropped (user, 2026-11-26, from the review of the parked list):
- Profession tools flag (a fixed item-ID list for tools WoW files under unrelated categories): a hand-kept
  list is too painful to maintain.
- Reverse layout (flip so light items pack from the bottom): not needed; moving the Empty Space covers it.
  Presets are in TODO.md instead.
- Profiles (named setups to switch between; came out of a History design with named mains and snapshot
  lineage that grew too complicated for a bag sort): if anything, a per-character History (TODO.md, Later).
  Per-account vs per-character settings goes with it.
- History order held while on the page: a rare case, and Load ignores clicks right after a redraw.
- A movable "Not set" row; category row breaks; a neutral-buoyancy layer.
- Sorting performance: a never-worse partial order, the improved target-choice planner (~10% fewer swaps),
  exact matching (2.3%), splitting pick-up/put-down across frames: none of it noticeable. An exact
  99th-percentile frame time in the bench: the worst frame already bounds it.
- Overtaken by Order: the Setup question fixes (the "skinning knife" case), "Higher up / Lower down"
  wording, the Quest vs Quest Item duplicate, the unset-items options (Projectile vs Arrow), the sort demo on
  the welcome (Start Fresh plus History's Previous does it), dragging items onto the ladder (Select Mode
  clicks do it).

## How it worked at Sediment 0.20.0 (NOTES.md)
User-facing overview: README.md. This section is the developer's view; history is in the version log below.

- **Weights** (Weights.lua): most specific rule with a weight wins: item > flags (Equipment set > Quest > Gray >
  BoE gear, stored as unboundGear: equippable and not soulbound) > subclass > class > default. Gray quality is
  trash (not Miscellaneous > Junk: classic data files normal items there). Account-wide, in
  SedimentDB.weights; the default (DEFAULTS in Weights.lua) is no rules, so ties fall back to the full order and
  it starts out as a by-type sort. Resolve is a table-free version of Explain. The numbers are stored but
  never shown: the Order list is the editor.
- **Ranking** (Weights.lua): the rules as an order. RankingList: rungs of rules sharing a weight, plus one
  divider, the Empty Space; rungs above it float, below it sink, so its position is the layout. The unset
  items' rung (the default) stays attached to the divider (PinDefault: just after it when it's first, else
  just before). WriteRankingList renumbers by position: above 0-50, below 50-100, sinkLine always 50; old
  packed saves (sinkLine 100 / 0) read with the divider at the end / start. Edits: MoveRow (drag and drop),
  MoveEmptySpace, AddRuleAbove (a new rule just above the row that decides the item today: Select Mode
  clicks, the popup's Add), ReplaceRule ("Sort X as:"; joins the target's row if it already has one),
  DefaultOrder (Start Fresh). dev/ranking_check.lua.
- **History** (Weights.lua + the History section): saves of the rules (weights incl. Empty Space and default,
  keep-out; not settings) in SedimentDB.history, newest first. Two kinds: Created (Start Fresh) and Snapshot
  (logout via PLAYER_LOGOUT, before Load and Start Fresh, and a login safety net), only if no save already
  holds the rules in use. Titles "<character> — <kind> — Nov 25, 10:32". One pin (kept at the top); Active /
  Previous tags tracked by save id (activeSaveId / previousSaveId); Load without a confirmation (clicks right
  after a redraw are ignored); x greys a save with Undo, and closing the window deletes it; the newest 20
  unpinned are kept. dev/rules_check.lua.
- **Layout**: below the sink line packs from the top, at or above it from the bottom, gap in the middle.
  The partial order for every sort, button or auto (since 2026-11-28; 0.20 had one full order, by weight,
  equipment set names, class, subclass, item ID): by weight, and within one weight the items keep their order,
  identical stacks together, the partial stack last; a block whose position shifted moves whole groups from
  one end to the other instead of sliding (BestBands). An item's identity (sig) = link + bound + equipment
  sets.
- **Zones** (Bags.lua): normal bags in on-screen order (backpack slot 1 top-left), then each special bag,
  identified by the bag item (container subclass 11 = reagent) or its family. Profession bags fill before the
  reagent bag. Blizzard's per-bag "Ignore cleanup" flag is ignored.
- **Sort engine** (Sort.lua): phases merge -> evict kept-out items -> transfer into special bags -> placement (per zone; every chain in
  two rounds by double reversal) -> restack. Every round re-reads the bags and checks them against the plan.
  Combat is checked before every swap and stops a sort at once. Button sorts send a round in one frame;
  auto-sorts stream it at an average budget per frame (default 0.3ms); an auto-sort that finds the bags
  open finishes unpaced (HurryIfBagsOpen). Takes over BagItemAutoSortButton's left click (a second click
  cancels a button sort); never replaces C_Container.SortBags (taint).
- **Auto-sort** (AutoSort.lua): always on (0.20). Any bag change or quest-log update makes a sort pending.
  It waits for: bags closed, no combat, empty cursor, no vendor/bank/mail/trade/auction/guild bank window,
  1.1s of bag quiet (Timing), 2s after login. Quiet in chat; item sounds muted during sorts (Sound.lua); the
  gliding sweep shows progress.
- **Settings window** (Settings.lua): opened by the gear next to the bag's sort button, /sed (the only
  command since 0.20; it toggles the window), or the popup's Settings button, always at Order unless another
  section is picked. 760x680, solid, HIGH strata; where it's dragged is kept (SedimentDB.settingsPos), else on
  Order it sits beside the bags. Sections: Order (shown as "Ordering"), Special bags (the bags you have, the
  fill switch, the keep-out list with x / Undo), Timing (wait after changes, smoothness), History. The Debug
  group (Testing: seeded scrambles, recent sorts, status text; Tools: auto-sort status, scan, mute test,
  cancel; Files) shows only while the debug addon SedimentSort_Debug is loaded (Settings.DebugOn); its code
  still lives in the main addon. Every Sediment window closes and Select Mode ends in combat.
- **Order** (Order.lua, built into the settings page): every rule as a row, top to bottom the way the bags
  sort, with the Empty Space row among them. Drag: a press on a row plus 5 px of movement (Sediment polls
  IsMouseButtonDown in OnUpdate instead of WoW's drag start), release anywhere; a gold line shows the drop.
  Click: select (gold outlines on its items) and "Sort X as:" choices on the right (an item: its group/part,
  group, flags; a group/part: its group). x: removed, greyed in place with Undo. The top line counts items
  with nothing set (orange outlines). A welcome covers the list with no rules, or after ?; Start Fresh =
  save to History, clear (keep-out too), DefaultOrder, a Created save, Combined Backpack on.
  dev/setup_check.lua clicks through it against mocked frames.
- **Select Mode** (Settings.lua catchers, Order's handlers): on whenever Order shows its list (not under the
  welcome); the button shows the state ("Select Mode: On" / "Off") and turning it off lasts until Order next
  opens. Catcher frames over the bag slots (children of the item buttons; Blizzard's buttons never touched):
  hover lights up the row that sorts the item (LockHighlight; the Empty Space for unset items), click adds
  a row for it (AddRuleAbove), Alt+right-click still opens the popup. No numbers on the slots. The outlines
  (Settings.SetHighlight: orange = nothing set, gold = the selected row's items) are separate frames that
  take no clicks.
- **Ordering popup** (Popup.lua, Alt+right-click a bag item; was "weight popup"): "Sorted as <the Order
  row's name>" (Order.RowLabel), then the levels that apply, most specific first; the winner marked "< wins"; Add on the levels above it
  (only those can change the item); a part named like its group isn't listed. Keep out of special bags
  checkboxes for items a special bag would take. Settings opens Order with the deciding row selected. Always
  just above the bag window (Settings.BagWindow), DIALOG strata over the settings window, solid, not
  draggable.
- **Words** (Text.lua): see Writing style below.

## Writing style as first written (NOTES.md, 2026-11-25; the current rules are in NOTES.md)
- Every word for one of Sediment's own things, and every button label, lives in Text.lua (ns.TEXT), under
  keys named for a role, never the word (SaveInUse = "Active", ClearAllButton = "Start Fresh"): a word change
  is one edit in that one file, and keys are never renamed with it (user, 2026-11-25, after a rename touched
  two files). dev/text_check.lua fails on a key used but not defined (it would show as the key in game) or
  defined but unused. Section ids "Order" and "History" are internal; their shown names come from Text.lua. L(key) plain (titles, button labels),
  N(key) a noun in a sentence (sand `c8a96e`, the chat prefix's colour), B(key) a button name in a sentence
  (gold `ffd100`, like button text). README: nouns **bold**, button names `code style`. No quotation marks.
- The nouns, and only these: **Sediment**, **Weight(s)**, **Order** (the settings section; it replaced
  **Setup** in 0.19), **Select Mode**, **History**, **Pinned** (a save kept at the top; was "Kept"), **Empty Space** (the gap where new loot
  lands; also the name for the number that used to be shown as "sink line": user, 2026-11-25). Code still
  calls it sinkLine. Buttons in Title Case (Start Fresh, Select Mode: On).
- "Rules" means the whole set (all Weights plus keep-out), never one entry: "x removes a Weight", "Start
  Fresh clears your rules". A History entry is "a save".
- The keep-out rule is "Keep out of special bags" (list heading "Kept out of special bags"). "Not set" is a
  plain phrase, lowercase in sentences. No "kind" / "category": the game's own names, a part with its
  group ("Trade Goods/Cloth"), "Silk Cloth". No "row" in player-facing text (open; see TODO.md). "Empty Space", not "gap" or "sink line". Not reformatted: these notes' history sections.

## Version log (NOTES.md)
- 0.20.0 (2026-11-26, user's calls): fewer choices, no "Weight". Auto-sort is always on (the right-click
  toggle, /sed auto and the checkbox went), every sort uses the full order (the partial auto-sort order,
  CompareStable / BestBands, was removed: "no partial sort"), and an auto-sort running when the bags open
  always finishes at full speed (the pause mode, Pause / Unpause / StillValid, was removed; the welcome no
  longer promises "nothing moves while your bags are open"). The Sorting section became Timing (wait,
  smoothness). /sed is the only command (it toggles the settings); the developer commands became buttons in
  a Debug > Tools section (auto-sort status, scan, mute test, cancel); /sed why, delay, budget, bench, sort
  and help went. The Debug mode checkbox went too: the Debug group (Testing, Tools, Files) shows only while a
  separate debug addon, SedimentSort_Debug (in this repo, installed as its own AddOns folder), is loaded.
  Player-facing "Weight" is gone: the Order section shows as "Ordering", the count line reads "N items in your
  bags aren't ordered yet", History summaries read "24 ordered, 1 kept out", the sort button's tooltip no
  longer says float/sink. Retired saved settings (autoSort, autoOrder, openBags, testingTools) are cleared on
  load. README rewritten feature by feature (Sorting, Ordering, the ordering popup, Timing, Special bags,
  History, then developer material); it says "entry" for the list's items while "row" in the game is open.
  The cost of the full order, measured with dev/sim.lua bench on the user's bag scan (moves per event, full
  vs the removed partial order's figures from 2026-11-22): loot + use 9.6 vs 2.8, set swap 9.1 vs 1.3, loot 3
  19.7 vs 5.3, use 3 20.2 vs 7.9. Streamed while the bags are closed, so probably not noticeable.
  Name decided (user): "Disorder - Item Manager"; the rename itself is still to do (TODO.md).
- 0.19.0 (2026-11-25, user's calls): one place to arrange. The settings window's Weights page (rules as
  numbers) and the separate Setup window are merged into the **Order** section (Setup.lua -> Order.lua, the
  list built into the settings page): the same list everywhere, no numbers shown. Section order: Order,
  Special bags, Sorting, History. The gear and /sed always open Order; on Order the window opens the bags and
  sits beside them unless dragged (SedimentDB.settingsPos). A welcome covers the list while there are no
  rules, or after ?. Start Fresh (welcome button, or the bottom button, which asks first): ClearAll + the
  default order + a Created History entry + Combined Backpack. x on a row removes its rules; the row stays
  greyed in place with Undo until the list next changes or the section closes. Rows are drag and drop, Move
  Up / Move Down, click to outline, Pick from Bags with widen. Gone: Continue, Done, "Don't show this", the
  Select Mode button (Pick from Bags replaces it; Alt+right-click still opens the popup), the ladder.
  Weights.AddKindRows removed. Old Setup saved state (setup, setupHidden, setupPos) cleared on load.
  Weight popup (user's sketch): no numbers. The levels that apply, most specific first (item, flags,
  group/part, group; "Not set" only when nothing applies); the winner marked "< wins"; Add only on levels
  above the winner (only those can change this item: a flag beats any group, so e.g. Armor/Cloth can't
  override Gray Quality); levels below the winner dimmed with nothing beside them (user: no "has a row"
  text). Add = Weights.AddRuleAbove (same as Pick from Bags). Settings opens Order with the deciding row
  selected (Order.Select). Hint: "Add gives it a row; arrange rows in Order."
  Trade-off accepted (user): rearranging on the run needs Order open; the idea is to dial it in and forget it.
  Then, from the user's in-game review (2026-11-25):
  - Popup: "Sorted as <the Order row's name>" (the Quest group sorts as "Quest Items", the row that holds
    it; Order.RowLabel); no floats/sinks; a part named like its group ("Quest/Quest") isn't listed unless it
    has a rule; Sort Now removed (Add sorts, auto-sort runs, the bag has its own button).
  - Order: rows were hard to pick up even when nothing was updating. Pickup no longer uses WoW's
    RegisterForDrag/OnDragStart: a grip at each row's left starts the drag on the press; a press anywhere
    else drags after 5 px of movement; the release is caught wherever the mouse is (IsMouseButtonDown polled
    in OnUpdate). If it's still hard to grab, next step is a debug trace of what the row receives.
  - Move Up / Move Down removed. The right column: Pick from Bags, then the selected row's widen choices
    (any item row, not just the last pick; a group/part row offers its group). The strip under the list is
    gone; the list runs down to Start Fresh; the window is 680 tall (was 600).
  - Pick from Bags is on whenever the list shows (not under the welcome); the button turns it off until
    Order next opens. Hovering a bag item lights up the row that sorts it (LockHighlight; scrolled into view
    if needed); click still adds a row (user chose this over "click selects, Add adds").
  - Select Mode: no weight numbers on the slots; Alt+right-click opens the popup even while picking.
  Then (user, 2026-11-25): dragging confirmed good and easy. Widen heading is "Sort X as:" and the choices
  are named exactly like rows, no "all" (user: drop it for now; if it confuses, revisit; hover outlines
  show what a choice covers). The popup always opens just above the bag window (Settings.BagWindow),
  left edges lined up, grows upward, isn't draggable, and SedimentDB.popupPos is cleared. Overlap fix: the
  settings window is HIGH strata, the popup DIALOG (both were DIALOG and their parts interleaved: the
  window's buttons drew through the popup's text); the popup's background is solid (WHITE8X8, alpha 1).
  Then (user): "Pick from Bags" / "Stop Picking" read badly once it was on by default: the button shows the
  state, "Select Mode: On" / "Select Mode: Off" (Select Mode is a noun again). The drag grip went: press
  anywhere on a row and move works well (user: "the new drag and drop code is really good").
- 0.18.0 (2026-11-25): Setup is the first page plus "Your order" only; the per-category questions (layout,
  hearthstone and neighbours, gray, trade goods, specials, generated classes, Split, Back/Skip, progress) are
  gone. Start Fresh lists a class rule per item class in the bags, in class order, with the Empty Space at the
  bottom; Continue adds rows for classes with unset items next to the Empty Space. The Empty Space row is
  selectable and movable, and its position is the layout (Weights.MoveEmptySpace); one layout underneath:
  the sink line is always 50 after a write, old 100 / 0 saves read with the divider at the end / start.
  Unset items are pinned on the Empty Space's side with items (PinDefault). Removed from Weights.lua: PlaceRule, SetLayout,
  RuleSide, RankSplit. Text.lua: unused question buttons removed; PrevQuestionButton -> BackButton.
  dev/ranking_check.lua and the Setup part of dev/setup_check.lua rewritten.
  Also (user, same day): Pick from Bags in "Your order" (Select Mode with Setup's click handler). A click adds
  the item's row right above the row deciding it today (Weights.AddRuleAbove), selected; a strip ("Widen
  <item> to:") offers its subclass, class and any applicable flags; hovering outlines what the choice would
  cover; choosing swaps the rule in the same row (Weights.ReplaceRule). One click for the item, one more to
  widen; double-click was rejected (it delays every single click and only reaches two levels), Shift/Ctrl+click
  shortcuts not added. No remove on rows yet (open question).
  Then (user, same day): Setup window 420x640 and the selected row scrolls into view after a pick or move;
  drag and drop in "Your order" (any row or the Empty Space; a gold drop line; the list scrolls near its
  edges; Weights.MoveRow); names as Group/Part paths ("Armor/Cloth", widen "all Armor/Cloth", "all Armor",
  "all BoE Gear"; Settings.SubclassLabel, so the Weights list and History read the same) and Title Case flags
  (Equipment Set, Quest Items, Gray Quality, BoE Gear). Start Fresh's default order (Weights.DefaultOrder),
  from the user's own rules: Hearthstone, Consumable/Potions, Consumable/Bandages, Consumable, Quest Items
  (one row: the quest flag and the Quest class), BoE Gear, other classes in the bags, Empty Space, Weapon,
  Armor, Trade Goods, Miscellaneous, Gray Quality. Equipment Set left out (set pieces still group by set).
- 0.17.1 also (2026-11-25, user's calls): ns.TEXT names table (nouns + button labels); "Kept" -> "Pinned", with
  a Pin / Unpin button (left, far from x) that asks for an optional name, pinned saves first by pin time; x in
  History greys the row with Undo and deletes on window close (no dialog); "Restore previous rules" removed
  (History's Load covers it); "Reset to default" became Start Fresh (save, clear Weights and keep-out, open
  Setup); Start Fresh on the first page clears keep-out too; Start Fresh and Continue turn on Blizzard's
  Combined Backpack (CVar combinedBags, as Blizzard's bag menu sets it) and say so; window 760x600 with one
  spacing system (Flow, GAP_HELP 6, GAP_GROUP 18, controls centred on their label); wording per "Writing
  style". Found by the tests: Setup's Combined Backpack notice came back on later runs (cleared per start).
  A Weight change (typed or removed in Weights, Undo, the weight popup, a History load) now sorts at once,
  bags open or not (Sort.StartSoon, moved from Setup; user, 2026-11-25: show the outcome). Other settings
  don't sort.
  Weights section: one list (user, 2026-11-25). Unset groups are orange rows right after the default's row
  (where they sort), both the broad and the narrow group for now; once given a Weight a row sorts normally.
  Above the list, a bright orange line "N items in your bags have no Weight yet." whose space is always kept
  (text empty when none), so the list never shifts. (Tried and rejected the same day: a separate "Not set"
  section, first below then above the list, that vanished when everything was set and made the list jump.)
  Text.lua holds the words under role keys (new file; without it words show as keys and the login check says
  to restart). Debug > Files (user's idea, 2026-11-25): the .toc version and each expected file loaded or
  missing. Each file marks ns.loadedFiles itself; ns.FILES (Sediment.lua) drives this and the login check;
  dev/files_check.lua keeps it equal to the .toc. Open question it answers: does a /reload load a new file
  on Forever? Answered 2026-11-25: yes. After adding Text.lua to the .toc, a plain /reload (no restart) showed
  "All 10 files loaded" in Debug > Files. The older "new files need a full client restart" (from 0.0.x/0.7.0)
  no longer holds, or never did on this client; the login check stays as a safety net.
  Fixed (user, 2026-11-25): "Fill reagent and profession bags automatically" couldn't be ticked again once
  off, since 0.14.0: it saved `on and nil or false`, which is always false. The same idiom in
  dev/resolve_check.lua meant its random levels were never cleared; fixed, and it still passes.
- 0.17.1 (2026-11-25, user's calls): the gear and /sed open the setup questions' first page while there are
  no weight rules or a run is unfinished (unless "Don't show this" is ticked: SedimentDB.setupHidden, a new
  flag so the old welcome's welcomeHidden doesn't hide them), else Settings at Weights; the first page's
  "Not now" became "Settings". Sections ordered Weights, Special bags, Sorting, History. Defaults as the
  user's screenshot: auto-sort order Full for everyone who never picked one (Sort.AutoOrder; was Partial
  for saves older than 0.16.0), Finish now when the bags open mid-sort (was Pause). Done no longer sets
  the "don't show" flag (with rules set, the gear opens Weights anyway). The first page's buttons are a
  fixed Start fresh / Continue pair with a status line (see 0.17.0 notes). Weights section: "Click below to
  enter Select Mode." above the button, what to do while it's on below it. Writing style applied (see
  "Writing style"); History reasons read "before Setup", "Setup done", "before Start fresh".
- 0.17.0: the setup questions (the questionnaire planned below), in a new Setup.lua with its own window;
  its first page (the pitch) replaced the welcome screen. Decisions made while building, open to change:
  - Answers are places in an order (Weights ranking), not numbers: float = end of the top part, sink =
    first below the gap. Unset items (the default) are pinned next to the empty space in every layout and
    aren't a row in the review; its empty-space row reads "empty space (and anything not set)" (user,
    2026-11-24, after the first try: a movable "Everything else" row put random stuff among packed items); gray sink = the
    very bottom (above a hearthstone put last); neighbours next to the hearthstone, the first clicked
    nearest (fixed after the first in-game try: with the hearthstone last, the first pick was farthest). Every answer renumbers all weights by position, existing ones included (the order is kept;
    the backup is taken when a run starts, only once per run even with Start over).
  - Packed layouts (sink line 100 / 0) still split at 50; their answers read "Higher up" / "Lower down"
    (first tried "Near the start / end": hard to understand, user 2026-11-24). The review hides that divider
    and shows the empty space at the end (or start).
  - The review moves a selected rung with Move up / Move down buttons, not arrows on each row: rows
    re-render under the mouse after a move, so per-row arrows would move the neighbour on a second click.
  - Rungs (rules sharing a weight) move together; splitting a tie is done in the Weights section.
  - Starting closes the settings window and opens the bags; the window goes left of the bag unless dragged
    (SedimentDB.setupPos). Done sets "don't show" (SedimentDB.welcomeHidden, same flag as the old welcome).
  - Generated questions are per item class among unruled items; "Split this up" appears with 2+ subclasses.
    The class question stays in the list marked split, so Back from its first subclass question returns to
    it un-split (it used to be replaced, so Back skipped it).
  - Starting over (now Start fresh mid-run) saves the rules to History, clears the weights (keep-out rules
    stay) and asks everything again (user, 2026-11-24). It first kept the answers, so classes already answered were never asked again
    ("consumes didn't resplit"). A new run after Done still keeps earlier answers by design, so only unset
    classes get generated questions.
  - History (user's call, 2026-11-24) replaced the single backup slot, which a reset or a second run after
    Done could overwrite with test answers. The user picked the triggers: setup Done, login, a button, names.
  - The first page has two fixed buttons, Start fresh (save to History, clear the weights, keep-out stays,
    ask everything) and Continue (keep the rules: resume a run, or start one that asks only what's unset;
    greyed with no rules and no run), with a status line saying which applies (user, 2026-11-25: labels
    that changed per state, Continue / Start over / Start fresh / Keep my rules / Set up my bags, were
    confusing). Anyone with rules always gets a fresh start (user, 2026-11-24). The first outside run had no such option: her old rules carried into
    the review, a likely source of a "random" Light Feather in the list (unconfirmed; the other candidate is
    a feather in her reagent bag, since the questions count special bags too).
  Settings: Select mode takes an optional click handler and slot labels (used by the neighbours question);
  Settings.SetHighlight. dev/ranking_check.lua, dev/setup_check.lua (mocked frames).
- 0.16.0: onboarding groundwork. The default rule set is empty (it shipped the developer's opinions; the first
  outside tester found them unhelpful): with no rules, ties fall back to the full order, so it starts as a
  by-type sort. New installs (no saved rules) also start on the Full auto-sort order and at the current rules
  version (WEIGHTS_VERSION 3), so old migrations don't add anything; existing saves keep their rules and order.
  "Reset to starter weights" -> "Reset to default" (also clears keep-out rules). Weights.Backup keeps one copy
  of the rules (weights + keep-out) before a wholesale change, only if there are rules; "Restore previous
  rules" (shown while a backup exists) swaps it back in, so it can be undone, except that an empty rule set
  isn't kept as a backup (found in game: after reset + restore, the button offered to restore "no rules"). dev/rules_check.lua tests the
  lifecycle; the sim uses the old starter rules as a fixture.
- 0.15.0: Special bags tab (user's call: its own tab, not the Sorting tab nor ladder rows; the ladder only lists
  weighted rules, so Cloth usually has no row there). Shows the special bags the player has (Bags.SpecialBags),
  the "Fill reagent and profession bags automatically" switch (moved from Sorting) and every keep-out rule
  (Bags.KeepOutRules: categories first) with x; removal greys the row with Undo, no re-sort under the mouse;
  the list rebuilds when the section shows or a rule is added from the popup. The tab row is replaced by a
  section list on the left like WoW's Options window (user: tabs would run out of space as it grows): grouped
  entries (Sediment; Debug only in debug mode), the selected one highlighted, its name over the pane. Window
  600 wide (140px list). UI text says "section" instead of "tab".
- 0.14.3: keep-out checkboxes compacted (the long "Keep all Mageweave Cloth in my normal bags" ran off the popup):
  a "Keep in my normal bags:" heading, then "all Cloth" and "<item>" side by side; a long item name is cut off.
  Mutually exclusive (user): ticking one clears the other's rule.
- 0.14.2: the weight popup remembers where it was dragged (SedimentDB.popupPos, top-left corner relative to the
  screen, kept across sessions; clamped to the screen); until first moved it opens next to the cursor.
- 0.14.1: wording. The item-level keep-out box named the item ("Keep all Silk Cloth in my normal bags"), not "Keep
  just this item", which read like one stack; item weights read with the item's name ("Silk Cloth") instead of
  "This item" (a "(this type)" suffix was tried and dropped, user: just the name). Both cover every stack.
- 0.14.0: keep items out of special bags (first outside user's feedback: she didn't want her cloth in the
  reagent bag, so it works per subclass: "Keep all Cloth in my normal bags", plus one item type: "Keep all Silk Cloth"). Two
  checkboxes in the weight popup (shown for items a special bag would take or that are in one;
  SedimentDB.keepOut = { items, subclasses }; an early per-item-only format converts):
  never transferred in; a new evict phase (after merge, before transfer) moves ones already in a special bag to
  empty normal-bag slots; their partial stacks merge towards the normal bags. Global switch on the Sorting tab,
  "Fill reagent and profession bags automatically" (SedimentDB.fillSpecialBags): off = nothing moved in, what's
  there stays and is sorted. Sim: keep-out and fill-off tests.
- 0.13.0: onboarding and docs. A welcome screen in the settings window explains float/sink, background sorting,
  and how to start (Select mode), with "Set weights", OK and "Don't show this again"; ? brings it back.
  "Show testing tools" became "Debug mode", which also reveals a Commands tab. All /sed commands live in one
  table (ns.COMMANDS, plus ns.SHORTCUTS for the mouse), used by /sed help and the Commands tab; unknown
  commands say so instead of printing a stale list. README rewritten from the code (commands table generated
  from ns.COMMANDS); NOTES' design sections replaced with "How it works now". Select mode opens the bags when
  it starts and leaves them open when it ends (user's call).
- 0.12.1: bag button = Blizzard's button-style gear, Interface\Buttons\UI-OptionsButton (user's pick after trying
  candidates in game). The old dice fit because it was a button graphic (small art, transparent padding);
  item icons fill their square and looked heavy. 15px in a 20x20 click area, centred on the search bar: the
  bar is 18 units (even), so not an odd/even centring issue as first thought; 16 looked about half a pixel
  low, 15 with no nudge lines up (probably uneven border art in the input box, or UI-scale rounding). UI
  units scale with the bag, so a large UI scale keeps the proportions; "search bar height - 3" would also
  follow a skinned/resized search bar (not done). Tuning commands (/sed icon, nudge, iconsize) removed and their saved values
  cleared.
- 0.12.0: settings streamlined (user, 2026-11-24). One window, three tabs: Weights (ladder + select mode +
  reset; sink line and default edited only in the ladder), Sorting (auto on/off, Partial/Full order moved
  from the bench, wait, smoothness, open-bags behaviour, "Show testing tools"), Testing (hidden by default:
  scramble mode/seed, status text toggle, recent sorts). The separate bench window and dice button are gone;
  a bag button (placeholder icon, /sed icon cycles candidates) opens Settings on the Sorting tab. Select mode
  (user's idea; a one-shot picker was rejected as too many clicks): Sediment's own click-catchers parented to
  each bag item button (follow them, no taint), highlight + weight number (orange = default), click opens
  the popup. Every Sediment window closes when combat starts. Fix found in game: a bag window's slot list
  (EnumerateValidItems) can run past its buttons (a closed window keeps its old size), so a nil entry
  errored (Settings.lua:476) and ended the loop before the reagent bag's window; entries are now skipped
  if empty or the window isn't shown, and bag windows also come from ContainerFrameContainer.ContainerFrames.
- 0.11.0 also: smoothness budget default 0.3ms/frame (was 0.1), picked in game: Drift clean-ups ~1s instead
  of 2s+, worst second about -6%. Speed slider dropped from the to-do: a good default is enough.
- 0.11.0: setting for opening the bags during an auto-sort (SedimentDB.openBags): "pause" (default, as before)
  or "finish" (send everything left at once, unpaced, in auto-sort's own order; a separate `hurry` flag, not
  the button takeover, which switches to the full order). Idea (user): sort slowly in the background, finish
  now when the bags open; makes a full-order background sort viable. Sim: finish-now gives the same placement
  moves as an uninterrupted auto-sort and never pauses.
- 0.10.2: editing safety. Bug (2026-11-24): two weights (Miscellaneous class 15, Blacksmith Hammer 0.02)
  vanished from the ladder unseen. Cause: the ladder re-sorts on every change, so a row frame can change
  hands; a still-focused number box saved its stale text (blank = remove) onto whatever rule now owned the
  row. Fix: a box remembers the rule and text it was focused with and only saves if both still apply; any
  focused box is finished before a re-sort; removing doesn't re-sort (row stays, greyed, with Undo); clicks
  within 0.3s of a re-sort are ignored; late item names relabel in place. The weight popup gets the same
  guard (it follows its item when a sort moves it). Escape now cancels instead of saving, everywhere.
  Recovered from SavedVariables/SedimentSort.before-accidental-removal.lua (the 13:26 save) by diffing.
- 0.10.1: progress sweep shows work, not time: swaps done out of swaps known, never backwards,
  held below full until the sort really ends, kept across pauses. It glides smoothly (user: plain steps per
  swap "isn't useful"): toward the next swap's mark at this sort's pace, waiting there if the swap is late,
  catching up in a straight line within 0.15s when behind. Tested with a fake clock: never backwards, never
  full early, never past the next mark. User report: after sending mail and
  closing the bags, a full sweep then a smaller second one (a too-short time estimate let the cooldown finish,
  then the next round put up a new one); and a slow sweep on a fast sort (too-long estimate). The time
  estimate (Sort.EstimateSeconds) is gone. Sim also checks auto-sort settles: right after an auto-sort, a
  second one never moves anything (it didn't; not the cause).
- Renamed 2026-11-22 to match the GitHub repo: folder ~/Source/SedimentSort, SedimentSort.toc, AddOns symlink
  SedimentSort, saved settings in SavedVariables/SedimentSort.lua (copied from Sediment.lua with the game
  closed; the old file is left as a backup). Display name, chat prefix, /sed and SedimentDB unchanged.
- 0.10.0: settings window (Settings.lua), /sed or the popup's Settings button. Ladder tab: every set weight
  (items, flags, subclasses, classes, default) light to heavy with the sink line drawn across; edit in place,
  x clears; "Not set" lists bag categories falling through to the default, with counts and a box each. General
  tab: auto-sort on/off, wait, speed budget, sink line, default weight, reset to starter weights (confirmed).
  Edits queue an auto-sort. /sed help lists commands (bare /sed now opens the window).
- 0.9.0 bench: Drift scramble mode (four distinct items move to the top of the gap, each leaving a hole: the
  everyday case; default mode). Smoothness metrics replace average FPS (which flattered long sorts): worst
  second (lowest FPS over any one-second window during the sort and the second after, as a % drop from normal
  - the headline), hitches per second (frames over 1.5x normal frame time), worst frame vs normal. Readout
  shows as one line ("Partial: 2 moves, 1.4s, -2%, 20ms"; details in its tooltip) in the strip under the bag's search box whenever the bench's "Status text" checkbox is on
  (SedimentDB.benchStatusText, default on); the bench window sits above the bag.
  Fix: the swap allowance reset at each round, so a two-round sort's two hitches came a quarter-second apart
  (seen in game after a quest reward: 2 moves, worst frame 22ms); it's now set once per sort.
- 0.9.0: auto-sort uses the partial order (stableFill2 from the benchmark): equal-weight groups keep their order,
  identical stacks stay together, and a band whose position shifted moves whole groups adding up to the shift
  from one end to the other instead of sliding. Button sorts keep the full order. Toggle in the test bench
  ("Auto: Partial/Full", SedimentDB.autoOrder) for in-game A/B. Sim (built-in, 20 seeds): loot+use 8.6 -> 2.7,
  set swap 7.3 -> 1.3, loot 3 15.8 -> 5.5, use 3 16.9 -> 8.1 moves. Bench history records which order ran.
  The sim's pause test now compares placement moves only: which of two same-item stacks (different counts)
  ends where can differ by run, so the restack phase may differ by a move; the sim now also asserts partial
  stacks end last.
- Done 2026-11-21: Blizzard's per-bag "Ignore cleanup" setting is ignored (the user: antithetical to the addon).
  Bags.IsSortable no longer reads it; the user's Blizzard settings are left untouched.
- 0.6.0: reagent bag (verified in game 2026-11-21: silk moved out came back to its spot). The user noticed it "doesn't work very well anymore":
  Blizzard's sort used to move crafting reagents into it, and Sediment had replaced that sort. Now:
  merge (preferring reagent bag stacks as destination) -> transfer (reagents from normal bags into empty
  reagent bag slots, one round) -> placement planned per zone (a chain crossing zones could route a
  non-reagent through a reagent slot mid-sort) -> restack within a zone. Eligibility = isCraftingReagent
  (C_Item.GetItemInfo, 17th return). If the game refuses a transfer, the item goes back, is remembered for
  the session (Bags.notReagentBag), and the sort carries on. Sim covers a 24-slot bag and an overflowing 6-slot
  one, plus a flagged-but-refused item.
- Done 2026-11-21: combat. The streaming sender didn't re-check combat between swaps, so a stream running into
  a pull hit ADDON_ACTION_BLOCKED (user screenshot in Shadowfang Keep). Now every swap path checks
  InCombatLockdown, PLAYER_REGEN_DISABLED stops a running sort at once, and an interrupted auto-sort resumes
  after combat.
- Rule (user, 2026-11-21): bags closed, auto-sort moves things; bags open, ONLY the sort button does. Opening the
  bags mid-auto-sort pauses it on the spot; it re-plans and finishes once they close. (Replaced a same-day
  version that finished the sort in a burst when the bags opened: the user had a scroll jump twice under the
  cursor while trying to use it.)
  A spell waiting for a target doesn't matter with the bags closed (user, 2026-11-21): no check for it.
- 0.7.0: special bags by their own type. Bug found by the user: on another
  character the reagent bag slot holds an herb bag, and Sediment tried to put a feather (a crafting reagent)
  in it. A bag's type now comes from the bag item (container subclass 11 = reagent bag) and its family
  (GetContainerNumFreeSlots); a profession bag takes items whose C_Item.GetItemFamily matches, wherever it sits,
  so profession bags in the normal slots are sorted too (was parked). Profession bags fill before the reagent
  bag (an herb that's also a reagent goes to the herb bag). Refusals remembered per bag. Sim: big/small
  reagent bag, herb bag in the reagent slot, mining bag in a normal slot; 300 seeds pass.
- 0.7.1: pausing keeps the plan (user: "I think that worked", 2026-11-22). Opening the bags mid-auto-sort used to stop
  it and throw the plan away; re-planning after every interruption made a long chain crawl one slot per
  interruption (user: a non-set cloak swapped into the set band stepped down one slot each time they opened
  the bags as the sweep started; the first swap of a chain's reversal is "first slot <-> its neighbour").
  Now it pauses with the plan and the streamed round's progress kept; when the bags close and have been quiet
  for the auto-sort delay, it checks the remaining swaps still find what they expect (item and count at both
  ends) and carries on, else re-plans. The sort button during a paused auto-sort takes it over at full speed
  (it used to cancel it). Sim: interrupting after every swap gives exactly the uninterrupted move count.
- 0.8.0: test bench (verified in game 2026-11-22). Dice button left of the sort button opens a small window:
  mode button (Minimal: a few top/bottom swaps; Full: shuffle; Maximal: reverse + a few swaps), seed box
  (Park-Miller, since math.random can't be seeded: same seed on the same sorted bag = same mess), Scramble.
  Scrambles run through the sort engine at full speed, normal bags only, then queue an auto-sort. Every sort
  records moves, rounds, seconds, our ms, worst frame and FPS vs the frame rate just before it
  (SedimentDB.benchHistory, last 20; the window shows the latest). Gotcha found: empty slots as nil make # stop
  at a gap, so the slot count is passed separately.
- 0.7.0 also: progress sweep. A cooldown frame (GCD clock) over
  BagItemAutoSortButton and MainMenuBarBackpackButton runs for the estimated time left (Sort.EstimateSeconds:
  rounds x 0.3s server wait + streamed swaps x running-average swap cost / budget / FPS), re-aimed every
  round. Success ends it with the cooldown bling; interruptions clear it; sorts that move nothing never show it.
  Lives in Sediment.lua (no new file, so no client restart).

## Onboarding questionnaire and empty starter rules (designed 2026-11-24, built 0.16.0-0.17.0; replaced by Order in 0.19) (NOTES.md)
Why: first real user feedback (2026-11-24): onboarding was hard (didn't use "Set weights", didn't realize OK did
anything), the default weights were bad (they carried the developer's opinions, e.g. hearthstone on top, and a
weight for a Blacksmith Hammer the user didn't have), and they wanted to keep items out of the reagent bag.

Decisions (user, 2026-11-24):
- **Start with no rules.** Tied items fall back to the full order (class > subclass > item), so with no rules
  Sediment behaves like an ordinary by-type bag sort; weights add preferences on top. The starter set (and
  "Reset to starter weights") becomes empty; existing users' saved weights are untouched.
- **New installs default auto-sort to the Full order.** With no rules everything ties, and Partial keeps tied
  items where they are, so a new user's bag would never get organized. Partial stays as the option for people
  with weights.
- **A questionnaire instead of a wall of text**, with Back on every step and Skip on every question.

The questionnaire:
1. Layout first: "Where do you want your empty space?" Middle (Sediment's float/sink split; sink line 50),
   bottom (everything packed from the top, like a normal sort; sink line >= 100) or top (everything packed
   from the bottom; sink line <= 0). This is the "sink line at 0 or 100" case, in plain words. Later
   questions say "float/sink" in the middle layout and "near the start/end" in the packed ones.
2. Fixed questions, each sorting live (button speed; the bags are open):
   - Hearthstone: first or last?
   - Anything you want next to your hearthstone? Select mode opens; click items; OK sorts.
   - Gray junk: float or sink?
   - Trade goods: float or sink?
3. Special cases, only if the player has such items: Equipment set items (keep together, near the top?),
   BoE gear (float or sink?), spare bags/containers (float or sink?), Quest items.
4. N more questions generated from the item classes actually in the bags, ordered by how many items each
   covers (so the first answers sort most of the bag). "Split this up" on big classes asks per subclass
   (e.g. Consumables -> Potions / Food & Drink / Bandages). The remaining questions are the "Not set" list.
5. Review: the resulting stack top to bottom, with up/down arrows to reorder and the sink line between the
   halves. This is where "ranking instead of numbers" lands: answers assign rungs, the review orders them,
   numbers stay hidden.
- Progress ("4 of 9"), Skip, Back (undoes that step's rules and re-sorts), "Finish later" (remembers the
  step). Re-runnable from the ? / welcome later; answers only overwrite the rules they're about.
- Pitch (draft): "Your bags, always in your order. Sediment keeps your bags sorted all the time, quietly,
  while they're closed. You decide the order: what floats to the top, what sinks to the bottom, and what
  sticks together. New loot lands in the gap between, so you always see what's new. Start broad ('trade goods
  sink') and add exceptions ('but keep my fishing pole up top'): the most specific rule wins."

Separately (same feedback): **keep items out of special bags.** A "Keep in my normal bags" checkbox in the
weight popup (per item, maybe per category); such items are never transferred into a special bag, and ones
already there are moved back out (a new phase: today nothing leaves a special bag). Maybe also a switch to turn
reagent-bag filling off entirely.

Order to build (proposed): keep-out-of-special-bags -> empty starter rules + Full default for new installs ->
questionnaire.

## Matching vs the proven minimum (2026-11-24) (NOTES.md)
External review (pasted by the user): PlanPlacement matches identical items/empties greedily (fixed points,
direct pairs, then slot order), which can make fewer, longer chains; swaps = misplaced - chains, so it can
use more swaps than needed for the same target. Its example (B C A B C D -> D B C A B C: 5 swaps vs 4) is
correct. Measured with dev/min_swaps.lua (exhaustive max-cycle search, checked against brute force; run
`SEDIMENT_MEASURE=1 lua dev/sim.lua <SV> <seed> bench`), everyday bench events, 20 seeds:
- auto-sort (partial): 21290 swaps vs proven minimum 20821 = 2.3% extra; 90% of plans already optimal;
  worst plan +2 swaps.
- full order: 1.3% extra; 14% of plans above minimum; worst +2.
Decision (user): not worth acting on.

## Target choice vs better layouts (2026-11-24, same bench, SEDIMENT_MEASURE=1) (NOTES.md)
For each plan: min swaps to the partial order's layout vs the best layout a local search finds (move any
whole group anywhere in its band, keep changes that lower the proven count), and a floor (contents outside
their band region must move; one swap moves at most two). 20 seeds:
| event       | ours  | best found | floor | found vs ours |
| loot + use  | 3055  | 2637       | 1815  | -13.7%        |
| use 3       | 9222  | 8145       | 5539  | -11.7%        |
| weight edit | 1121  | 1011       | 829   | -9.8%         |
| set swap    | 1570  | 1479       | 1134  | -5.8%         |
| loot 3      | 5853  | 5515       | 3796  | -5.8%         |
| all         | 20821 | 18787      | 13113 | -9.8%         |
Headroom of at least ~10% in target choice (the floor is loose). Reviewer suggested a candidate planner behind
a switch. Decision (user, 2026-11-24): not worth it: ~one swap saved every 3-4 loot events, and a swap's
5-10ms on one frame isn't noticeable. If revisited: score candidates with PlanPlacement's own swap count (not
the exponential solver), hard time budget with the current choice as fallback, a "Partial+" bench toggle for
in-game A/B, test on fresh seeds and a second character's bags. Splitting pick-up/put-down across frames is
parked for the same reason (per-swap cost isn't noticeable).

## Within-weight order: benchmark (2026-11-22, dev/sim.lua bench mode, 10 seeds x 60 events) (NOTES.md)
Idea (user): equal weight means "don't care", so auto-sort shouldn't impose an order inside a weight band.
Proposed split (user): the button does the full canonical sort; auto-sort does the partial one.
Average moves per event, starting from a sorted bag:
| event        | current (class/subclass/ID) | stable (current position) | stableFill |
| loot + use   | 14.8                        | 13.6                      | 4.2        |
| set swap     | 12.8                        | 1.5                       | 0.9        |
| weight edit  | 1.5                         | 1.4                       | 1.0        |
- stable: within a band, identical items together, groups in current order (light bands append, heavy bands
  prepend: both grow toward the gap). Adding set-name grouping (stableSets) cost most of the set-swap win (9.4),
  and the user doubted its use, so it's out.
- stableFill: stable, plus within each band one whole group of identical items may move to the band's front or
  back when that leaves fewer slots wrong. A used-up item then costs about one move per later band instead of
  one per later item. Identical stacks are never split (sim asserts it); classes may mix inside a band (the user
  is fine with that, not with split stacks).

Second bench (20 seeds x 60 rounds of five events; bags fuller, so loot + use differs from the first table):
| event        | current | stable | stableFill | stableFill2 |
| loot + use   | 8.1     | 7.6    | 2.7        | 2.8         |
| set swap     | 7.1     | 2.1    | 1.3        | 1.3         |
| weight edit  | 1.3     | 1.3    | 0.8        | 0.5         |
| loot 3       | 14.9    | 14.3   | 7.6        | 5.3         |
| use 3        | 16.0    | 16.3   | 11.1       | 7.9         |
- stableFill2 (user's idea): also every rotation at group boundaries, i.e. when the bands before grew or shrank
  by N, move whole groups adding up to exactly N from one end of the band to the other. Same as stableFill when
  bands shift by 1; clearly better when they shift by more (multi-item loot, several things used up).

## Early history (0.1.0-0.4.0, 2026-11-20) (NOTES.md)
Historical; current behaviour is under "How it works now" at the top.
- 0.1.0: weight cascade with the starter preset, gravity sort, takeover of the bag sort button (left-click sorts,
  click again cancels), /sed why, /sed scan. Honors the per-bag "Ignore cleanup" setting. Skips special bags and
  the reagent bag.
- 0.2.0: Alt+right-click popup (Popup.lua), a post-hook on HandleModifiedItemClick. Shows the levels that apply
  to the item plus the sink line, all editable; blank = inherit; "Sort now" button; follows the item by item ID
  when a sort moves it. Two-round placement (below).
- 0.3.0: Equipment set flag.
- 0.4.0: auto-sort on loot (section above), right-click toggle, /sed auto, /sed auto? (what it's waiting for).
  Busy-window and bag checks use IsVisible: IsShown on SendMailFrame was true with the mailbox closed, which
  blocked auto-sort forever.
- 0.4.0 also: item pick-up/put-down sounds muted while a sort runs (Sound.lua, MuteSoundFile on the 36
  sound/interface/pickup files, IDs 567542-567577 from the community listfile). Verified on Forever with
  /sed mutetest. Mutes are reference-counted, and a sort releases its mute 1s after it stops: unmuting right at
  the stop let the last round's put-down sounds through.
- On login Sediment checks every module loaded and says so in chat if not (new .toc files can need a client
  restart).
- Not built yet: the settings panel (categories not in the bags, item weight list, preset reset).

### How the sort works
- Rounds: send every move that uses no slot twice (no cap: a round is at most half the slots), wait for the
  game to confirm, repeat. Phases: merge partial stacks, place items, then put partial stacks last in their
  group (drop the group's last bigger stack onto the partial one).
- Placement is always 2 rounds: the rearrangement splits into chains, and shifting a chain by one = reverse it,
  then reverse all but its first slot. Each reversal is disjoint swaps. No free slot needed. Direct pairs (two
  slots that each hold what the other wants) are matched first to keep chains short. The user had the same idea
  independently ("almost any move in 2 swaps").
- Every round re-reads the bags and checks them against the plan; a mismatch (loot, user moves) re-plans.
- dev/check_globals.sh: run after every change. Fails on any global that isn't a known WoW API or Sediment's
  own; catches a local declared below the function that uses it (bitten twice: cpuMs in Sort.lua, then
  lastBagUpdate in AutoSort.lua's QuietLongEnough, 129 errors in game). The sim mocks AutoSort, so it can't.
- dev/sim.lua runs the real sort against mocked APIs using a saved /sed scan, with slot locks modelled:
  `lua dev/sim.lua <SV file> [seed] [show]`. 200 shuffles: full sort 3-6 rounds (extra rounds are merges; the
  sim splits stacks on purpose); "last floater jumps to the top" and back: always 2 rounds.
- In game: 17 moves in 2 rounds = 0.7s; 13 moves in 3 rounds = 0.8s; no server errors.
- Dropping a full stack onto a partial one tops it up and leaves the rest behind (confirmed in game).

## First probe findings (0.0.1, 2026-11-20) (NOTES.md)
Still true: how Forever classifies items, which shaped the starter weights.
- [x] /sed movetest: addon item moves work ("move OK", 2026-11-20).
- [x] Combined view: backpack slot 1 = top-left, last bag's last slot = bottom-right (confirmed in game 2026-11-20).
- [x] /sed scan (2026-11-20, mid-crafting so not a typical spread):
  - Hearthstone: Miscellaneous > Junk, white, bound. Cozy Sleeping Bag and Night Watchman's Torch are there too
    (blue and green). Confirms Misc > Junk is not trash.
  - Profession tools land in Weapon: Blacksmith Hammer = Weapon > Miscellaneous, Fishing Pole = Weapon > Fishing
    Pole, Rock Chipper (mining pick) = Weapon > Two-Handed Axes. Flint and Tinder = Trade Goods > Other.
    Class or subclass weights can't separate them from gear; they need item weights.
  - Memories of Valor is gray but bound: the gray flag would sink it as trash. Needs an item weight if kept.
  - Quest items are class Quest and carry the quest flag.
  - Consumable subclasses seen: Food & Drink, Potions, Other, Permanent (shield spike).
