# Disorder: backlog

Everything open, short. Each item is its own talk with the user before building.

## The restructuring (in progress, 2026-12-17)

Splitting big files into single-job modules, then a pass for waste. Next, as agreed:
- **Panel/SortingView.lua:** maybe only the row drawing (`CollectIcons`, `Draw`) into its own file, after the waste
  pass. Its parts share a lot of state.
- Whether the per-file load marks and the login's missing-file check still earn their place (a /reload loads new
  files on Forever).
- Comments: the dated conversation notes in the code ("user, 2026-11-28: ...", about 180) could go, but many hold
  the reason for a choice: keep the reason, drop the date. Sediment is still named in 8 places in the code and tests
  (`Text.lua`'s header among them).
- **Tests/setup_check.lua** (2028 lines) into files by area (Order, Bags, Panel, Saves, borders), each able to run on
  its own; its sections share mocks and state left by earlier ones.
- A README for players, rewritten from scratch.

## Behaviour

- **The open bag sorts itself live.** Today it's laid out when it opens and when the order changes; loot, mail, a
  crafted or bought item stays where the game put it until the bag opens again. Re-lay out at once, unless the player
  might be using the bag: the pointer over the bag, panel or Types; an item on the cursor; a popup open; combat;
  maybe a vendor or bank window. What waited is laid out when the pointer leaves; a burst of changes gives one layout.
  A merge that hurries because the bag opened leaves holes where it emptied stacks: the same rule covers it.
  Possibly an option rather than the default (the bag rearranging in the corner of the eye while looting).
  The panel follows the same layout: the Types chips, the rows' icons and their tooltips count the bag as last laid
  out, so an item that arrives while the bag is open isn't counted until it's laid out again.
- **The game's sort button back, the gear beside it.** Uncover Blizzard's sort button (SortButton.lua's
  `TakeOverSortButton` and `HideArt` go) and put the gear back where it sat before the redesign's step 2: just left of
  the sort button, at the search box's right end (`b:SetPoint("RIGHT", sortButton, "LEFT", -2, dy)`, SortButton.lua
  before 606f49d). Disorder no longer moves anything into reagent or profession bags; Blizzard's sort fills them.
- **Merging feels slow (open question).** About 1.5-2 s from closing the bag to merged, for 1-3 moves: the quiet wait
  (1.1 s, AutoSort.lua) and the pacing between moves (Sort.lua's budget), both tuned for the old full sort. Options:
  no pacing for merges, a shorter quiet wait, or both; tuned in game.
- **Snapshot management: hard to navigate** (its own discussion). The list fills with automatic snapshots that read
  alike; why one appeared, or didn't, isn't clear. The user's points:
  - The order should be: pinned, Active, Previous, then the rest newest first (`Saves.HistoryForDisplay`).
  - Pinned reads as Active: its gold rim and plate look like a selection.
  - Active can show twice (two identical saves): tag only the newest (`Saves.ActiveSave` already picks it).
  - Sometimes nothing is Active: after an edit no save holds the setup until the next load, reset, /reload or logout.
    The unsaved setup in use could show as a row of its own.
  - Reset all settings adds a Created save of the cleared setup (0 ordered): worth keeping at all?
  - The list doesn't say Created or Snapshot. Ideas: naming saves, fewer automatic snapshots or grouped apart,
    showing what differs from the setup in use. Per-character saves (or a per-character pinned save) belong here too.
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
