# Disorder: notes

How the addon works now, the rules it's written by, and what we've learned that the code relies on. Read this first.
What's next is TODO.md; what came before (old designs, benchmarks, dropped ideas in full, the version log) is
HISTORY.md, for lookup only. The player's guide is README.md.

## How it works now

**The Ordering** (Rules.lua). The rules are one list, top to bottom the way the bags sort
(`DisorderItemManagerDB.order`): entries, each holding one or more rules (`{ kind, key }`: item, flag, subclass,
class; Quest Items holds the quest flag and the Quest class), and one divider, the Empty Space. An item's place is
the position of the entry that decides it, most specific first: item > flags (Equipment Set > Quest Items > Gray
Quality > BoE Gear, stored as `unboundGear`: equippable, not soulbound) > group/part (subclass) > group (class) >
not ordered yet. Items not ordered yet attach to the Empty Space (PinDefault). Entries above the Empty Space pack
from the top of the bags, entries below it from the bottom, free space stays between. `Resolve` is the fast lookup
the sort uses; `Explain` lists every level for the popup. Item names are remembered (`itemNames`) so an entry never
shows as "item 6218". Rules are account-wide. Start Fresh, and the first time Ordering opens empty (`laidOut`), lay
out `DefaultOrder` and turn on Blizzard's Combined Backpack.

**History** (Rules.lua, History.lua). Saves of the rules (the order and keep-out; no settings) in `orderHistory`,
newest first. Created (Start Fresh) or Snapshot (at logout, before Load and Start Fresh, and a login safety net),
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
  the bags open mid-sort it finishes unpaced. Button and Apply sorts aren't paced.
- Combat stops a sort at once (moving items in combat is blocked); it finishes after combat without a word: an
  auto-sort through auto-sort, any other sort by starting again (`Sort.OnCombatEnd`). The sort button and the gear
  show red in combat and do nothing (SortButton.lua). The same batch four times running stops a sort ("stuck
  repeating").
- The sort never writes to chat (user, 2026-12-01). How each sort ended goes to the trace and to `Sort.Watch`'s
  finish report (`message`).
- Item sounds are muted during a sort (Sound.lua, MuteSoundFile, reference-counted, released 1 s after).
- Never replaces `C_Container.SortBags` (taint). SortButton.lua takes over the bag's sort button left click (a
  second click cancels), adds the gear left of it, and shows the progress sweep.

**Auto-sort** (AutoSort.lua). Always on. A bag change, a quest log change or the end of combat makes a sort
pending; it starts once `AutoSort.Blockers()` is empty: 2 s after login, no sort running, Ordering not open
(edits wait for Apply), no combat, nothing on the cursor, bags closed, no vendor, bank, mail, trade, auction or
guild bank window (IsVisible), not on a battleground's scoreboard (GetBattlefieldWinner), and the bags quiet for
`autoSortDelay` (default 1.1 s; checked every 0.25 s).

