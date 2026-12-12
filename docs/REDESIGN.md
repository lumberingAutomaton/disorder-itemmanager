# Redesigns

Two here: the next one, an idea still being talked over, and the drag-and-drop redesign of Ordering, merged into
`main` 2026-12-10 (below).

# Next: show the order instead of making it

Talked over with the user, 2026-12-11. Nothing is agreed or built; this is where the talk got to.

## The idea

Stop moving items. Leave the real bags as the game fills them, and show them in the Ordering's order instead: when
the bags open, each slot's button is placed where its item belongs, with the group colours and the gold hover from
Items. In effect the slots are sorted by what they hold, not the items moved between slots. The user: "blizzard
sorting/chaos could reign and our expression of that would be orderly", which fits the name.

The user's picture: a near-perfect copy of Blizzard's bag that replaces it completely, with a little more
sectioning: colour borders round groups, and the hover lighting a group. "I see the currently created virtual bag,
and I wish I could have that view at all times."

## Why

- The addon works well as it is (user: "it's great"). This isn't a fix; it's a simpler shape.
- Sorting is slow, and every swap is a round trip the game has to answer: both slots lock until it does, which is
  where stuck items came from. Some of the slowness is ours on purpose (the quiet wait, Smoothness pacing), all of
  it there to move things politely. With no moves there's nothing to wait for or pace, nothing locks, and the order
  is right the moment the bag opens.
- Profession bags may need no help: as far as we know the game puts new matching items straight into them on loot.
  Not confirmed on Forever (to watch in game). Items already in the normal bags when a profession bag is equipped
  stay put; Blizzard's Clean Up Bags moves them in.

## It's this addon, not a new one

Most of it exists. `Sort.Preview` already gives, for every place in the Items grid, which real slot goes there; the
sort turns that into swaps and Items draws it as copies. Here the same answer places Blizzard's real buttons.
- **Stays:** the rules and Custom, Sort Order and its editing (drag, combine, Undo), History, Text.lua, and Items'
  painting (runs, outlines, gold hover), drawn over the real bag.
- **Could go:** the moving half: Sort.lua's swaps, lanes, AutoSort.lua, Sound.lua, the progress sweep. It could stay
  for a while, switched off, until the view has proved itself.
- **Changes meaning:**
  - The partial order (items under an entry keep their order) was there to save moves. With none, the view uses an
    exact order (below, "The order inside an entry").
  - Hold out: removed (2026-12-11, user: not needed), with the fill switch.
  - The reagent bag has its own window on Forever, beside the Combined Backpack: a small sorted view of its own, or
    left alone (open).

A big redesign, so it gets its own branch when it's built (WORKING.md).

## While the bag is open

