# Disorder: notes

How the addon works now, the rules it's written by, and what we've learned that the code relies on. Read this first.
What's next is TODO.md; what came before (old designs, benchmarks, dropped ideas in full, the version log) is
HISTORY.md, for lookup only. The player's guide is README.md.

## How it works now

**The Ordering** (Rules.lua). The rules are one list, top to bottom the way the bags sort
(`DisorderItemManagerDB.order`): entries, each holding one or more rules (`{ kind, key }`: item, flag, subclass,
class; Quest Items holds the quest flag and the Quest class), and one divider, the Free Space ("Empty Space" until
2026-12-02). An item's place is the position of the entry that decides it, most specific first: item > flags (Equipment Set > Quest Items > Gray
Quality > BoE Gear, stored as `unboundGear`: equippable, not soulbound) > group/part (subclass) > group (class) >
not ordered yet. Items not ordered yet attach to the Free Space (PinDefault). Entries above the Free Space pack
from the top of the bags, entries below it from the bottom, free space stays between. `Resolve` is the fast lookup
the sort uses; `Explain` lists every level, for Items (its tooltip and drop menu). Item names are
remembered (`itemNames`) so an entry never shows as "item 6218". Rules are account-wide. Reset ("Start Fresh"
until 2026-12-02) saves the rules to History and clears them down to just Free Space; it and the first open of
Ordering ever (`laidOut`) turn on Blizzard's Combined Backpack, with a notice beside Reset. A new player starts with
just Free Space and builds the list from Items (user, 2026-12-02; until then both laid out `DefaultOrder`, now
unused).

