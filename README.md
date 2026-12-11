# Disorder - Item Manager

A bag sort for World of Warcraft: Forever that keeps your bags in your own order, by itself. You rank the
kinds of items you carry from top to bottom, and put the **Empty Space** where new loot should land. Whenever
your bags are closed, **Disorder** quietly puts everything where it belongs.

Writing convention, here and in the game: **Disorder**'s own nouns (**Disorder**, **Ordering**, **Select
Mode**, **History**, **Pinned**, **Empty Space**) are bold here and sand-coloured in the game; button names
are `in code style` here and gold in the game. "Rules" always means your whole set: your **Ordering** plus
what you hold out of profession bags.

## 1. Sorting

This is the point of **Disorder**: your bags sort themselves.

- **Auto-sort is always on.** About a second after your bags change (loot, crafting, using something up),
  and only while they're closed, **Disorder** sorts them. It moves items a little at a time so the game stays
  smooth. If you open your bags while it's running, it finishes at full speed right away.
- **It waits** while you're in combat, while an item is on your cursor, while a vendor, bank, mail, trade,
  auction or guild bank window is open, and at the end of a battleground until you leave it, since the game
  doesn't let items move there.
- **The sort button** in the bag sorts right now, at full speed. **Disorder** takes it over from the built-in
  sort. Clicking it again during a sort cancels that sort.
- **In combat** nothing can move: the sort button and the gear next to it turn red until combat ends, and
  clicking them does nothing. A sort that's running stops at once and finishes by itself once combat is
  over.
- **Your Ordering decides what comes before what; items under the same entry stay as they are.** Every
  sort, auto or button, moves as little as it can: an entry's items keep their order among themselves,
  identical stacks sit side by side with the partial stack last, and when a new stack pushes an entry along,
  an item or two moves from one end of it to the other instead of every item sliding over. To give an item
  a fixed spot, give it an entry of its own. Every normal bag is sorted: Blizzard's per-bag "Ignore
  cleanup" option is ignored.
- **It's quiet:** nothing in chat, the item clinks are muted while it sorts, and a cooldown sweep on the sort
  button and the backpack button shows it working.

The gear next to the sort button, or `/dim`, opens the settings at your **Ordering**. The settings window
closes in combat, along with everything else **Disorder** opens, so a click in combat always does what you
expect.

## 2. Ordering

Where you decide the order. The settings open here, next to your bags.

**Getting started.** The first time you open it, the list starts with the basic groups: Hearthstone,
Consumable/Potions, Consumable/Bandages, Consumable, Quest Items and BoE Gear, then the **Empty Space**,
then Weapon, Armor, Recipe, Trade Goods and Gray Quality. Everything else isn't ordered yet and stays next
to the **Empty Space**, in the order it's in. It also turns on Blizzard's Combined Backpack if it's off
(**Disorder** sorts in that window's order). From there, add the things you care about (see Select Mode
below) and drag them where you want them, then click `Apply` to sort your bags that way.

`Start Fresh`, at the bottom, goes back to those basic groups whenever you like. It asks first, saves your
rules to **History**, clears them, what's held out too, and adds a Created entry.

**The list** shows your **Ordering** top to bottom, the way your bags sort, with the **Empty Space** among
the entries. Drag an entry to move it: press anywhere on it and move the mouse. Click one to outline its
items in your bags in gold. While **Ordering** is open, nothing in your bags moves until you click `Apply`
(under `Select Mode`), so items stay put while you click them; changes only change the list until then. If
you close **Ordering** without `Apply`, your changes are kept, and the next sort uses them. Drag an entry
onto **Items** to remove it. `Undo` and `Redo`, at the top, step back and forth through your changes until you close the window.

**The Empty Space** moves the same way, and where you put it decides the layout:
- at the top: everything packs toward the bottom of your bags;
- at the bottom: everything packs from the top, like a normal bag sort;
- in between: what's above it goes to the top, what's below it goes to the bottom, and the gap is in the
  middle, where new loot lands.

Items that aren't ordered yet stay next to the **Empty Space** and are outlined orange; the line above the
list says how many. Select the **Empty Space** to see them in gold.

**Select Mode** is on whenever the list shows; its button, `Select Mode: On`, turns it off until you next
open **Ordering**. While it's on, hovering an item in your bags lights up the entry that sorts it, and
clicking an item gives it an entry of its own, right above the one that sorts it now, ready to move.
Alt+right-click still opens the ordering popup.

