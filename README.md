# Disorder - Item Manager

A bag sort for World of Warcraft: Forever that keeps your bags in your own order, by itself. You list the
kinds of items you carry from top to bottom, and put the **Free Space** where new loot should land. Whenever
your bags are closed, **Disorder** quietly puts everything where it belongs.

Writing convention: **Disorder**'s own nouns (**Disorder**, **Ordering**, **Sort Order**, **Items**,
**Free Space**, **History**) are bold here and sand-coloured in the game; button names are `in code style`
here and gold in the game. "Rules" always means your whole set: your **Sort Order** plus what you hold out
of profession bags.

## 1. Sorting

This is the point of **Disorder**: your bags sort themselves.

- **Auto-sort is always on**, once your **Sort Order** has something in it. About a second after your bags
  change (loot, crafting, using something up), and only while they're closed, **Disorder** sorts them. It
  moves items a little at a time so the game stays smooth. If you open your bags while it's running, it
  finishes at full speed.
- **It waits** while **Disorder**'s window is open, while you're in combat, while an item is on your cursor,
  while a vendor, bank, mail, trade, auction or guild bank window is open, and at the end of a battleground
  until you leave it, since the game doesn't let items move there.
- **In combat** nothing can move. A sort that's running stops at once and finishes by itself once combat is
  over. The gear in your bag turns red until then, and clicking it does nothing.
- **Your order decides what comes before what; items under the same entry stay as they are.** A sort moves
  as little as it can: an entry's items keep their order among themselves, identical stacks sit side by side
  with the partial stack last, and when a new stack pushes an entry along, an item or two moves from one end
  of it to the other instead of every item sliding over. To give an item a fixed spot, give it an entry of
  its own. Every normal bag is sorted: Blizzard's per-bag "Ignore cleanup" option is ignored.
- **It's quiet:** nothing in chat, the item clinks are muted while it sorts, and a cooldown sweep on the gear
  and the backpack button shows it working.

The gear takes the place of your bag's sort button. Click it, or type `/dim`, to open **Disorder**'s window at
**Ordering**. The window closes your bags when it opens, and closes itself in combat.

## 2. Ordering

Where you decide the order. **Sort Order**, on the left, is your list; **Items**, on the right, shows your bags
the way that list will sort them. Nothing in your real bags moves until you close the window.

**Getting started.** The list starts with only the **Free Space**, and nothing sorts until you add something.
Drag an item, or one of the **Types** below the items, onto **Sort Order**. The first time you open
**Ordering**, it turns on Blizzard's Combined Backpack if it's off, since **Disorder** sorts in that window's
order.

**Adding to the list:**
- **Drag an item** from **Items** onto **Sort Order**, and a small menu asks what to sort: that exact item, or
  a kind it belongs to, like Trade Goods/Cloth. It offers only the choices that would change how the item
  sorts. Click anywhere else, right-click or press Escape to cancel.
- **Drag one of the Types**, common kinds like Potions, Quest Items or Gray Quality. Each disappears from
  **Types** once it's in your list.
- **Between entries or onto one.** Dropped between two entries, it gets an entry of its own there. Dropped onto
  an entry, it joins that entry.

**Changing the list:**
- **Move** an entry by dragging it to a gap.
- **Combine** two entries by dragging one onto the other. Their items stay in the order you added them.
- **Split** a combined entry by right-clicking it.
- **Remove** an entry by dragging it onto **Items**.
- `Undo` and `Redo` step back and forth through your changes until you close the window.
- `Reset` clears the list down to the **Free Space**, and what's held out too. It asks first, and saves your
  rules to **History**.

**The Free Space** moves the same way, and where you put it decides the layout:
- at the top: everything packs toward the bottom of your bags;
- at the bottom: everything packs from the top, like a normal bag sort;
- in between: what's above it goes to the top, what's below it goes to the bottom, and the gap is in the
  middle, where new loot lands.

**What Items shows.** Each entry's items share a coloured outline; an entry for one single item is grey, and
items that aren't ordered yet are sand. Hover an entry to light up its items in gold. Items in red are locked by
the game right now, at a vendor for example, and move once it lets go of them.