**Custom rules** (Custom.lua, 2026-12-04). A rule kind
"custom" whose key is the boxes and ticks as text: `<where>:<starts>:<contains>:<ends>`, where `n`, `t` or `nt`
(name, tooltip, either), `%` and `:` in the text written `%25` and `%3A` ("t::well fed:"). Named from the boxes:
"Heavy…Leather", "…Potion", "…well fed…". Matching is case-insensitive plain text; the name is one line, the
tooltip every line under it, each cleaned (colour, texture, atlas and grammar codes out, trimmed); a Custom matches
when every box filled in matches some line of those looked in, not necessarily the same one (user, 2026-12-04). It ranks just under single items: Resolve and Explain try the Customs in the
order, top entry first (`index.customs`), before the flags. Tooltips come from `C_TooltipInfo.GetItemByID`, read
the first time a Custom asks about an item, kept in memory for the session; each Custom's answer per item is
remembered. An item the game hasn't loaded matches nothing and is asked for (ITEM_DATA_LOAD_RESULT; a failed load
isn't asked again); an item whose use spell's text isn't cached is read without its "Use:" line and the spell is
asked for (SPELL_DATA_LOAD_RESULT). Either arriving forgets that item's answers and redraws Items once, on the next
frame (`Custom.OnArrived`); nothing sorts for it, the next sort uses the new answer. With no Custom in the order,
no tooltip is read.
- **The Custom editor** (VirtualBag.lua, 2026-12-04): the **Custom** chip, last in Types and always shown, drags like
  a type; let go on Sort Order (between entries or onto one) it opens the editor beside the pointer instead of the
  menu, the landing spot kept shown: Look in Name (ticked) and Tooltip, then Starts with, Contains, Ends with (Tab
  moves between them, 50 letters each). Every keystroke and tick lights in Items, and counts, the items it
  would sort if added where it was dropped: tried on the order with it added (`WithAdded`, `Rules.TryOrder`, no
  Undo step), so an item with its own entry or taken by a higher Custom isn't lit (user, 2026-12-04: counting those
  was misleading). `previewKey`, `MarkMatches`, kept through redraws; Add is greyed with no box or no tick filled
  in, or when the order has a Custom with the same key, case ignored. Add or Enter adds it as a type is added
  (`Add`: a new entry, or into the entry); Escape, right-click on it, or a click outside (the menu's catcher)
  cancel, and Escape stops there. Closing the window closes it (`CloseMenu`).

**History** (Rules.lua, History.lua). Saves of the rules (the order and keep-out; no settings) in `orderHistory`,
newest first. Created (Reset) or Snapshot (at logout, before Load and Reset, and a login safety net),
only when no save already holds the rules in use. One pinned save; the newest 20 others kept; x marks a save
deleted until the window closes. Active and Previous by save id (`orderActiveId`, `orderPreviousId`).

**The bags** (Bags.lua). Zones: the normal bags in on-screen order (backpack slot 1 top-left), then each special
bag on its own: a reagent bag (container subclass 11, kind "reagent") takes crafting reagents, a profession bag
(kind "family") takes items whose family matches its own, wherever it sits. Both are filled, sorted inside, and
honour Hold out of Profession Bags (`keepOut`: items and subclasses) and the fill switch (`fillSpecialBags`). Class
bags (quiver, ammo pouch, soul bag: family bits 1, 2, 4; kind "class") are fill only: what fits is moved in
regardless of the switch and keep-out, and nothing inside is sorted or moved out. A bag or quiver item has no
family, so it never goes into a special bag. Moves a special bag refused are remembered for the session
(`Bags.refused`). An item's identity (`sig`) is link + bound + equipment sets.
Blizzard's per-bag "Ignore cleanup" is ignored on purpose.

**The sort** (Sort.lua). Rounds, one phase per round: merge partial stacks, move kept-out items out of special
bags, move items into special bags, place, restack (a partial stack last in its group). Placement is planned per
zone, toward the partial order (Compare: by place; within an entry items keep their order, identical stacks
together, and a shifted entry moves whole groups end to end instead of sliding, BestBands); every rearrangement is
chains, and any chain is done in two rounds of disjoint swaps (reverse it, then reverse all but its first slot).
Class bags are skipped by merge, restack and placement. Every round re-reads the bags and checks them against the
plan; a mismatch re-plans.
- Swaps in flight: each swap records what its two slots should hold (Fly) and is done once they do and are
  unlocked (Land). Up to `Sort.Lanes()` swaps wait for the game at once (players: 6 for every kind of sort), sent
  at most one per frame. After LAND_WAIT (2 s) a swap is given up as stuck (still locked), ignored (unchanged: the
  game never did it) or unmatched. Locked slots, and the slots of an ignored swap, are left out of the plan and
  sorted around, without a word.
- Pacing: auto-sort streams its swaps under a per-frame budget (`streamBudgetMs`, Smoothness, default 0.3 ms); if
  the bags open mid-sort it finishes unpaced ("hurry"). The debug addon's scramble, the one sort that isn't an
  auto-sort, runs unpaced with hurry's lanes.
- Combat stops a sort at once (moving items in combat is blocked); auto-sort finishes it after combat without a
  word. The gear shows red in combat and does nothing (SortButton.lua). The same batch four times running stops a
  sort ("stuck repeating").
- The sort never writes to chat (user, 2026-12-01). How each sort ended goes to the trace and to `Sort.Watch`'s
  finish report (`message`).
- Item sounds are muted during a sort (Sound.lua, MuteSoundFile, reference-counted, released 1 s after).
- Never replaces `C_Container.SortBags` (taint). There's no sort button (redesign step 2): SortButton.lua puts the
  gear over the bag's sort button, with that button's art hidden and its own click opening the window too, and
  shows the progress sweep on the gear and the backpack button. The bag menu's Clean Up Bags is left alone (user,
  2026-12-02): Blizzard's sort runs, and auto-sort puts the order back once the bags close.

**Auto-sort** (AutoSort.lua). Always on, and the only sort. A bag change, a quest log change or the end of
combat makes a sort pending; it starts once `AutoSort.Blockers()` is empty: 2 s after login, something ordered
(no entries, no sorting: user, 2026-12-02), no sort running, the Disorder window closed, no combat, nothing on the cursor, bags closed, no vendor, bank, mail, trade, auction or
guild bank window (IsVisible), not on a battleground's scoreboard (GetBattlefieldWinner), and the bags quiet for
`autoSortDelay` (default 1.1 s; checked every 0.25 s).
- The window (user, 2026-12-02): a sort running when it opens carries on, out of sight (opening it closes the
  bags; Items shows the result anyway). Closing it makes a sort pending, even while one is still running (that
  one planned with the old rules). With the bags closed and no bag change while the window was open, the quiet
  wait is skipped; otherwise the normal rules: the bags closed, and quiet for `autoSortDelay` since the last change.

