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
- **Test and pick the defaults** from the traces (dev/trace_report.lua): lanes per behavior, and whether one
  send per frame is needed. Players then get those numbers; the debug settings stay for later testing.

## 2. The data change (PLAN.md, Phase 4)

- **The Ordering stored as a list** instead of weight numbers, item names kept in the save, History saved as
  lists. The biggest simplification, and several features below (export/import, name rules, flags, the
  category browser, presets) would otherwise be built on the numbers and then rebuilt. Done before Phase 3.

## 3. Finish the restructure (PLAN.md)

- **Phase 3, the debug code into the debug addon.** After group 1, so the final debug tools move once.
- **Phase 5, the converter** from the old Sediment save (a dev script).
- **Phase 6, comments and docs.**
- **Phase 7, switch over:** merge to main, rename the folder and the GitHub repo.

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
- **Options > AddOns entry.** Disorder isn't in Blizzard's AddOns settings list, where players look first. An
  entry there that opens the settings window.

## 5. Features (each its own discussion)

- **Building an order without chasing items** (user, 2026-11-27, brainstorm; not needed yet). Since sorts went
  to one swap at a time (stable, but a big reorder takes several seconds), items keep moving while you click
  them in Select Mode during setup. Ideas:
  - Tell players the first setup is slow. Doesn't fix the chasing.
  - Hold sorting while Ordering is open: edits only change the list, the bags sort once when Ordering closes,
    and an Apply button sorts on demand. Nothing moves while building; one sort instead of one per edit; it
    removes the per-edit sort and its settle. Cost: no live sorting while editing (asked for on 2026-11-25).
  - Middle ground: hold sorting only while Select Mode is on (picking items in the bags); dragging entries in
    the list still sorts live.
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