### Custom

For anything the ready-made kinds miss, write your own. Drag **Custom**, the last of the **Types**, onto
**Sort Order**, and type what to look for:
- **Look in:** the item's Name, its Tooltip, or both.
- **Starts with, Contains, Ends with:** fill in one or more. Capitals don't matter. Every box you fill in has
  to match, but not all on the same line of the tooltip.

As you type, the items it would sort light up in gold. Press Enter or click `Add` to add it. Some examples:

| To sort | Look in | Type |
| --- | --- | --- |
| Food that leaves you well fed | Tooltip | Contains `well fed` |
| Drinks | Tooltip | Contains `while drinking` |
| Potions | Name | Ends with `potion` |
| Heavy Leather | Name | Starts with `heavy`, Ends with `leather` |

### How an item finds its place

Each item sorts with the most specific entry that matches it:
1. that exact item (for example, Hearthstone);
2. a Custom; if two match, the one higher in your list;
3. Equipment Set, Quest Items, Gray Quality or BoE Gear (equippable and not soulbound yet), checked in that
   order;
4. its group and part (for example, Consumable/Potions);
5. its group (for example, Consumable).

An item nothing matches isn't ordered yet: it stays next to the **Free Space**, in the order it's in.

## 3. Profession Bags

The reagent bag and profession bags (herb, enchanting, mining, ...) each hold what they accept, wherever they
sit. Items that belong there are moved in, and each bag is sorted on its own. To keep something in your normal
bags instead, hold it out:
- **Items**, on the right, shows everything your profession bags would take. Drag an item onto **Held out**, on
  the left, then choose just that item or its whole kind (every cloth, say). Any already in a profession bag
  move back out.
- Drag an entry from **Held out** onto **Items** to let it go again.
- **Fill Profession Bags**, at the top: turn it off and nothing is moved in. What's already there stays and is
  still sorted.

What's held out applies to all your characters. The section is greyed out if you have no profession bag and
hold nothing out.

## 4. Options

**Timing.** Two numbers, and the defaults should suit nearly everyone:
- **Wait after changes:** how long your bags must be quiet before they sort (default 1.1 seconds), long
  enough for a burst of looting to finish and new quest items to register.
- **Smoothness:** how much time per frame, on average, sorting may spend moving items while your bags are
  closed (default 0.3 ms). Lower is smoother but slower.

**Class Bags.** The quiver, ammo pouch and soul bag, shown only if you have one: they're filled
automatically with new ammo and shards, and what's inside is left as it is, since it's used up as you shoot
or cast.

## 5. History

