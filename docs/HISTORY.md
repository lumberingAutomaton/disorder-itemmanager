# Disorder: history

How Disorder went from moving items to showing them in order, and what was stripped out on the way. From
2026-12-11, the `managed-slots` branch of both repos. Everything before, when the bags were sorted by moving items, is
PREHISTORY.md. What's being talked over is REDESIGN.md ("Next"); how it works now is NOTES.md.

## Why (2026-12-11)

The sorter worked well (user: "it's great"), but it was slow, and every swap was a round trip the game had to
answer: both slots locked until it did, which is where stuck items came from. Much of the code existed only to move
items politely: the quiet wait, Smoothness pacing, swap lanes, one swap per frame, locked-slot handling, stopping for
combat and battlegrounds, muting the item sounds, the progress sweep. And the game already puts new reagents into a
reagent bag by itself.

The user's idea: stop moving items. Let the game fill the bags however it likes ("blizzard sorting/chaos could reign
and our expression of that would be orderly") and show them in Disorder's order: a near-perfect copy of Blizzard's
bag, like the Items grid, at all times. In effect, sort the bag's slots rather than the items in them. The same
addon, not a new one: `Sort.Preview` already worked out which real slot goes in which place.

How others do it (REDESIGN.md, "How bag addons do it"): AdiBags and Bagnon build their own windows from Blizzard's
item button template. Disorder rearranges Blizzard's own Combined Backpack instead (REDESIGN.md, "Two ways to build
it", A), keeping search, money, the bag bar and other addons' hooks as Blizzard's.

## The probe (2026-12-11, 18:00 to 19:00)

Built in the debug addon (Slot probe, `c84d5a7`) to find out whether re-anchoring Blizzard's buttons from addon code
breaks anything. It hooks `ContainerFrameCombinedBags:UpdateItemLayout` with `hooksecurefunc` and lays the buttons out
again, first reversed, then in Disorder's order.
- Nothing was blocked or forbidden, in or out of combat. Use, drag, split, link, vendor and buyback, mail, bank and
  loot all worked with the buttons moved (the user's screenshots).
- The bag is laid out only on open (twice: OnShow and `ContainerFrame_GenerateFrame`) and on a bag change (the game
  closes and reopens it within the frame). Nothing else moved a button.
- 1.3 to 1.7 ms a layout with 76 slots.
- A slot's address is bag and slot, so moving a bag to another bag slot changes its slots' addresses; the view orders
  by what's in them, so it doesn't care.
- With auto-sort paused, looted Linen Cloth went straight into the reagent bag: no profession-bag mover needed.
- The user, seeing a scrambled bag shown in order: "it's instant".

## Built (2026-12-11)

- **The exact order** (`2240969`): `Sort.Arrange`. The partial order was there to save moves; with none, items under
  an entry sit by class, subclass, item ID, then bigger stacks away from Free Space (user: "bigger away from empty
  space"), mirrored below Free Space. No more edgewise sorting.
- **Hold out removed** (`2240969`, user: "remove the holdout we don't need it"), with the fill switch, the keep-out
  rules and `Bags.FillSpecialBags`. The probe's reverse mode removed too (user: it got in the way).
- **The bag view** (`b7f90a3`): BagView.lua, the probe's layout made the Item Manager's own, always on. Items draws
  `Sort.Arrange` too. Auto-sort off, the probe moved to a log in the debug addon (`f14a409`, BagViewLog.lua) with an
  Auto-sort switch to clean up after a scramble. Pushed to `origin/managed-slots`.
- The first player besides the user tried it and liked it (user, 2026-12-11).
- **The stack consolidator** (user: "yes stack consolidator"): auto-sort now runs merge-only sorts
  (`Sort.Start(true, true)`), under its usual rules, even with nothing ordered. The debug switch became Full sort,
  the old sorting (`91ece99`, debug `7a5c835`).
- **The merger, overhauled** (`3fe9a13`): normal bags only; Options is just "Merge partial stacks", on by default
  (off: nothing moves); Timing gone, the wait and the pacing fixed; the Class Bags line gone. Tried in game: fine
  (user, 2026-12-11).
- **The full sort removed** (user, 2026-12-11: "remove the full sort, but keep the scramble"): the placement
  planner (chains in two rounds, BestBands, the partial order, `Sort.Preview`), moves into profession and class
  bags (`Bags.Fits`, `refused`, `SpecialBags`, `ShouldTransfer`), restacks, the quest-log trigger, the debug Full
  sort switch, and dev/min_swaps.lua with the sim's bench and measuring. The scramble is now a seeded list of swaps
  made in order (`Sort.Scramble(swaps)`, the debug addon's `ScrambleSwaps`), with no planner; dev/sim.lua checks
  every swap lands as worked out and that the view shows the same items in the same places before and after.

## Decided for the overhaul (2026-12-11)

- **The window:** Ordering and Options, plus History (kept, user: "it's useful"). Debug stays a separate addon.
- **Options:** "Merge partial stacks", on by default; nothing else (built). NOTES.md's "auto-sort is always on"
  belonged to the old auto-sort, which was the whole addon (user: "now it does something completely different").
- **Timing goes:** merges are a few moves, so the wait and the pacing become fixed numbers in the code (built).
- **Class bags and trade bags are out, as ideas too** (user: "we should never touch a class bag or trade bag right
  now"): the merger touches the normal bags only, the Class Bags line and the README's Profession Bags section are
  gone (built), and the special-bag code with the full sort (built). The bag view still
  places a profession bag's slots (last), display only.
- **The Items grid goes** (talked over, not agreed in detail): Sort Order and the Types chips, with the real bag open
  beside them and laid out again on every edit; items added by dragging from the real bag; the highlights on the real
  buttons.

## Stripped out so far

Gone from the code: Hold out and keep-out rules, filling profession bags, edgewise placement for the view, the
probe's reverse mode, the Timing settings, the Class Bags line, the full sort and everything only it used (above).
Still in the code: swap lanes and their debug settings (merges and the scramble still use them), the Items grid
(next: the Ordering window around the real bag).
