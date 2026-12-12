# Disorder: to do

What's next, in order, then everything agreed or considered that's still open. How the addon works now is
NOTES.md; done and dropped work is HISTORY.md.

## The plan: six steps

On `main` since step 6 was done early (2026-12-10). Each step ends with all checks passing, the user trying it in game, and a
commit when the user says.

### 1. Your Bags, dragging, zones (done)

The Your Bags panel, dragging items onto the list, the zones menu at the pointer (`docs/REDESIGN.md`).

### 2. The switch (built, to try in game)

Built 2026-12-02, not committed; how it works is in NOTES.md. To try in game:
- The gear sits over Blizzard's sort button with that button's art hidden: does the broom still show through, and
  do the gear's size and place look right? (Tuning, as before.) Clicking it opens the window; the progress sweep
  shows on the gear and the backpack button.
- Opening the window closes the bags. Edits move nothing, even with the bags opened again by hand.
- Closing the window with the bags closed and nothing changed sorts at once. After loot while it was open, or with
  the bags open, the normal auto-sort rules.
- With no entries (Reset, or drag everything onto Items), Items shows the bags exactly as they are, and
  closing the window sorts nothing.
- The bag menu's Clean Up Bags: Blizzard's sort runs; auto-sort puts the order back once the bags close.
- The debug addon: Swap lanes lists two kinds. (Its red overlay on locked items went in step 3: Items shows them.)

### 3. The rest of the design