**Wider choices.** The column right of the list offers wider ways to sort the selected entry, e.g. "Sort
Mageweave Cloth as:" `Trade Goods/Cloth`, `Trade Goods`, or `BoE Gear` for a BoE item; a group/part
offers its whole group. Choosing one replaces the entry, or joins it to that entry if it's already in the
list; either way, everything it covers sorts there. Hover a choice to see what it would cover.

**How an item finds its place.** Each item sorts with the most specific entry in your **Ordering** that
matches it:
1. that exact item (for example, Hearthstone);
2. a flag, checked in this order: Equipment Set, Quest Items, Gray Quality, BoE Gear (equippable and not
   soulbound yet);
3. its group/part (for example, Consumable/Potions);
4. its group (for example, Consumable).

An item nothing matches isn't ordered yet: it stays next to the **Empty Space**, in the order it's in.

## 3. The ordering popup

Alt+right-click any bag item: a small window opens just above your bags and says how that item sorts, for
example "Sorted as BoE Gear", naming the entry in your **Ordering**. Below that, everything that applies to
the item, most specific first: the item itself, its flags, its group/part, its group. The one that decides
is marked `wins`. Each one above it has `Add`, which gives it an entry right above the deciding one, so it
takes over and your bags sort (with **Ordering** open, at `Apply`); the ones below it can't change this
item, so they have no button. For items a profession bag would take, it also has the Hold out of Profession
Bags checkboxes. `Settings` opens **Ordering** with the deciding entry selected.

## 4. Options

**Timing.** Two numbers, and the defaults should suit nearly everyone:
- **Wait after changes:** how long your bags must be quiet before they sort (default 1.1 seconds), long
  enough for a burst of looting to finish and new quest items to register.
- **Smoothness:** how much time per frame, on average, sorting may spend moving items while your bags are
  closed (default 0.3 ms). Lower is smoother but slower. The sort button always goes full speed.

**Profession Bags.** The reagent bag and profession bags (herb, enchanting, mining, ...): each holds what it
accepts, wherever it sits. Items that belong there are moved in, and each one is sorted on its own. The
section lists the ones you have, with:
- **Fill automatically:** off, nothing is moved in; what's already there stays and is still sorted.
- **Held out:** what you hold out of profession bags, so it stays in your normal bags; x removes one, with
  `Undo`. To hold something out, Alt+right-click it and, under Hold out of Profession Bags, tick its
  group/part (every cloth) or just that item (e.g. Silk Cloth); any already in a profession bag move back
  out.

It shows whenever you have a profession bag or hold anything out: what's held out applies to all your
characters.

**Class Bags.** The quiver, ammo pouch and soul bag, shown only if you have one: they're filled
automatically with new ammo and shards, and what's inside is left as it is, since it's used up as you shoot
or cast.

## 5. History

A safety net of your rules (your **Ordering**, the **Empty Space** and what's held out; not Options), newest
first, each with a short summary like "24 ordered, 1 held out". Two kinds of entry, titled
like "Rook — Snapshot — Nov 25, 10:32" (the character you were on):
- **Created**: added when `Start Fresh` lays out a new order.
- **Snapshot**: taken automatically when you log out (or `/reload`), and before `Load` or `Start Fresh`, but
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

**The files**, one per feature, in load order: `Text.lua` (the words), `Rules.lua` (the rules and how an item
finds its place, and History's saves for now), `Bags.lua` (reading the bags, profession and class bags), `Sound.lua`,
`Sort.lua` (the sort engine), `AutoSort.lua`, `Settings.lua` (the window, its section list and shared
helpers; each section registers itself), `Ordering.lua`, `VirtualBag.lua` (**Items**), `Options.lua` (Timing,
Profession Bags, Class Bags), `History.lua`, `SortButton.lua` (the gear over the sort button, the progress sweep),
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
- `dev/ranking_check.lua`: the **Ordering** list: the default layout, moving entries and the **Empty Space**,
  unset items attached to it, removing, picking and widening entries, items sorting the way the list shows.
- `dev/setup_check.lua`: clicks through the settings against mocked frames: the window (opening closes the bags,
  nothing sorts while it's open), **Ordering** (the first open, `Reset`, moves, **Free Space**, unset items,
  dragging out, `Undo` and `Redo`, hovering **Items**, drag and drop), **Items** (the Types chips, drag then the menu, cancelling), **History**, Options, installing the debug addon
  (its group joining the window, its data moving out of the Item Manager's save), Tools and Files.
- `dev/autosort_check.lua`: auto-sort's rules: nothing sorts with nothing ordered, nothing new starts while the
  window is open, and closing it sorts at once or after the usual wait.
