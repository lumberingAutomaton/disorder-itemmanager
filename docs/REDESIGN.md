# Redesign: Ordering by drag and drop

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
