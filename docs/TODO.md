# Disorder: to do

What's next, in order, then everything agreed or considered that's still open. How the addon works now is
NOTES.md; done and dropped work is HISTORY.md.

## The plan: six steps

On the `redesign` branch until step 6. Each step ends with all checks passing, the user trying it in game, and a
commit when the user says.

### 1. Your Bags, dragging, zones (done)

The Your Bags panel, dragging items onto the list, the zones menu at the pointer (`docs/REDESIGN.md`).

### 2. The switch (next)

- Nothing moves while the window is open: no edit sorts, no Apply. Closing the window lets auto-sort do it, quickly
  if the bags are open by then.
- The real bags close when the window opens; the player may open them again, and nothing moves until it closes.
- Auto-sort is the only sort: no button sorts, no edit sorts; the swap-lane settings for those kinds of sort go.
- The gear covers Blizzard's sort button, in its place. We still own the button's click so Blizzard's sort never
  runs; check whether Forever's bag menu has a "Clean Up Bags" entry that needs the same.
- Removed: Select Mode and the outlines on the real bags, the "Sort X as" column, Apply, the Alt+right-click popup,
  the long help paragraph (short instructions per pane instead). With the popup gone, there's no way to hold
  anything out until step 3 builds the Hold out section: fine (user, 2026-12-02).
- The debug addon changes in step: with no edit or button sorts, Debug > Tools' swap lanes lose those two kinds
  (`Sort.LANE_KINDS`), in the debug repo too.

### 3. The rest of the design

- Undo for the last change in the window: try it, decide what one step is.
- Hold out as its own section: a view of everything a profession bag would take, wherever it is; drag onto Held out
  to hold it out, drag back to release. Options keeps Timing and the Class Bags line.
- Locked items in Your Bags: a red tint and a tooltip, for everyone. The debug addon's overlay on the real bags goes.
- Removing by dragging an entry, or one part of a combined entry, out of the list (instead of x).
- "Not in your bags": a row of common types you aren't carrying, dragged like items.
- The first run: the default order, or just the Empty Space.
- Help: three short lines per pane; the Your Bags subtitle.
- Profession bags in Your Bags, if wanted.
- Your Bags in the click-through test (dev/setup_check.lua): today it isn't loaded there, so nothing checks it
  automatically; the simulator only checks the preview.

### 4. Simplify

For smaller, tighter code: nothing players use removed, no change in behaviour.
- Measure: code lines in the main addon, comments and blank lines left out:
  `cat *.lua | grep -vE '^\s*(--|$)' | wc -l` from the addon folder. Take the baseline when step 3 is done; the
  target is at least 15% fewer.
- Look at what the redesign leaves: `Settings.lua` and its shared UI helpers, History (`History.lua` and History's
  half of `Rules.lua`), and code for problems that are gone: the clearing of long-retired saved values (`lastMove`
  in Core.lua, the `bagIcon*` values in SortButton.lua), `Rules.lua`'s fallback for a missing `Text.lua`, and whether
  the per-file load marks and the login check still earn their place (a /reload does load new files on Forever).
- What to look for: duplicated code, code for removed features or settings, special cases a simpler shape would
  make unnecessary, helpers used once.
- Each cut goes past the user first when it changes anything a player sees or a check covers; checks change only
  to follow code that moved, never to make a cut pass.

### 5. Comments and docs

- Comments say what the code does and why; dated conversation notes in the code ("user, 2026-11-28: ...") move into
  NOTES.md or HISTORY.md.
- NOTES.md's "How it works now" rewritten for the new design; the README read through against the code.
- `Text.lua`'s header still says Sediment.

### 6. Merge into main

When the user is happy in game: `redesign` merges into `main`, and testers get it.

## To confirm in game

- **Lanes stress test:** fast changes while a sort runs, with the bags open and with the sort button; then look in
  the trace for "gave up on swap: stuck". 6 lanes, one per frame, has looked solid in everyday play.
- **Class bags and spare bags** (2037a6c, "hard to test"): arrows in the quiver left alone while hunting, new
  arrows still moved in; a spare quiver never sent to the equipped one; no "only arrows" error.
