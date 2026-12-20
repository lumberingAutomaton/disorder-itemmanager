# Disorder: backlog

Everything open, short. Each item is its own talk with the user before building.

## The restructuring (in progress, 2026-12-17)

Splitting big files into single-job modules, then a pass for waste. Next, as agreed:
- **Panel/SortingView.lua:** maybe only the row drawing (`CollectIcons`, `Draw`) into its own file, after the waste
  pass. Its parts share a lot of state.
- Whether the per-file load marks and the login's missing-file check still earn their place (a /reload loads new
  files on Forever).
- **Tests/setup_check.lua** (2028 lines) into files by area (Order, Bags, Panel, Saves, borders), each able to run on
  its own; its sections share mocks and state left by earlier ones.
- A README for players, rewritten from scratch.

## Behaviour

- **The live sort, judged in game:** if the bag rearranging while looting feels busy, a setting to turn it off.
- **Smart glow: the new-item glow follows its item.** The glow is kept per slot (NewItems.lua), so an item moved
  by Blizzard's sort, the addon's merges or a drag loses it. Follow it to its new slot instead.
- **Glow check.** The glow shows only while its slot still holds the item marked new: the game redraws the bag a
  moment before the addon reads it again, so a moved-in item could glow for a frame. Not seen in game.
- **No glow for what the player drops in (to judge in use).** Splitting a stack, or dragging from the reagent bag,
  the bank, mail or a trade into the bags, glows today; dropped by hand, it may not need to (pulling a lot from the
  reagent bag felt like a lot glowing). Arrivals without the cursor would still glow. With it: count the reagent bag
  as part of the bags (NewItems.lua reads the backpack and four bag slots), so moves between them are moves.
- **Merging feels slow (open question).** About 1.5-2 s from closing the bag to merged, for 1-3 moves: the quiet wait
  (1.1 s, AutoSort.lua) and the pacing between moves (Sort.lua's budget), both tuned for the old full sort. Options:
  no pacing for merges, a shorter quiet wait, or both; tuned in game.
- **Profiles replace saves (being built).** Each character runs on one named profile (order and settings) that saves
  as it goes, made on its first change (named after the character). Profiles are shared between the characters that
  load them; Copy and New make others. Each keeps an unlimited undo history of order edits, across sessions; settings
  have none. The view (tab Profiles): this character's profile on top, highlighted, the rest most recently used first;
  each row its name, one class icon per class using it (names on hover), last change and size; point to preview,
  click to load. Names are never asked for: Copy and New pick one ("Copy of Alba", "Alba Silverleaf 2"; a number only
  when needed, never "Copy of Copy of") and open it for editing; a click on a name renames. Dragged off: deleted, or,
  if any character uses it, grey and "In use by: Alba, Brin". No conversion of old saves.
- **Verify: the view after the game's sort, the pointer still on the bag.** It should lay out at once (BagLive.lua,
  one layout); not yet seen working in game. If the sort sends more than one bag update, make it a window of a few
  seconds instead.
- **The panel's height on Saves and Options** follows the Sorting list, so loading a save with more or fewer entries
  resizes it under the pointer. Idea: while Saves or Options shows, keep the height it had when the view opened.
- **Verify: a lockbox's cursor in the bag.** Over a Strong Iron Lockbox ("Requires Pick Lock") the cursor didn't change
  once (2026-12-12), though its tooltip showed. Try with both Disorder addons off at character select to see whether
  it's us; Disorder only re-anchors the bag's buttons (BagView.lua), it sets no scripts or cursors on them.
- **Which Custom wins an item two match (open).** The higher entry wins, so the order does two jobs, and the second
  isn't visible (the user moved Well Fed under Food and Drink and it didn't follow). Ideas: the narrower Custom wins
  (by how many items each matches); a rank per Custom (high, medium, low); an Except box in the editor.
- **Custom, not built yet:** right-click Edit on a Custom entry; ready-made Customs as examples (Well Fed: tooltip
  contains "well fed"; Food: "while eating"; Drink: "while drinking"; English only; Student Fodder and alcohol word
  it differently).

## Player-facing polish

- **Onboarding.** A new player meets an empty list and no help text. Ideas: a line in the empty list ("Drag an item
  or preset here to add to your personal disorder"); renaming Types to preset groups; a wizard that steps a new player
  through ordering their bag (a guided tour of callouts was an earlier idea).
- An entry in Blizzard's Options > AddOns list that opens the panel.

## Features (each its own discussion)

- **Ready-made entries, and Customs that stay in the palette** after leaving the order (the palette's 4d, set aside):
  if typing the same Custom twice, or a new player stuck at an empty list.
- **Category border colours chosen per category**, once borders are settled.
- **A category tab on item tooltips** (like the game's "Equipped" tab): may first need named groups of entries.
- **Category browser:** add entries for kinds of items you don't carry yet, from a list of every group, part and flag.
- **Rules export / import** as a text string (replace or merge; the order only, or the options too; save first).
- **Presets** ("Junk on top", "Junk on bottom", "Junk in the middle").