Agreed with the user, 2026-12-02, after trying step 2's window. Suggested order: the layout pass, the two strips,
dragging out with undo and redo, Hold out, locked items. Each built only on a yes to its own proposal.
- **The layout pass** (built 2026-12-02, tried in game, adjusted: the Empty Space's inner corners joined, three
  lines of help a side, Start Fresh in the header and renamed **Reset**, "Empty Space" renamed **Free Space**; how it works is in NOTES.md). Two panes in the same box and title style, equal height, close to equal width (the list
  doesn't need today's width). Names: the user's worry was that "Your Bags" reads as the real bags; **Sort Order** (left) and
  **Items** (right), agreed ("Stack" clashes with item stacks, "Inventory" means the real bags, "Order and Chaos"
  would misdescribe a pane that shows items sorted). Items gets the larger share, to be full size some day (user):
  Sort Order is 380 wide. Each pane's help under
  its title, naming the panes rather than "the list" (a new player's list is only the Empty Space). The Empty
  Space's sand run gets 2-3 px of margin so it never touches the runs beside it. The "N items aren't ordered yet"
  line goes (unhelpful, user).
- **Types under the Items grid, and drag then choose** (built 2026-12-02, to try in game; NOTES.md has how they
  work): text chips for 14 common kinds, each hidden once it has an entry; an item's drop opens the menu, even with one
  choice, and a click adds; a type goes straight in between entries and asks only onto an entry; click outside, right-click or Escape cancels. Tried and dropped the same day: type icons,
  a strip of the items not ordered yet. Quality types (White to Orange) set aside: where a quality ranks against
  groups makes it complicated (user). Not handled yet: very full bags may not leave room under the grid; the Items
  box would scroll (agreed, when needed).
- **To discuss next** (user, 2026-12-02, end of day; the Types and drag-then-choose build felt smooth in game):
  combining entries in Sort Order (drag an entry onto another; built 2026-12-03, to try in game); splitting a combined entry (right-click, Split; built 2026-12-03, to
  try in game); the Items grid at full 1:1 size with the bags. Also: commit the work since 606f49d, and whether
  the dragged chip should match the chips' new item-slot look.
  Answers (user, 2026-12-03): combining an entry onto another opens the menu, as a type onto an entry does;
  dragging any entry out onto Items removes it, combined or not (its items fall back to the next broader rule that
  orders them, or to unordered), and splitting a combined entry is a right-click; Undo covers everything in the window (Sort Order, Reset, Hold out); Items at 1:1 size (slot size, filling from the bottom right, icons, outlines and empty-slot art done 2026-12-03;
  the spare width on the right kept for now, to decide later: narrow the window, or keep it for profession bags) and
  layout with the real bag if possible (the same columns and bag order: read them off the real frame first).
- **Previewing a choice** (REDESIGN.md): hovering a menu choice lights the items it would cover. Not yet (user,
  2026-12-02).
- **Removing by dragging** an entry onto Items (built 2026-12-03, to try in game): Items lights up while it's held
  there; dropping elsewhere off the list does nothing; the x is gone. Dragging one part out of a combined entry
  waits: the entry would need its parts as rows.
- **Undo and Redo** for the whole window (built 2026-12-03, to try in game; NOTES.md has how it works): Undo and
  Redo in the header, cleared when the window closes.
- **Custom: text rules** (planned with the user, 2026-12-03; the matching and the editor built 2026-12-04, to try
  in game, NOTES.md has how they work; Edit and the ready-made chips not built). Replaces the name-pattern idea and the Buff
  food / Drink flags below.
  - A **Custom** chip in Types. Dragged into Sort Order (between entries or onto one), it opens a small editor beside
    the pointer instead of the one-choice menu: "Look in [x] Name [ ] Tooltip", then **starts with**, **contains**,
    **ends with** (one box each), "N items match", Add. Escape, right-click or a click outside cancel, as the menu.
  - Matching: case-insensitive plain text, no syntax for players. Every box filled in must match (so "starts with
    Heavy" + "ends with Leather" narrows). Name and Tooltip both ticked: either may match. Tooltip means every line
    under the name (Use:, Equip:, flavour text, requirements); starts/ends apply per line, and each box may match
    on a different line (user, 2026-12-04).
  - "Or" comes from combining: two Customs in one entry (`^thing|other$` is "starts with thing" combined with "ends
    with other"). `*` isn't offered; "contains" + "ends with" covers most of it. A raw pattern box (`^a|b$`, `*`) only
    as a debug-addon tool, if the editor turns out to miss something.
  - While typing, Items lights up what matches. The entry is named from the boxes (`Heavy…Leather`, `…Potion`,
    `…well fed…`). Right-click an entry, Edit, reopens the editor (the same right-click menu as Split).
  - Ready-made Customs in Types, as examples: **Well Fed** (tooltip contains "well fed"), **Food** (tooltip contains
    "while eating"), **Drink** (tooltip contains "while drinking"). English only; a player's own Customs work in any
    language, since they type what their tooltips say. Check the wording against Forever's real food and drink.
  - Rank (agreed with the user, 2026-12-04): just under single items, above the flags (less specific than one item,
    likely more than any other designation); when two Customs match one item, the higher entry in Sort Order wins.
  - Tooltips are read by item ID (not bag slot, so durability, cooldowns and Soulbound don't vary between copies),
    once, the first time a bag scan sees the item; the text is kept for the session only, in memory. An item whose
    data hasn't loaded counts as not matching until it arrives, then Items redraws. Each Custom's answer per item is
    remembered, so sorting checks it as cheaply as a group.
  - First, a probe in game: does Forever have C_TooltipInfo, or do we read through a hidden tooltip; and how long a
    pass over full bags takes. Built 2026-12-04 in the debug addon (Debug > Tools > Tooltip probe; results in its
    save's `tooltipProbe` after a /reload), to run with a food, a drink and a buff food in the bags.
    First run (2026-12-04, 34 items, all cached): Forever has C_TooltipInfo; use it. 2.7 ms for all 34 on the
    first pass, 1.65 ms on the second, 0.73 ms the slowest item; the hidden tooltip took about 7.5 ms and carries
    other addons' lines (Sell Price, Disenchant results), which a Custom must not match. C_TooltipInfo ends with a
    blank line and can leave grammar codes in the text (`1 |4Sec:Sec; Cooldown`). Forever's wording: "Must remain
    seated while drinking.", "Must remain seated while eating.", "you will become well fed". Found: some items
    (Frog Leg Stew, Skin of Dwarven Stout, Greater Mana Potion, Student Fodder) came back with no "Use:" line
    either way, yet the game's tooltip shows it on hover (user's screenshot): the spell text loads later than the
    item. So a Custom must read again once it arrives.
    Second run (2026-12-04, after a fresh login, 40 items): which items lack their "Use:" line changes from login
    to login (this time Empty Bait Cage and Volatile Rum). `C_Item.GetItemSpell` gives the use spell;
    `C_Spell.IsSpellDataCached` says no for exactly those; `C_Spell.RequestLoadSpellData` brings
    SPELL_DATA_LOAD_RESULT about 13 ms later, and the next read has the line. So: read once, ask for the spell's
    data when it isn't cached, read that item again on the event. The ready-made Customs' wording misses some
    items: Student Fodder says "Eat a handful..." (spell "Trail Snack"), alcohol says "A typical alcoholic
    beverage." (spells "Standard Alcohol", "Strong Alcohol"); the user's call whether those count, later. The
    probe is done.
  - **The matching** (built 2026-12-04, Custom.lua). Each box filled in must match some line, not necessarily the same one (user, 2026-12-04: "if any line
    starts with X and any line ends with Y, it's a match").
  - **The editor** (agreed with the user, 2026-12-04; built the same day, to try in game; NOTES.md has how it
    works). Not in it yet, each its own step after trying it: right-click, Edit on a Custom entry; the ready-made
    Well Fed, Food and Drink chips. Tried in game 2026-12-04: a Well Fed Custom ("…well fed…") works and looks
    good (user), and the "…" shows in the game's font. After trying it (user, 2026-12-04): the preview counts only what
    the Custom would sort where it's dropped, and lit slots are gold over the slot (also a hovered entry's), the
    locked red softer; built, to see in game. Still to tune: the gold's strength, the editor's layout and where
    it opens. Committed 2026-12-10, after days of use.
  - **Which Custom wins an item two match: open** (user, 2026-12-04, thinking it over). The higher entry wins now,
    so the list's order does two jobs, where items sit and which Custom wins, and the second isn't visible: the
    user made Well Fed, Food and Drink, dragged Well Fed under Food and Drink to put buff food at the bottom, and it
    didn't follow ("I suspect a user would do the same thing"). The user: "we need ranking, but it could be
    simpler, like high, medium, low". Discussed: (1) the narrower Custom wins, by how many of your items each
    matches, the higher entry on a tie (Claude's lean, with a tooltip line on a Custom that loses items to
    another); (2) a rank per Custom, set on its row (the user's idea; high/medium/low would be the simple form);
    (3) an Except box in the editor, so Customs needn't overlap. Not decided.
  - Saved as a new rule kind ("custom"), its key the boxes and ticks in a fixed text form, so History, Undo and
    combining handle it like any rule.
- **Hold out as its own tab** (removed 2026-12-11 on `managed-slots`, with the fill switch: user, not needed; was
  agreed 2026-12-04 and built the same day): a Profession Bags section laid out and worked like Ordering, Held out on the left, a grid of
  everything the profession bags would take on the right; the Fill switch in its header; Options keeps Timing and
  Class Bags. Greyed out with no profession bag (user), still open with held-out rules left. Open: the grid doesn't
  scroll (a full reagent bag plus reagents in the normal bags could outgrow the box). The Ordering page's
  spare width is no longer kept for profession bags.
- **Locked items** in the Items pane (built 2026-12-03; seen working in game 2026-12-04, user's screenshot at a
  vendor): a red tint and a tooltip line, for everyone; the debug addon's overlay on the real bags is gone.
- **The first run and Reset** clear to just Free Space (built 2026-12-02 with the strips); the Combined Backpack still
  turns on. `Rules.DefaultOrder` is unused now (a preset, later, if anything; step 4).
- **The click-through test** (dev/setup_check.lua) loads VirtualBag.lua (done 2026-12-02): the Types chips, drag then the
  menu, each way to cancel, a grid item's choices, Reset.
- Later, not now: profession bags in the Items pane.

### 4. Simplify

For smaller, tighter code: nothing players use removed, no change in behaviour.
- Measure: code lines in the main addon, comments and blank lines left out:
  `cat *.lua | grep -vE '^\s*(--|$)' | wc -l` from the addon folder. Take the baseline when step 3 is done; the
  target is at least 15% fewer.
- Look at what the redesign leaves: `Settings.lua` and its shared UI helpers, History (`History.lua` and History's
  half of `Rules.lua`), and code for problems that are gone: the clearing of long-retired saved values (`lastMove`
  in Core.lua, the `bagIcon*` values in SortButton.lua), `Rules.lua`'s fallback for a missing `Text.lua`, and whether
  the per-file load marks and the login check still earn their place (a /reload does load new files on Forever).
- Left by step 3: `Rules.DefaultOrder` (Reset and the first run no longer lay it out; dev/ranking_check.lua and
  the click-through still use it, or its rows, as test data).
- Left by step 2: `Rules.AddRuleAbove` and `Rules.ReplaceRule` (Select Mode's pick, the popup's Add, widening)
  have no callers outside dev/ranking_check.lua; `OpenAllBags` in check_globals' list; dev/sim.lua's full-speed
  `Run(false)` sorts, which stand in for the scramble's path.
- What to look for: duplicated code, code for removed features or settings, special cases a simpler shape would
  make unnecessary, helpers used once.
- Each cut goes past the user first when it changes anything a player sees or a check covers; checks change only
  to follow code that moved, never to make a cut pass.

### 5. Comments and docs

- Comments say what the code does and why; dated conversation notes in the code ("user, 2026-11-28: ...") move into
  NOTES.md or HISTORY.md.
- NOTES.md's "How it works now" rewritten for the new design; the README's developer part read through against the code.
- `Text.lua`'s header still says Sediment.
- The README's player guide is rewritten for the redesign (2026-12-10).

### 6. Merge into main (done 2026-12-10, before 4 and 5)

Both repos, the user's call after days of use. The tag `before-redesign` is the old `main` in each.

## Developer tools (backlog)

- **A runner for the checks** (user, 2026-12-11: backlogged): `dev/run_checks.sh`, about 20 lines, running every
  check and dev/sim.lua on a few seeds, each under hard limits (`timeout`, `ulimit -v`, say 60 s and 1 GB), with one
  pass/fail line each. Why: a deliberately broken Sort.lua, made to see a test fail, looped forever and reached
  10 GB before it was noticed, because it ran by hand with no limits. Until it's built, every check runs with those
  limits. Per-check time budgets inside Lua (`debug.sethook`) were talked over and left out: the checks themselves
  have never hung.

## To confirm in game

### Custom: the test list

**Next session starts here.** Custom (matching, editor, preview, gold and red outlines) is built, checked and committed
(2026-12-10).
The user, 2026-12-10, after days of use: "pretty good". None of the tests below is reported done yet.
Still open: which Custom wins an item two match (step 3 above).

Most likely to show a problem first:

- [ ] **Cold start.** Quit the game fully, relaunch, open the bags at once with a `…well fed…` Custom. Some items'
  "Use:" text loads late, different ones each login. Items should show every buff food in that entry within a
  second or two, and the next sort should place it. A buff food still in another entry after that is a bug.
- [ ] **Text only one copy of an item has.** Tooltips are read by item ID, so these probably match nothing; does the
  user mind? (Reading the bag copy's tooltip would fix it, at more cost.)
  - A random suffix: Name, ends with `of the Monkey`.
  - Tooltip, contains `Soulbound` (the general tooltip says "Binds when picked up").
  - Durability, charges, enchants.
- [ ] **A colon or percent sign.** Tooltip, starts with `Use:`; then something with a `%`. The entry's name is right, and
  it still works after a /reload (both characters are escaped in the saved key).
- [ ] **Boxes on different lines.** Tooltip, starts with `Requires`, ends with `25`: level 25 items. Then starts with
  `Use:`, ends with `Level 25`: items with both lines.
- [ ] **The preview's count.** The gold slots match "N items match."; after Add, exactly those items are in the
  entry. Again just below a Custom that overlaps it: the count falls.
- [ ] **Locked items.** A Custom matching a locked item: red outline inside, gold outside, and a sort leaves it alone.
- [ ] **Ways in and out.** Drop a Custom onto an entry (combines); put one below Free Space; Undo and Redo, and
  History's names; cancel with Escape (the bags and window stay open) and with right-click; a duplicate in other
  capitals greys out Add.
- [ ] **Speed.** Full bags and about five Customs: no hitch on the first open after a /reload, or on looting.

### Everything else

- **Lockbox cursor in the bag view** (user, 2026-12-12; the lockboxes are gone for now, try when one turns up): the
  cursor didn't change over a Strong Iron Lockbox ("Requires Pick Lock") in the bag, though its tooltip showed. To
  tell whether it's us: the same with both Disorder addons off at character select. Ask what was being done (Pick
  Lock cast, a key, or just pointing). Disorder only re-anchors the buttons (BagView.lua); it sets no scripts or
  cursors on them.
- **Lanes stress test:** fast changes while a sort runs, with the bags open; then look in the trace for "gave up on
  swap: stuck". 6 lanes, one per frame, has looked solid in everyday play.
- **Class bags and spare bags** (2037a6c, "hard to test"): arrows in the quiver left alone while hunting, new
  arrows still moved in; a spare quiver never sent to the equipped one; no "only arrows" error.
- **Starting from scratch:** with no saved file, the first open of Ordering lays out the default order and turns
  on the Combined Backpack (the CVar call Blizzard's bag menu makes; never seen in game).
- **Without the debug addon:** no Debug group, no status line, no debug data in the save; Items still shows locked
  items red.
- **Combat and chat** (2026-12-01): the gear turns red in combat and back after; an auto-sort cut short by combat
  finishes afterwards; nothing from Disorder in chat apart from `/dim` in combat.
- **Class bags fill only** (2026-12-01): arrows move into the quiver; Options
  shows the quiver under Class Bags.
- **Options' bag sections** (2026-12-01): Class Bags only with a class bag.

## Player-facing polish (small, no new features)

- **Hold out names** (moot: Hold out removed 2026-12-11). The Held out list says "all Other" for Consumable/Other, a part without its group (seen on
  Waylaid Crate: Earthly Expert Herbs, 2026-11-26), and "all Cloth". Name them like the entries:
  "Consumable/Other", no "all". (The popup had the same; it's gone.) Done 2026-12-04 with the Profession Bags
  section (History's lines too); to drop from this list once seen in game.
- **No "row" in player-facing text** (user, 2026-11-26: "users won't know what a row is"). The popup and the
  Ordering help paragraph that said it are gone (step 2); the README still says "entry" until the game's word is
  decided.
- **Readable help.** The small, dense Ordering paragraph went in step 2, for three short lines in a normal-size font;
  step 3 settles the words. A guided tour (details below) is still an option if that isn't enough.
- **Options > AddOns entry.** Disorder isn't in Blizzard's AddOns settings list, where players look first. An
  entry there that opens the settings window.

## Features (each its own discussion)

- **The Ordering experience:** redesigned (above, `docs/REDESIGN.md`); Hold out removed 2026-12-11.

- **Live updates while the bags are open, a possible option** (user, 2026-12-12: keep as is for now, backlog this).
  Today the view's order is set when the bags open, so loot that arrives meanwhile waits in Free Space. The idea:
  re-lay out after a bag change, but never while the mouse is over the bag or something is on the cursor; once the
  mouse leaves, it tidies. Why not plain live updates: things shifting under the mouse mid-click (selling or using
  the wrong item; user: "movement like that is bad"). Not a combat question: re-anchoring the buttons works in
  combat (the probe). Cost is small (about 1.5 ms a layout, once per BAG_UPDATE_DELAYED). Open: the bag
  rearranging in the corner of the eye while looting may distract, hence an option rather than the default.

- **Category browser** (user, 2026-11-27): add entries for kinds of items you don't carry yet, from a list of every
  group, group/part and flag, without needing the items in the bags; today Ordering only knows what's in the bags
  or already has an entry. Also the nicer way to build an order from scratch. Liked, but a lot of work; with the
  Ordering stored as a list, the browser is a second list next to it.
- **Buff food and Drink flags, and name patterns** (superseded 2026-12-03 by Custom, above; kept for the
  history). Buff food from the tooltip's "well fed", Drink from the use
  spell (details below). Also (user, 2026-11-26): rules matched by name, e.g. name contains "Waylaid" for the
  Waylaid Crates the game files under Consumable/Other. Open: how a pattern rule is made and named in Ordering, and
  where it sits in the cascade (with the flags?).
- **Signalling profession bag changes** (talked over 2026-12-04, parked by the user: may not feel needed later;
  written when Hold out existed, removed 2026-12-11).
  Two cases: a new kind of item starts going into a profession bag (it vanishes from the normal bags, the moment
  you'd hold it out), and an item can't go in (the bag is full, or the game refused it). Ideas: a "new" mark on the
  Profession Bags entry and a glow on the slot, cleared when seen (seen items kept by item ID, everything carried
  at the start counting as seen); a lasting mark and tooltip line for "can't go in" while it lasts; a dot on the
  bag's gear for "can't go in" only, if at all. The user's idea: a gear on the profession bag itself that opens
  the Profession Bags section. Seen in the user's screenshots (2026-12-03): with the Combined Backpack on, the
  reagent bag has a frame of its own beside it (title, close button, 4 wide; the title already cut short), so a
  gear could sit over its portrait, top left. A profession bag (herb, mining...) in a normal bag slot likely shows
  inside the Combined Backpack, where its gear already is: to confirm with one.
- **A filter for Items** (user, 2026-12-03): type "cloth", "silk" or "bind" and Items shows only what matches (names,
  groups, binding). Not right now.
- **Rules export / import.** Copy the rules (the Ordering) as a text string to share or back up;
  paste one to load it. Open: replace or merge on import; rules only, or the Options too. An import would save to
  History first, like Load.
- **Presets for lazy folk.** A few selectable layouts, e.g. "Junk on top", "Junk on bottom", "Junk in the middle".
- **Per-character History.** Instead of profiles: a per-character History, or just a per-character pinned save.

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