- **Starting from scratch:** with no saved file, the first open of Ordering lays out the default order and turns
  on the Combined Backpack (the CVar call Blizzard's bag menu makes; never seen in game).
- **Without the debug addon:** no Debug group, no status line, no red overlay, no debug data in the save.
- **Combat and chat** (2026-12-01): the sort button and the gear turn red in combat and back after; a button
  sort cut short by combat finishes afterwards; nothing from Disorder in chat apart from `/dim` in combat.
- **Class bags fill only** (2026-12-01): arrows move into the quiver even with the fill switch off; the popup
  shows no Hold out boxes for arrows; Options shows the quiver under Class Bags.
- **Options' bag sections** (2026-12-01): Profession Bags with the reagent bag, Fill automatically and Held out;
  Class Bags only with a class bag; with neither, neither shows.

## Player-facing polish (small, no new features)

- **Hold out names.** The popup's Hold out checkbox says "all Other" for Consumable/Other, a part without its
  group (seen on Waylaid Crate: Earthly Expert Herbs, 2026-11-26), and the Held out list shows the same "all
  Cloth" style. Name them like the entries: "Consumable/Other", no "all".
- **No "row" in player-facing text** (user, 2026-11-26: "users won't know what a row is"). The popup's hint
  "Add gives it a row; arrange rows in Order." is unwieldy; "row" is also in the Ordering help paragraph. The
  README says "entry" until the game's word is decided. "Add to Order" as the button was considered and set aside
  (wider popup).
- **Readable help.** The Ordering help paragraph is small (GameFontHighlightSmall) and dense; nobody reads it.
  Quick win: a normal-size font. Full answer: a guided tour (details below). User, 2026-11-28: Apply took away
  Ordering's live feel (the bags no longer move as you edit), so a tutorial is needed at some point.
- **Options > AddOns entry.** Disorder isn't in Blizzard's AddOns settings list, where players look first. An
  entry there that opens the settings window.

## Features (each its own discussion)

- **The Ordering and Hold out experience:** being redesigned (above, `docs/REDESIGN.md`). The model underneath
  stays; Hold out gets its own drag-and-drop section there.

- **Category browser** (user, 2026-11-27): add entries for kinds of items you don't carry yet, from a list of every
  group, group/part and flag, without needing the items in the bags; today Ordering only knows what's in the bags
  or already has an entry. Also the nicer way to build an order from scratch. Liked, but a lot of work; with the
  Ordering stored as a list, the browser is a second list next to it.
- **Buff food and Drink flags, and name patterns.** Buff food from the tooltip's "well fed", Drink from the use
  spell (details below). Also (user, 2026-11-26): rules matched by name, e.g. name contains "Waylaid" for the
  Waylaid Crates the game files under Consumable/Other. Open: how a pattern rule is made and named in Ordering, and
  where it sits in the cascade (with the flags?).
- **Rules export / import.** Copy the rules (the Ordering and what's held out) as a text string to share or back up;
  paste one to load it. Open: replace or merge on import; rules only, or the Options too. An import would save to
  History first, like Load.
- **Presets for lazy folk.** A few selectable layouts, e.g. "Junk on top", "Junk on bottom", "Junk in the middle".
- **Per-character History.** Instead of profiles: a per-character History, or just a per-character pinned save.
- **Orange outlines any time.** The not-ordered outlines outside Ordering too (today only while it shows), as a
  switch. Settings.SetHighlight already does the drawing.
- **Sort when Ordering closes** (considered with Apply, not built): closing keeps the changes; the next sort uses
  them.

### Guided tour: details (parked 2026-11-26)
Written when Sediment still had a welcome screen and the bags re-sorted on every edit (both gone): the steps need
redoing around Ordering, Apply and Start Fresh as they are now.
The Order help paragraph is small and dense, and nobody reads it. Idea (user): a short "wizard-like" tour of
callouts pointing at one thing at a time, each with an Okay button. Discussed 2026-11-25:
- Forever has Blizzard's HelpTip (Blizzard_SharedXML/HelpTip.lua: arrow callout, Okay / Next / Got It
  buttons, acknowledge callbacks), but it shows nothing when the player has turned tutorials off (CVar
  hideHelptips). Claude's lean: our own small callout styled like it, which always shows and is testable.
- Suggested steps (at most 5-6): the bag's gear ("Set up how your bags sort"; advances on the click), Start
  Fresh on the welcome (advances on the click), the Empty Space row (rows above pack at the top; new loot
  lands there), the first row below it (sinks to the bottom), any row (drag to reorder; bags re-sort as
  you go), the Select Mode button (hover to find a row, click to add one).
- A step that asks for a click advances on that click; only explanation steps get Okay. Point at rows and
  buttons, not bag slots (Start Fresh sorts the bags just as the tour starts). An x on every callout ends
  the tour; ? replays it. It doesn't auto-start for players who already have rules.
- The paragraph then shrinks to one line in a normal-size font, or goes. (The bigger font alone is a quick
  win either way.) Cost: each step is tied to a button or row, so UI changes need the tour updated.
- Undecided: own callout or HelpTip; advance on the action or Okay on every step; start at the bag's gear
  the first time the bags open or only once settings open; keep the welcome in front (tour after Start
  Fresh) or let the tour replace it.

### Buff food and Drink flags: details
Written in the weights days: read "weight" as the entry's place in the Ordering, and "/sed scan" as Debug > Tools >
Scan bags.
- Buff food flag (discussed 2026-11-20, user said "not quite yet"). Classic data files all food and drink under
  Consumable > Food & Drink. Buff food's tooltip says "well fed" ("If you spend at least 10 seconds eating you
  will become well fed and gain ..."). Plan: for Food & Drink items only, read C_TooltipInfo.GetItemByID(itemID)
  lines, look for "well fed" (case-insensitive), cache per itemID for the session. Make it a flag, so it beats
  the Food & Drink subclass weight. Suggested starter weight 9.5 (just after food at 9).
  Caveats: English text only; odd buff foods (e.g. Dragonbreath Chili) may not say "well fed" and need an item
  weight; Forever may word some foods differently, so show the flag in /sed scan and check against real food.
- Drink flag, same idea: C_Item.GetItemSpell(itemID) names the use spell "Food", "Drink" or "Refreshment".
  Also English names.

## The user's calls, any time

- Archive the SedimentSort repo on GitHub (read-only). Its last release is tagged `sediment-0.20.0`.
- Before a public release (CurseForge, Wago): a release zip without `dev/` and the notes. Testers clone for now.
- **The Disorder family** (an idea): the user's other addons could share the brand: Disorder - Item Manager (this
  one), Disorder - Quest Tracker (Marquee), Disorder - Vendor Filter, Disorder - Pet Manager (CheapFeed, Name
  Hider). Each stays its own addon (folder, saved settings, repo). Later, possibly: a shared look (the words and
  colour conventions in Text.lua), and one Disorder settings window where each addon adds its own group of
  sections (`Settings.AddGroup` already does this for the debug addon). `/disorder` is kept free for that.