The order is worked out when the bag opens; nothing moves until it opens again.
- A slot whose contents change keeps its place and shows the new contents.
- Empty slots sit in the Free Space run, so new loot, landing in one of them, shows up in Free Space by itself (the
  user's "dump them into the empty area until we were able to update").
- A slot emptied by use stays a hole where it was until the next open.
- The real bags never change: with Disorder off, Blizzard's own order.

## What the game does (Forever's UI source)

Read 2026-12-11 from the `forever` branch of the Gethe/wow-ui-source mirror,
`Interface/AddOns/Blizzard_UIPanels_Game/Mainline/ContainerFrame.lua` and `.xml`. Part of the .lua (about the last
30%) was only summarized, not read word for word; marked below.
- Button places are set when a bag opens: `ContainerFrame_GenerateFrame` calls `UpdateItemLayout`, which ends in
  `AnchorUtil.GridLayout`. Reached from `OpenBag_Combined` (and the single-bag open and toggle).
- `BAG_UPDATE` only refreshes what's shown (icons, counts, cooldowns); it never moves a button. `BAG_CONTAINER_UPDATE`
  (a bag changed in a bag slot) closes and reopens the bags, so they're laid out again.
- The Combined Backpack (`ContainerFrameCombinedBags`) already has a display order: `UpdateItemSort` runs
  `table.sort` on the buttons before laying them out (by bag, then slot, descending). Only the screen changes;
  `C_Container.SortBags` is the real sort, from the sort button.
- Its OnShow probably calls `UpdateItemLayout` too: from the summarized part, not confirmed.
- An item button (`ContainerFrameItemButtonTemplate`, an ItemButton with `ContainerFrameItemButtonMixin`) finds its
  slot from its own ID and its bag from `self.bagID or self:GetParent():GetID()`; the bag is set through an
  attribute, which the source says is to keep taint off item clicks. Right-click is
  `C_Container.UseContainerItem(self:GetBagID(), self:GetID(), ...)`. Where the button sits on screen doesn't
  matter to it.
- No secure template on the item button, and no `InCombatLockdown` in the bag code read.

## How bag addons do it

Read 2026-12-11.
- **AdiBags** (github.com/AdiAddons/AdiBags; has a Classic Era .toc): its own window. Buttons are Blizzard's
  `ContainerFrameItemButtonTemplate`, so use, drag, split and link are Blizzard's scripts; one plain frame per bag
  with `SetID(bag)` as the buttons' parent, `SetID(slot)` on each button. 160 buttons made at login ("buttons
  created in combat do not work well"); no combat checks otherwise. It hooks `OpenAllBags`, `ToggleBackpack`,
  `ToggleBag` and the rest and hides Blizzard's bag windows. Sections are filters tried in priority order, the
  first to claim an item wins, drawn as blocks with headers. New items while open go to a Recent Items section and
  nothing else moves; the full layout waits for a filter change, a sort, or a click on that header. The fork the
  user linked (Sattva-108/AdiBags) is the same design backported to 3.3.5.
- **Bagnon** (github.com/Jaliborc/Bagnon, its engine in BagBrother; its .toc lists 16001, Forever's): its own window,
  the same Blizzard button template, buttons made ahead for every slot so none are made in combat. Taint free by
  following the bag keys with `hooksecurefunc` and moving Blizzard's bag windows under a hidden frame rather than
  hiding or replacing them. Shows items in real bag order (no view order); its sort button is Blizzard's real sort.
- Why they build their own window: the bank, other characters' bags, sections with headers, resizable frames, and
  many clients (Classic Era has no Combined Backpack). Disorder needs none of these.

## Two ways to build it

- **A. Rearrange Blizzard's Combined Backpack** (the leaning, 2026-12-11). After Blizzard lays it out on open,
  re-anchor its buttons in our order and draw the outlines over it. Search, money, bag slots, the bag keys, vendor
  and mail behaviour, and other addons' hooks on bag buttons all stay Blizzard's.
- **B. Our own window, the AdiBags way.** Proven on many clients, full control; we'd rebuild the frame around the
  buttons (search, money, bag bar, title) to look like Blizzard's.

A comes first if it holds up; B is the fallback, and most of what A needs carries over.

## Open

- **The probe, before anything else** (built 2026-12-11 on the `managed-slots` branch of both repos, to try in game):
  Debug > Tools > Slot probe hooks the Combined Backpack's `UpdateItemLayout` and lays its buttons out again in
  reverse (the backpack's slot 1 bottom right). Does moving Blizzard's buttons from our code taint anything (blocked
  clicks, errors)? Does anything else lay the bag out besides opening it? Its log is in the debug addon's save,
  `slotProbe`, after a /reload. To try, with the switch on and `/console taintLog 1` for a taint log in `Logs/`:
  - open the bags: reversed; close and open again: still reversed;
  - right-click to use (food, a potion), drag between slots and onto the action bar, shift-click to split, link in
    chat;
  - sell to a vendor and buy back; attach to mail; put in the trade window;
  - loot with the bags open (does a new item show in an empty slot's place?), and loot and use in combat;
  - equip or swap a bag (the bags reopen: still reversed?);
  - anything blocked says so in chat.
  - **First run (2026-12-11, about 11 minutes in Stormwind and Elwynn; the log covers the last time it was switched
    on).** Each open of the bags laid them out twice (the Combined Backpack's OnShow, then
    `ContainerFrame_GenerateFrame`), about 13 opens, and nothing else laid them out in between: not looting, the bank,
    a vendor, mail or combat. No button was found moved, and nothing was blocked or forbidden. The screenshots show
    the reversed bag (the Hearthstone, last in the user's order, at the top left), and with it: the Hearthstone used
    from the bag, an item linked in chat, mail taken and an item attached, the bank, selling and buying back, combat
    with the bags open, and looting with them open; splitting (19 and 17 into 18 and 16, the ones put in empty
    slots) and dragging (a scroll and the Mercenary Blade dropped into empty slots in the middle, then the blade
    sold). Moving a bag to another bag slot: still reversed, with that bag's block of slots in a new place, since
    the probe orders by bag; a sort and a reopen later, tidy again with a new item looted. The log has four layouts at once, twice, about 3 s apart (6948.88 and
    6951.97), where an ordinary open has two, then an ordinary open (6962.11, two). The user first swapped two empty
    bags, then the one meant: two swaps. The game's own re-layout on a bag change (BAG_CONTAINER_UPDATE: close and
    reopen within the frame, so nothing shows; the user saw no close), likely once for each of the two bag slots a
    swap changes. So Disorder has to re-apply its order after every bag change, and the hook catches it. Every one came
    out reversed. No taint log (taintLog wasn't on). Every case on the list has been tried; nothing went
    wrong.
- **The probe's second step** (built 2026-12-11, to try in game): Slot probe in Disorder's order places each slot's
  button where its item goes, the empty slots' buttons in the gaps (a second switch at first, beside the reverse
  mode; since the evening of 2026-12-11 the only mode, the reverse one gone, user: it got in the way); and Pause
  auto-sort (`AutoSort.testPaused`), so a scramble stays scrambled underneath and only the view is sorted.
  The log gives each layout's time and the planner's. To try: pause auto-sort, scramble (Debug > Testing), close the
  window, open the bag: in order at once? Loot with it open (into the Free Space run?), use something up (a hole?),
  reopen; the timings with full bags. Since 2026-12-11 (evening) it uses the exact order below (`Sort.Arrange`), not
  the partial order's `Sort.Preview`.
  - **First try (2026-12-11, 18:40):** scrambled (51 moves; auto-sort held off by the open Disorder window), then
    Slot probe in Disorder's order: the bag showed in the Ordering's order at once (user: "it's instant"), BoE Gear
    at the top, the Hearthstone in the last slot, the real bags still scrambled. Timings (18:48, 76 slots): 1.5 to
    1.7 ms a layout in all, the planner about 1.2 ms of it; the reverse mode 0.3 ms.
  - **Profession bags fill themselves (2026-12-11, 18:48):** with auto-sort paused (no sort in the trace since the
    pause), Linen Cloth x2 looted went straight into the Runecloth Reagent Bag's empty first slot. So the game puts
    new matching loot in a reagent bag; no mover needed for it (the user's call, same day: a stack consolidator for
    merges, no profession bag mover).
- **In the Item Manager** (2026-12-11, user: make it the default on `managed-slots`): BagView.lua does what the
  probe did, always, with no debug addon; Items draws `Sort.Arrange` too. The debug addon keeps a log of the
  layouts.
- **The stack consolidator** (user, 2026-12-11: "yes stack consolidator"): auto-sort, under its usual rules (bags
  closed and quiet for Wait after changes, no combat or busy windows), runs merge-only sorts, paced by Smoothness,
  so Timing is used again. It runs with nothing ordered too; a profession bag's stack is topped up first. The full
  sort stays, behind the debug addon's Full sort switch (`AutoSort.fullSort`), to clean up after a scramble.
- Ordering's window: with the real bag showing the groups, drag items onto Sort Order straight from the real bag
  instead of from Items?
- **The order inside an entry** (decided 2026-12-11, built as `Sort.Arrange` for the probe): exact, no more
  edgewise moves: class, subclass, item ID, then bigger stacks away from Free Space (user: "bigger away from empty
  space"), the partial stack nearest it. Below Free Space it reads from the bottom edge, as a combined entry's rules
  do. Items not ordered yet are ordered the same way. The Items grid still shows `Sort.Preview` (the real sort's
  plan) on this branch.
- The reagent bag's own window: set aside for now (user, 2026-12-11: maybe later).
- Keep the full sort, debug-only, for a while, or remove it.
- Does the game really put new items into profession bags on loot, on Forever?

# Done: Ordering by drag and drop

Agreed with the user, 2026-12-01, and tried in a clickable mockup. Being built on the `redesign` branch; the steps
are in TODO.md (step 1 done, step 2 next). The model underneath (the Ordering as a list of entries, the Empty
Space, the partial order, how an item finds its place) doesn't change; this is the experience on top of it.

## Why

The way it works is good; the experience isn't (user, 2026-12-01). A player has to understand how two windows
interact, the bag and the Ordering section, through Select Mode, outlines, "Sort X as", Apply and a paragraph of
small text. Arranging should feel natural.

## Goal

The whole explanation should be three lines:
- Drag an item from your bag onto the list to add it.
- Drag an item onto an entry in the list to add it to that entry.
- Drag the Empty Space to where you want your free space.

## The window

- **A virtual bag:** what's in your bags, drawn in the Ordering window, laid out like your Combined Backpack (same
  columns, same slot order), profession bags below it. It isn't the real bag: dragging from it can't drop an item
  on the game world (no "destroy this item?"), and it shows the result live: the layout your bags will have.
- **The list:** the Ordering, top to bottom, with the Empty Space among the entries. Entries move by dragging, as
  today.
- **A starter row** of common types, dragged like items: Hearthstone, Quest Items, Consumable/Potions,
  Consumable/Food & Drink, Consumable/Bandages, Consumable, BoE Gear, Weapon, Armor, Trade Goods, Recipe, Gray
  Quality (maybe Equipment Set, Miscellaneous). Good enough to start with; it doesn't have to be perfect.
- **Use the space:** the window grows as needed.
- **The look:** classic WoW where it can be (Blizzard's own textures and frames); custom art is fine where that
  can't carry it (user, 2026-12-01; ForeverLevelingBiS ships its own panels, glows and buttons).

## Dragging

Built differently since (user, 2026-12-02): drag, then choose. While dragging, Sort Order only shows where the item
would land; letting go there opens the menu of choices beside the pointer, even with one, and a click adds it. The
zones below, opening mid-drag after a rest and held open while reached, were the earlier version; NOTES.md has how
it works now.

- **Drop zones.** Drag an item over the list and, where it's over, the spot opens into zones, one per way to add it:
  the item, its flags, its group/part, its group. Where you drop is how it's added. Only levels that would move the
  item are offered: more specific than the one that decides it now, and not in the list already (found in the
  mockup: Tunneler's Boots, BoE, was offered Armor/Cloth, which can't move it while BoE Gear outranks it). Layouts by count, most specific first, row by row:

      1          1 | 2       1          1 | 2        1 | 2          1 | 2 | 3
                             2 | 3      3 | 4        3 | 4 | 5      4 | 5 | 6

  Over the gap between two entries, a zone makes a new entry there; over an entry, a zone adds that level to the
  entry (a combined entry, like Quest Items). Hovering a zone previews it: the virtual bag lights up every item
  that choice would cover.
- **Items with nothing to add don't lift.** When no level would move the item (it has its own entry, say), it
  doesn't drag, and its tooltip says why ("It has its own entry: move that in the list").
- **Zones open after a short rest** (user, 2026-12-01: 0.4 s in game; 1 s, 0.5 s too long, 0.3 s too short). While dragging you only see where the item would
  go, a line between entries or an outline on one; the line fills over the wait. Moving on restarts it, and letting
  go before the zones open adds nothing. Passing over the list shouldn't pop zones open and shift it.
- **In game, the zones are a small vertical menu right beside the pointer** (user, 2026-12-01, like a context
  menu), the first choice level with it, most specific first, kind dimmed on the right; this replaces the 1-to-6
  grid layouts. A panel under the spot covered the next entries and trapped the mouse; pushing the list apart
  would make it jump. Only the menu itself holds the spot, so moving down the list moves on. Started simple: if
  reaching lower choices loses the spot, add an aiming triangle (hold the spot while the pointer heads for the
  menu), and flip the menu left near the screen's right edge.
- **Zones stay open while you reach them.** Zones for an entry open below it; they stay while the pointer is on
  that entry, the zones, or the margin between, or they flip to "new entry" as you approach (found in the mockup).
- **Group colours.** Each entry has a colour, shown on its list entry and as a ring around its items in the virtual
  bag, drawn as a tinted run of slots outlined on its outer edge; items not ordered yet share the Empty Space's sand
  box. An entry for a single item isn't a group: it's grey and takes no colour (user, 2026-12-01), so colours are
  only needed for real groups. Colours step around the colour wheel so none repeat, skip sand, and stay with an
  entry when it moves.
- **Hover shows where it goes.** Hovering any item in the virtual bag lights up its matching entries in the list,
  the one that decides its place marked. This replaces Select Mode's hover and most of the popup.
- **Dragging out removes.** Drag a rule out of the list and it's gone; its items fall back to the next entry that
  matches them, which is "not ordered yet" only if none does.
- **Undo** for the last change in the window. To be tried in the mockup first: it could get complicated.

## The real bags

- Nothing moves while the window is open: no edit sorts, no Apply. Closing the window lets auto-sort do it (quickly
  if the bags are open by then).
- The real bags close when the window opens, to avoid confusion. The player may open them again; nothing moves
  until the window closes.
- Auto-sort is the only sort. Every stuck swap ever traced came from edit and button sorts, never auto-sort.
- The gear covers Blizzard's sort button, in its place. We still own the sort button's click, so nothing runs
  Blizzard's own sort; the same for a "Clean Up Bags" menu entry, if Forever's bag menu has one (to check).

## Locked items

Shown to everyone in the virtual bag (it knows each item's real slot): a red tint and a tooltip, "The game has this
item locked, so it can't move right now." It answers "why didn't this move?" where the player is looking. The
debug addon's red overlay on the real bags isn't needed then.

## Hold out

Its own tab (user, 2026-12-04), laid out and worked like Ordering: Held out on the left, a list of rules with no
order; on the right, a grid of everything the profession bags would take, wherever it is now. Drag an item onto
Held out to hold it out (the menu picks the item or its group/part); drag an entry onto the grid to release it.
Greyed out with no profession bag. Options keeps Timing and the Class Bags line.

## What goes

Select Mode, the outlines over the real bags (colours move to the virtual bag: orange for not ordered yet), the
"Sort X as" column, the Alt+right-click popup, Apply, the sort button takeover's sorting, edit sorts and button
sorts. Most of Ordering.lua, Overlays.lua, Popup.lua and SortButton.lua is rewritten or removed, so simplifying
(step 4) waits for this and starts from the result.

## Tried and dropped: arranging in the bag itself

The mockup's second version had no list: the virtual bag was the editor, each group a coloured run of slots, items
dropped between or onto groups, the Empty Space a run of empty slots holding the unordered items (user,
2026-12-01). Dropped the same day ("too hard to reason about; the grid won't work"): the bag reflows after every
drop, so what you aim at moves; groups wrap across rows, change size with what you carry and vanish when you carry
none; reaching the very top or bottom needed special targets. A list stays put while you edit it. Kept from it: group
colours, and the Empty Space as the place unordered things live.

## Open, for the mockup

- Drop zones: sizes, how they open, how they feel at 5 and 6, gap versus entry.
- Undo: what one step is, how far back.
- The window's size and layout; how many starter types fit.
- First run: does a new player start with just the Empty Space and the starter row, or with today's default order?
