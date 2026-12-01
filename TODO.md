# Disorder: to do

The parking lot: what's agreed to build, and ideas waiting for a decision. Findings, research, test results
and dropped ideas live in NOTES.md; the restructure's phases live in PLAN.md.

Triaged with the user 2026-11-28: work through the groups in this order.

## 1. Stability: swap lanes (next)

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

## 2. The data change (PLAN.md, Phase 4)

- **The Ordering stored as a list** instead of weight numbers, item names kept in the save, History saved as
  lists. The biggest simplification, and several features below (export/import, name rules, flags, the
  category browser, presets) would otherwise be built on the numbers and then rebuilt. Done before Phase 3.

## 3. Finish the restructure (PLAN.md)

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

## 4. Player-facing polish (small, no new features)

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

## 5. Features (each its own discussion)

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

## Housekeeping

- Untested in game: Start Fresh turning on the Combined Backpack when it's off (the CVar call Blizzard's bag
  menu makes).