**The settings window** (Settings.lua). `/dim` or the gear; always opens at Ordering. Opening it closes the real
bags; the player may open them again, and nothing new sorts until it closes (AutoSort.lua).
In combat it doesn't open; only `/dim` says so, in chat, where it was typed.
A section list on the left: Ordering, Profession Bags, Options (Timing, then Class Bags, shown only with one),
History. A section can be greyed out in the list (`enabled` in its AddPage; it can't be picked then). Sections
register with `Settings.AddPage`; another addon adds a group with `Settings.AddGroup` (the debug addon's Debug group). Closes
in combat. Where it was dragged is kept (`settingsPos`), else it opens in the middle of the screen.
- Ordering (Ordering.lua): two boxes of the same kind (`Settings.UI.Box`, user 2026-12-02): **Sort Order** on the
  left, 380 wide, its short help and the list; **Items** on the right, taking the rest of the width to grow into.
  Both run the page's full height. Each has three lines of help in the same pattern. Reset is in the header row,
  top right, level with the section title; Undo and Redo sit left of it, and the one-off notice (Combined Backpack turned on) left of those. Drag an entry (a press
  plus 5 px; IsMouseButtonDown polled, not WoW's drag start); let go on another entry, the two combine
  after the menu (user, 2026-12-03: as a type onto an entry): the entry is lit while held there, the menu's one choice
  is the dragged entry, and choosing moves its rules in, one step for Undo (`VirtualBag.OfferCombine`, Add's `moves`).
  Between entries it moves, now only in the gaps, as items land; Free Space still moves to the nearest gap from
  anywhere, having nothing to combine; on itself nothing happens. Right-click a
  combined entry for its menu (the drop menu, headed by the entry's name, the entry lit): Split gives each rule an
  entry of its own in its place, in the order they were added, one step for Undo (user, 2026-12-03).
  Inside a combined entry the rules keep their order in the bags too (user, 2026-12-03): the first rule's items sit
  nearest the edge that side fills from, the top above Free Space, the bottom below it, so a combined entry sorts as
  its rules would one after another, and moving it across Free Space mirrors it. `Rules` Index gives each rule a
  sub-place (0.001 steps) inside its entry's place. The planner's group rotations (stableFill2) still run inside each
  rule's run, not across a combined entry's rules. Measured with dev/sim.lua bench, 20 seeds: about 1-9% more moves
  per everyday event (loot + use 3.04 -> 3.23 on the fixture order, 3.01 -> 3.07 on the user's), up to 22% on a
  weight edit with the user's order (2.78 -> 3.40). A single entry
  has no right-click menu yet; Custom's Edit will join it. Let go over Items, it's removed at once
  (user, 2026-12-03: dragging in adds, dragging out removes): Items lights up while it's held there (a gold border and
  wash, `VirtualBag.ShowRemoveTarget`), the line goes, and Free Space can't be taken out. Let go anywhere else off the
  list and nothing happens. No x on entries any more.
- **Undo and Redo** (user, 2026-12-03), in the header left of Reset, for everything in the window: the order and
  what's held out (Reset and History's Load included). `Rules.UndoStart` when the window opens, `UndoStop` when it
  closes; every change between (Rules' `Changed`, `Bags.SetKeepOut`) puts the rules from before it on the Undo stack,
  compared by VersionKey, so a no-op isn't a step. A new change clears Redo; both grey out when empty; up to 200
  steps. A step is one write, so a removed combined entry comes back whole. Undoing back to no entries means nothing
  sorts and Items shows the bags as they are. The greyed rows with their own Undo are gone, Options' Held out rows'
  too (the list moved to Profession Bags, which has Undo and Redo in its header). History's own x with Undo is about
  History entries, not rules.
  Entries take no clicks. Gone in step 2: Select Mode, the outlines on the real bags, selecting an entry and its
  "Sort X as" choices, Apply, the Alt+right-click popup (Overlays.lua, Popup.lua).
- **Profession Bags** (HoldOut.lua, user 2026-12-04): Hold out, worked like Ordering. **Held out** on the left
  (`Settings.UI.Box`, 380 wide): one entry per rule, in no order (groups/parts first, then items, by name), named
  as entries are ("Trade Goods/Cloth", no "all": `UI.KeepOutLabel`). **Items** on the right: every item a
  profession bag you have would take (`Bags.Fits` against each reagent or profession bag; class bags take no part),
  wherever it is, from the top left; held-out items first, in their entries' order, coloured by entry (grey for an
  item), the rest sand; within a run by name. It doesn't show where items end up, so `Sort.Preview` is untouched.
  Dragging an item onto Held out lights the box (`UI.LightBox`, shared with Items' remove target) and opens the
  same menu as Ordering (`VirtualBag.ShowChoices`), headed "Hold out:", offering what would change something: the
  item unless its group/part holds it out already, and its group/part; an item with neither doesn't drag. Dragging
  an entry onto Items lets it go; anywhere else, nothing. Hovering an entry lights its run in gold; hovering an item
  lights its entry. Locked items are red here too. The header: Fill Profession Bags (was in Options; tooltip
  explains off), Undo, Redo. Greyed out in the section list with no reagent or profession bag and nothing held
  out (user); with something held out it opens, so it can be let go. Slots, painting, the drag ghost and the menu
  are VirtualBag's (`NewSlot`, `Paint`, `GhostShow`/`GhostMove`/`GhostHide`, `ShowChoices`).

**Items** (VirtualBag.lua; "Your Bags" until 2026-12-02: it read as the real bags). Ordering's right box: the
normal bags laid out as the order sorts them, from `Sort.Preview()` (the sort's own planner on the current bags,
nothing moves; dev/sim.lua checks it matches what the sort then does); with nothing ordered yet, nothing sorts, so
it's the bags as they are, gaps included. Each group is a tinted run of slots outlined
on its outer edge: a colour per group (stepped around the colour wheel, kept per entry), grey for an entry of a
single item, sand for the Free Space and what isn't ordered yet; every run, sand included, has the same outline just outside
its slots, with a pixel between it and the next run (user, 2026-12-03; the sand run was held inside its slots). Dragging an item onto
the list (user, 2026-12-02: drag, then choose): entries are 18 tall with 8-pixel gaps; on an entry adds to it, in a
gap makes a new entry there. While dragging, Sort Order shows where it would land (`Order.ShowTarget`: a faint line
and band in a gap, or the entry lit), at once. Letting go there keeps it shown and opens a menu beside the pointer,
one choice per level that would move the item (more specific than what decides it now, not in the order yet), even
when there's only one: the last chance to back out. A click on a choice adds it (`Rules.CopyOrder` / `SetOrder`); a
click anywhere else (a screen-wide catcher under the menu), right-click, or Escape cancels. The menu takes Escape
itself (`SetPropagateKeyboardInput(false)`), so WoW's Escape doesn't close the Disorder window too. Letting go off
the list does nothing. This replaced menus ("zones") that opened mid-drag after a 0.4 s rest. Ordering gives the panel
`Order.TargetAt`, `ShowTarget`, `Changed` and `HoverBagSlot`; its rows tell the panel which entry is hovered
(`VirtualBag.SetHot`). The window is 1190x760 for it.
- **Locked items** (user, 2026-12-03, for everyone): an item the game has locked (in use, being moved, held by a trade
  or the mail) is red in Items, and its tooltip says "Locked right now: it moves once the game lets go of it."
  Seen working at a vendor (2026-12-04); the red softened then, 0.85/0.3/0.3 at 0.3 (user: "GREAT, but super red"),
  with a red outline just inside the slot's edge (`lockRing`).
- **Lit slots** (user, 2026-12-04): a hovered entry's items, in Items and in Profession Bags, and the Custom editor's
  preview get a see-through gold over the slot (`mark`, 1/0.82/0 at 0.35); the brighter tint they had was too hard to
  see. Its outline goes gold too (user, 2026-12-04): a hovered entry's run outline, and for the preview's scattered
  matches a gold outline round each slot, where a run's outline sits (`markRing`). A locked item that's lit shows
  both, the red just inside the slot, the gold just outside.
  ITEM_LOCK_CHANGED redraws Items on the next frame while it shows. Replaces the debug addon's red overlay on the real
  bags (removed from Debug.lua). Items shows where it will go; the sort leaves it where it is until it unlocks.
- **The Items grid matches the Combined Backpack** (user, 2026-12-03): 37-pixel slots 5 apart, 10 across, filled
  from the bottom right, so the last row is full and the short row is at the top, against the right. Icons fill
  the slot and counts use NumberFontNormal at the bottom right, as the real buttons. A group's tint reaches 3 px into
  the gap toward its own group (half the gap and a pixel, so a run reads as one) and 2 px toward another, where its
  outline sits just outside the icons: two groups' outlines in one gap keep a pixel between them. At a run's inner corner both pieces run on across the
  gap to meet (coloured runs as well as the Empty Space's). An empty slot shows its
  bag's icon as the real bag draws it (user, 2026-12-03, read with a /run over a real empty slot: its ARTWORK texture
  is the bag's icon, desaturated, vertex colour 0.647/0.580/0.498 at 0.498 alpha, texture alpha 0.498). `Bags.Icon` gives it (the backpack's from its button), and
  `Sort.Preview` returns the main slots third, for which bag each place is in. No icon: the old empty-slot art.
- **Types**, under the grid (user, 2026-12-02): text chips, one per common kind of item (`TYPES` in VirtualBag.lua:
  Hearthstone, Quest Items, Potions, Food & Drink, Bandages, Consumable, BoE Gear, Equipment Set, Weapon, Armor,
  Trade Goods, Recipe, Miscellaneous, Gray Quality), named like the entry each would make, drawn like a Sort Order
  entry, flowing and wrapping across the box; each hides once its first rule has an entry. The Custom chip comes last
  and never hides, so the heading always shows. Each chip looks like an item slot, with grip dots at its left (user, 2026-12-02: the
  plain chips looked like buttons, not draggable): black, a light rounded border (the tooltip edge), and hover only
  brightens the border. Tried and dropped the same day: the move cursor (looked like a compass), the bright
  quest-title hover glow, and a raised brown tile. A chip drags like an item, but dropped between entries it goes straight in, no menu
  (user, 2026-12-02: one choice needs no asking); dropped onto an entry, combining, the menu still opens with its one
  choice, itself. It adds the rules its entry holds
  (Quest Items: the quest flag and the Quest group) except any the order already has, so no rule ends up in two
  entries. Tooltips: "Drag onto Sort Order to give it a place." Tried and dropped the same day: icons for the types
  (they couldn't say what they were), and a strip of the items not ordered yet (it looked like the bag twice; the
  grid stays the place to drag from, ordered items included).

**Start-up** (Core.lua). Events, `/dim`, the check that every file loaded (`ns.FILES`, `ns.loadedFiles`), and the
one global for the debug addon, `DisorderItemManager` (the namespace).

**Saved** (`DisorderItemManagerDB`): order, orderHistory, orderActiveId, orderPreviousId, nextSaveId, itemNames,
keepOut, fillSpecialBags, autoSortDelay, streamBudgetMs, settingsPos, laidOut. Nothing for debugging: that's the
debug addon's own save.

**The debug addon** lives in its own repo, `../disorder-itemmanager-debug` (see its README). It works through the
hooks above: `ns.SortTrace` (it defines it; Sort.lua and AutoSort.lua call it if present), `Sort.Watch`,
`Sort.testLanes` / `Sort.testOnePerFrame`, `AutoSort.testPaused` (Pause auto-sort, for the Slot probe on
`managed-slots`), `AutoSort.Blockers`, `Settings.AddGroup`. Players never have it.

**Checks** (dev/; README has the list). All must pass after every change; the debug addon's parts run when its
repo is beside this one.

## Writing style

- Every word for one of Disorder's own things, and every button label, lives in Text.lua (`ns.TEXT`), under keys
  named for a role, never the word (SaveInUse = "Active"): a word change is one edit there, and keys aren't renamed
  with it. dev/text_check.lua fails on a key used but not defined, or defined but unused. `L(key)` plain (titles,
  buttons), `N(key)` a noun in a sentence (sand, `c8a96e`, like the chat prefix), `B(key)` a button name in a
  sentence (gold, `ffd100`). README: nouns **bold**, button names `code style`. No quotation marks.
- The nouns: **Disorder**, **Ordering** (the section; its id in code is still "Order"), its boxes
  **Sort Order** and **Items**, Items' **Types**,
  **History**, **Pinned**, **Free Space**, and History's tags Active, Previous, Created, Snapshot. Buttons in
  Title Case (Reset, Load, Pin).
- Bags (user, 2026-12-01): **Profession Bags** (the reagent bag counts as one) and **Class Bags** (quiver, ammo
  pouch, soul bag). "Special bags" never appears in player text; the code keeps its names (`special`, `keepOut`).
  Keeping items out is **Hold out**: the list "Held out", History's "1 held out". Never "keep out" or "kept out".
- "Rules" means the whole set (the Ordering plus what's held out), never one entry. The list's items are
  "entries" in the README; "row" stays out of player-facing text (the game's word is still open: TODO.md). A
  History entry is "a save". The game's own names for groups, and a part with its group: "Trade Goods/Cloth".
  "Free Space", never "gap", "sink line" or the old "Empty Space". "Not set" lowercase in sentences.
- No parentheticals in UI text without asking the user first. dev/parens_check.lua enforces it; the approved
  exceptions are "(removed)" and "(deleted)", named in the check.
- Chat only answers what was typed in chat (`/dim` in combat) or reports a broken install. Anything else shows
  where it happened: the red gear in combat, the Combined Backpack notice beside Reset.
- Don't add features that advise players what to do with their items.

## What the game does (WoW: Forever)

Facts the code relies on, each found in game.
- Moving items is blocked in combat (ADDON_ACTION_BLOCKED): every swap checks InCombatLockdown first.
- A swap locks both slots until the game answers. Several swaps waiting at once can get one lost: its items stay
  locked ("stuck") until you switch to another character and back, or restart; /reload and relogging don't free
  them. Hence lanes, one swap per frame, and sorting around locked slots.
- At the end of a battleground the game ignores item moves (nothing locks, nothing moves, no answer) until you
  leave. GetBattlefieldWinner exists on Forever and is set on the scoreboard.
- The game may ignore moves of ammo while it's being shot.
- GetItemFamily gives a bag or quiver the family of what it holds (a quiver: arrows).
- A special bag's type comes from the bag item (container subclass 11 = reagent bag) or its family
  (GetContainerNumFreeSlots); on Forever the reagent bag slot can hold a profession bag. Crafting reagent:
  `C_Item.GetItemInfo`'s 17th return.
- Dropping a full stack onto a partial one tops it up and leaves the rest behind (restack relies on it).
- IsShown can be true for a tab inside a closed window (SendMailFrame); use IsVisible.
- Combined Backpack: slot 1 of the backpack is top-left, the last bag's last slot bottom-right.
- Classification: the Hearthstone is Miscellaneous > Junk (so Junk isn't trash; gray quality is); profession tools
  file under Weapon (Blacksmith Hammer, Fishing Pole, Rock Chipper); some gray items are bound and worth keeping.
- MuteSoundFile works on Forever for the item pick-up and put-down sounds.
- Looted items that a reagent bag takes go straight into it (seen 2026-12-11 with auto-sort paused: Linen Cloth into
  the reagent bag's empty slot). Not seen yet: whether items already in the normal bags ever move in by themselves.
- Tooltips by item ID (the probe, 2026-12-04): Forever has `C_TooltipInfo.GetItemByID`, about 0.06 ms an item, with
  only the game's lines (a hidden tooltip also carries other addons' lines, Sell Price and the like). Its lines end
  with a blank one and can hold grammar codes (`1 |4Sec:Sec;`). A use spell's text can load later than its item, a
  different few items each login: the "Use:" line is missing, `C_Spell.IsSpellDataCached` is false, and
  `C_Spell.RequestLoadSpellData` brings SPELL_DATA_LOAD_RESULT about 13 ms later. Wording: "Must remain seated
  while eating.", "... while drinking.", "you will become well fed"; alcohol says "A typical alcoholic beverage.".
- A /reload picks up a file new to the .toc (tested 0.17.1) and a new saved variable (user, 2026-12-01) on Forever:
  no full restart needed. The login check stays as a safety net.

## Decisions in force

Settled; don't re-propose without new information. The reasons are in HISTORY.md unless given here.
- No backward compatibility: old saves (weights, Sediment) are neither read nor converted.
- The partial order for every sort, no setting (below, "Partial order back").
- Auto-sort is always on. Bags open: it finishes at full speed rather than pausing.
- Auto-sort is the only sort: no sort button, no edit sorts, no Apply (redesign step 2; every stuck swap ever traced
  came from edit and button sorts). Nothing new sorts while the window is open, and nothing sorts with nothing
  ordered (user, 2026-12-02).
- Players get 6 lanes, one swap per frame, for both kinds of auto-sort; no player setting for it (user, 2026-11-29:
  leave it out for now, keep it on the testing side).
- Class bags are fill only; profession bags are filled, sorted, and items can be held out of them (user,
  2026-12-01).
- The sort says nothing in chat; combat shows on the gear (user, 2026-12-01).
- Players never get debug code: it's a separate addon in a separate repo.
- Considered and dropped (details in HISTORY.md, "Decided, built or dropped" and the benchmarks): a profession
  tools flag, a reverse layout, profiles, a movable "Not set" entry, category row breaks, a better target-choice
  planner (~10% fewer swaps, not noticeable), exact swap matching (2.3%), splitting pick-up and put-down across
  frames, a throttle on swaps per time window (no throttle fit the trace), grouping items not ordered yet by type.

## Recent findings

### Arrows in the quiver, and the combat message (2026-11-29)

- **Seen** (an evening of play, Stockade included): about half of all moves were arrow top-ups inside the quiver
  (170 of 350). Every shot changes the bags, so auto-sort woke after each pull to merge or restack arrows. Three of
  those merges were ignored by the game while the arrows were being shot, and once a stack stayed locked for a
  moment. The worst frames (58-66 ms) came from loot sorts of 10-17 moves, not from the arrows.
- **Built** (user, 2026-11-29: "we shouldn't sort class bags, but can sort profession bags"): class bags (quiver,
  ammo pouch, soul bag) are left alone inside (no merges, restacks or placement; new ammo and shards still move in).
  Bags.Describe marks them (classBag: family bits 1, 2 and 4), Sort.lua skips them; profession bags are sorted as
  before. dev/sim.lua tests a quiver and a soul bag left alone (the old code merges the quiver's Razor Arrows) and a
  profession bag still sorted.
- **Combat:** an auto-sort stopped by combat no longer prints "auto-sort paused for combat"; it finishes by itself
  afterwards. The trace still says so. The sort button's combat message stays (the player has to press again).

### A spare quiver sent to the equipped one (2026-11-29)

- **Seen:** the game's "only arrows" error, over and over. The trace: auto-sort tried to move a spare Quiver of the
  Night Watch from the backpack into the equipped quiver (bag 4); the game refused, the swap came back ignored, and
  every later sort tried again.
- **Why:** GetItemFamily gives a bag or quiver the family of what it holds, so a spare quiver looked like arrows.
- **Fixed:** an item whose equip slot is INVTYPE_BAG or INVTYPE_QUIVER has no family (Bags.lua), so it never goes in
  a special bag. And any move into a special bag the game ignores is refused for the session (Bags.refused), as a
  refusal that leaves the item on the cursor already was. Top-ups of a stack already in that bag aren't refused.
  dev/sim.lua tests both.

### Swaps ignored at the end of a battleground (2026-11-29)

- **Seen:** "stopped: stuck repeating place" twice, both times a swap with a Darkspear Islands Mark of Honor that
  had just landed in an empty slot (user: the end of a battleground). The trace: one swap waiting (so not the
  lanes), no bag update, both slots free and still holding what they held: the game never carried it out. The
  same swap went through five minutes later. Sent again three times, it was refused three times, and the repeat
  check stopped the sort.
- **Built:** auto-sort waits while a battleground has ended (GetBattlefieldWinner gives the winner), and an
  auto-sort running when it ends stops quietly and finishes after you leave. Any swap the game ignores (both slots
  free and unchanged after LAND_WAIT) leaves its two slots where they are for the rest of that sort, without a
  word; the next sort tries them again. The trace says "gave up on swap: ignored" and "auto-sort waiting: the
  battleground is over". dev/sim.lua tests both (the old code fails its ignored-swap test with "stuck repeating").
- **Verified in game (2026-11-29):** GetBattlefieldWinner exists in Forever and gives the winner on the
  scoreboard: the trace showed the wait at a battleground's end, auto-sort ran normally about 23 s later after
  leaving, and no swap was ignored (the safety net wasn't needed).

### Swap lanes testing (2026-11-28)

Debug > Tools' swap lanes (how many of our swaps wait for the game at once, per kind of sort) and the trace
report (dev/trace_report.lua, now in the debug repo), testing how far past one swap at a time the game goes. The
outcome: Apply (below), then 6 lanes, one per frame, for players (Decisions in force).
- **A stuck item clears by switching characters.** Logging out and back in on the same character doesn't free
  it, nor does /reload; switching to another character and back does, as does restarting the game (user).
- **A stuck swap is one the game never carried out.** The trace's new give-up line (in game 2026-11-28, 4 lanes,
  an Ordering edit): both slots still held their original items, both locked, and no answer came.
- **The stuck ones went out in bunches.** At 4 lanes (edit sorts, no one per frame), round 4 sent 4 swaps in one
  frame; the 1st and 2nd landed, the 3rd and 4th stuck. At 6 lanes, one stuck swap was the 4th of 4 sent in one
  frame, the other was sent alone right after a bunch landed. Earlier rounds of 4 in one frame often all landed.
- **So far:** 1 lane, about 370 swaps, nothing stuck. 4 lanes: auto-sorts (paced by Smoothness), about 1,100
  swaps, nothing stuck (6 give-ups, all slots free afterwards); edits, 2 stuck in the first long session. 6
  lanes: about 280 swaps, 2 stuck.
- **Frame cost of bunches:** 6 swaps sent in one frame made 95 ms frames (normally 7 ms) and a 50-59% frame rate
  drop in the worst second; 4 in one frame, 75-113 ms frames.
- **One per frame didn't stop it.** 6 lanes, one per frame: 6 swaps went out within 80 ms, the first 2 landed,
  then the game answered nothing for 1.8 s and 6 swaps stuck at once (12 slots); after the give-up the next swap
  landed in 216 ms, and one more stuck in the next round (14 slots in all). The lanes cap what waits at once, not
  what can stick over a whole sort: a given-up swap frees its lane.
- **No throttle fits the trace** (user's idea: N swaps per X ms, per second, per 10 s, per minute). Checked
  against 2,095 swaps, 10 stuck: landed swaps often had more sent before them than stuck ones in every window
  (0.25 s to 2 min); no token bucket (2-120 swaps, refill 0.5-30/s) separates them (the best catching half the
  stuck ones also calls 64 landed swaps lost). Caveats: the trace sees only our swaps (looting, using items or
  other addons might count too), and 10 stuck swaps from 4 incidents is a small sample. What fits best: several
  of our swaps waiting at once (never at 1 lane, never in Smoothness-paced auto-sorts), and luck.
- **Every stuck swap so far came from an Ordering edit sort** (user, 2026-11-28: "this just doesn't happen on auto
  or button push"). Auto-sorts: about 1,100 swaps at 4 lanes, none stuck; button sorts: about 130 at 4-6 lanes,
  some faster than any edit sort (24 swaps a second), none stuck. Hence Apply (built 2026-11-28): nothing moves
  while Ordering is being edited.

### Partial order back, for every sort (2026-11-28)

The user's call: 0.20 picked the exact order for every sort, for simplicity; the partial order (auto-sort's in
0.9-0.19) is now the order for every sort instead, still with no setting. Why: moves aren't free (stuck swaps
came from sorts making many moves at once), and the exact order's cost showed in game: crafting bandages, one
new bandage stack and one used-up cloth stack cost 17 moves in 5 rounds and 5 seconds, every item between each
change and the Empty Space sliding over one slot. dev/sim.lua bench on the user's bags, moves per event, exact vs
partial: loot + use 9.6 vs 3.05, set swap 9.1 vs 1.5, loot 3 19.7 vs 5.7, use 3 20.2 vs 8.3. The cost: items
under one entry no longer have a fixed spot (an item gets one by having its own entry), and items not ordered
yet keep their order instead of sorting by type, so Start Fresh now lays out the basic groups (Hearthstone,
Potions, Bandages, Consumable, Quest Items, BoE Gear; the Empty Space; Weapon, Armor, Recipe, Trade Goods, Gray
Quality). Discussed and not built: keeping items not ordered yet grouped by type. The sort button after an
auto-sort has nothing to do (same order; dev/sim.lua checks it after 30 loot-and-use events).