A safety net of your rules (your **Sort Order** and what's held out; not Options), newest
first, each with a short summary like "24 ordered, 1 held out". Two kinds of entry, titled
like "Rook — Snapshot — Nov 25, 10:32" (the character you were on):
- **Created**: added when `Reset` clears your rules.
- **Snapshot**: taken automatically when you log out (or `/reload`), and before `Load` or `Reset`, but
  only if your rules have changed since they were last in **History**.

Each entry has `Pin` / `Unpin` on the left, and `Load` and x on the right. `Load` needs no confirmation:
your current rules get a Snapshot first if they aren't saved, so it can be undone. x greys the entry out
with `Undo` until you close the window. One entry can be **Pinned**: it stays at the top and is never
dropped. Of the rest, the newest 20 are kept. Hover an entry to see its rules. **Active** marks the entry
holding the rules you're using; **Previous** marks the one you were using before, which is what you'd go
back to.

## Install

Put this folder in `World of Warcraft/_forever_/Interface/AddOns/` as `Disorder_ItemManager`: WoW only loads
an addon whose folder matches its `.toc` name (`Disorder_ItemManager.toc`). With git, clone it from inside
`AddOns` and name the folder as you go:

    git clone https://github.com/lumberingAutomaton/disorder-itemmanager.git Disorder_ItemManager

A zip from GitHub unpacks as `disorder-itemmanager-main`; rename it to `Disorder_ItemManager`. It shows as
"Disorder - Item Manager" in the AddOns list and as "Disorder" in the game. The first install needs a full
restart of the game.

**Updating:** `git pull` in that folder (or unpack a new zip over it), then `/reload` in the game.

## For developers

`docs/NOTES.md` is how it works now and what we've learned that the code relies on; `docs/TODO.md` is
what's next and everything still open; `docs/HISTORY.md` is the record of what was built, tried or dropped,
for lookup.

**The files**, one per feature, in load order: `Text.lua` (the words), `Custom.lua` (Custom rules), `Rules.lua` (the rules and how an item
finds its place, and History's saves for now), `Bags.lua` (reading the bags, profession and class bags), `Sound.lua`,
`Sort.lua` (the sort engine), `AutoSort.lua`, `Settings.lua` (the window, its section list and shared
helpers; each section registers itself), `Ordering.lua`, `VirtualBag.lua` (**Items**), `HoldOut.lua` (Profession Bags),
`Options.lua` (Timing, Class Bags), `History.lua`, `SortButton.lua` (the gear over the sort button, the progress sweep),
`Core.lua` (start-up, events, `/dim`).

**The debug addon** (developer tools: the sort trace, the test bench, swap lanes testing) is its own addon
in its own repo, [disorder-itemmanager-debug](https://github.com/lumberingAutomaton/disorder-itemmanager-debug), so a
clone of this one has none of it. Players never need it.

**Words.** `Text.lua` holds every word for one of **Disorder**'s own things and every button label, under
keys named for their role. Change a word there and nowhere else.

**Checks** in `dev/`, not loaded by the game. They cover the debug addon too when its repo is checked out
beside this one (`../disorder-itemmanager-debug`, or wherever `DISORDER_DEBUG` points), and skip it
otherwise. Run them from the addon folder:
- `dev/check_globals.sh`: run after every change; fails on any global that isn't a known WoW API or
  Disorder's own (catches a local declared below the function that uses it).
- `dev/text_check.lua`: every word key the code uses is defined, and every defined one is used.
- `dev/parens_check.lua`: no parentheses in any text the game shows, except the approved "(removed)" and
  "(deleted)".
- `dev/files_check.lua`: the file list behind Debug > Files and the login check matches the `.toc`, and
  every file marks itself loaded; every file in the debug addon's `.toc` exists.
- `dev/sim.lua`: runs the real sort code against mocked game APIs, using a saved scan:
  `lua dev/sim.lua <SavedVariables/Disorder_ItemManager.lua> [seed] [show|bench]` (the scan is read from the
  debug addon's save beside it; scans saved before 2026-11-29, in the Item Manager's own save, work too).
  `SEDIMENT_MEASURE=1` compares plans with the proven minimum swaps (`dev/min_swaps.lua`).
- `dev/resolve_check.lua`: the fast lookup of an item's place against the full rule cascade, over random
  orders, Customs among them.
- `dev/custom_check.lua`: Custom rules: the saved key, the entry's name, cleaning tooltip text, matching, items and
  spell text that load late, and where a Custom ranks.
- `dev/rules_check.lua`: new installs start empty, a save in the old weights format is ignored and left alone,
  and **History** (saving, no duplicates, loading, the 20-entry limit) behaves.
- `dev/ranking_check.lua`: the **Ordering** list: the default layout, moving entries and the **Free Space**,
  unset items attached to it, removing, picking and widening entries, items sorting the way the list shows.
- `dev/setup_check.lua`: clicks through the settings against mocked frames: the window (opening closes the bags,
  nothing sorts while it's open), **Ordering** (the first open, `Reset`, moves, **Free Space**, unset items,
  dragging out, `Undo` and `Redo`, hovering **Items**, drag and drop), **Items** (the Types chips, drag then the menu, cancelling), **History**, Options, installing the debug addon
  (its group joining the window, its data moving out of the Item Manager's save), Tools and Files.
- `dev/autosort_check.lua`: auto-sort's rules: nothing sorts with nothing ordered, nothing new starts while the
  window is open, and closing it sorts at once or after the usual wait.