**The settings window** (Settings.lua). `/dim`, the gear, or the popup's Settings button; always opens at Ordering.
In combat it doesn't open; only `/dim` says so, in chat, where it was typed.
A section list on the left: Ordering, Options (Timing, then Profession Bags and Class Bags, each shown only when it
has something to show), History. Sections register with
`Settings.AddPage`; another addon adds a group with `Settings.AddGroup` (the debug addon's Debug group). Closes
in combat, with everything else Disorder opens. Where it was dragged is kept (`settingsPos`).
- Ordering (Ordering.lua, Overlays.lua): drag an entry (a press plus 5 px; IsMouseButtonDown polled, not WoW's drag
  start), click to select it (gold outlines on its items, and "Sort X as" choices), x removes it (greyed with Undo
  until Ordering closes). Select Mode is on while Ordering shows: hovering a bag item lights its entry, a click
  adds an entry for it. Orange outlines mark items not ordered yet. Nothing in the bags moves while Ordering is
  open until Apply (`Sort.HoldEdits`).
- The popup (Popup.lua): Alt+right-click a bag item: "Sorted as <entry>", the levels that apply with the winner
  marked, Add on the levels above it, the Hold out of Profession Bags checkboxes, Settings.

**Your Bags** (VirtualBag.lua; on the `redesign` branch, step 1 of the plan). A panel on the right of Ordering: the
normal bags laid out as the order sorts them, from `Sort.Preview()` (the sort's own planner on the current bags,
nothing moves; dev/sim.lua checks it matches what the sort then does). Each group is a tinted run of slots outlined
on its outer edge: a colour per group (stepped around the colour wheel, kept per entry), grey for an entry of a
single item, sand for the Empty Space and what isn't ordered yet. Dragging an item onto the list: entries are 18
tall with 8-pixel gaps; on an entry adds to it, in a gap makes a new entry there; after 0.4 s a menu of zones opens
beside the pointer, one per level that would move the item (more specific than what decides it now, not in the
order yet), and releasing on one adds it (`Rules.CopyOrder` / `SetOrder`). Ordering gives the panel
`Order.TargetAt`, `ShowTarget`, `Changed` and `HoverBagSlot`; its rows tell the panel which entry is hovered
(`VirtualBag.SetHot`). The window is 1190x760 for it.

**Start-up** (Core.lua). Events, `/dim`, the check that every file loaded (`ns.FILES`, `ns.loadedFiles`), and the
one global for the debug addon, `DisorderItemManager` (the namespace).

**Saved** (`DisorderItemManagerDB`): order, orderHistory, orderActiveId, orderPreviousId, nextSaveId, itemNames,
keepOut, fillSpecialBags, autoSortDelay, streamBudgetMs, settingsPos, laidOut. Nothing for debugging: that's the
debug addon's own save.

**The debug addon** lives in its own repo, `../disorder-itemmanager-debug` (see its README). It works through the
hooks above: `ns.SortTrace` (it defines it; Sort.lua and AutoSort.lua call it if present), `Sort.Watch`,
`Sort.testLanes` / `Sort.testOnePerFrame`, `AutoSort.Blockers`, `Settings.AddGroup`. Players never have it.

**Checks** (dev/; README has the list). All must pass after every change; the debug addon's parts run when its
repo is beside this one.

## Writing style

- Every word for one of Disorder's own things, and every button label, lives in Text.lua (`ns.TEXT`), under keys
  named for a role, never the word (SaveInUse = "Active"): a word change is one edit there, and keys aren't renamed
  with it. dev/text_check.lua fails on a key used but not defined, or defined but unused. `L(key)` plain (titles,
  buttons), `N(key)` a noun in a sentence (sand, `c8a96e`, like the chat prefix), `B(key)` a button name in a
  sentence (gold, `ffd100`). README: nouns **bold**, button names `code style`. No quotation marks.
- The nouns: **Disorder**, **Ordering** (the section; its id in code is still "Order"), **Select Mode**,
  **History**, **Pinned**, **Empty Space**, and History's tags Active, Previous, Created, Snapshot. Buttons in
  Title Case (Start Fresh, Select Mode: On, Apply).
- Bags (user, 2026-12-01): **Profession Bags** (the reagent bag counts as one) and **Class Bags** (quiver, ammo
  pouch, soul bag). "Special bags" never appears in player text; the code keeps its names (`special`, `keepOut`).
  Keeping items out is **Hold out**: the popup's heading "Hold out of Profession Bags", the list "Held out",
  History's "1 held out". Never "keep out" or "kept out".
- "Rules" means the whole set (the Ordering plus what's held out), never one entry. The list's items are
  "entries" in the README; "row" stays out of player-facing text (the game's word is still open: TODO.md). A
  History entry is "a save". The game's own names for groups, and a part with its group: "Trade Goods/Cloth".
  "Empty Space", never "gap" or "sink line". "Not set" lowercase in sentences.
- No parentheticals in UI text without asking the user first. dev/parens_check.lua enforces it; the approved
  exceptions are "(removed)" and "(deleted)", named in the check.
- Chat only answers what was typed in chat (`/dim` in combat) or reports a broken install. Anything else shows
  where it happened: the red sort button in combat, the Combined Backpack notice under the Ordering list.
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
- A /reload picks up a file new to the .toc (tested 0.17.1) and a new saved variable (user, 2026-12-01) on Forever:
  no full restart needed. The login check stays as a safety net.

## Decisions in force

Settled; don't re-propose without new information. The reasons are in HISTORY.md unless given here.
- No backward compatibility: old saves (weights, Sediment) are neither read nor converted.
- The partial order for every sort, no setting (below, "Partial order back").
- Auto-sort is always on. Bags open: it finishes at full speed rather than pausing.
- Nothing moves while Ordering is open until Apply.
- Players get 6 lanes, one swap per frame, for every kind of sort; no player setting for it (user, 2026-11-29:
  leave it out for now, keep it on the testing side).
- Class bags are fill only; profession bags are filled, sorted, and items can be held out of them (user,
  2026-12-01).
- The sort says nothing in chat; combat shows on the buttons (user, 2026-12-01).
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
