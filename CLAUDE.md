# Disorder - Item Manager

A bag-sorting addon for WoW: Forever (a Classic-era client): the player ranks kinds of items in a list (the
Ordering), and the bags sort themselves into that order. Lua, no build step: the game loads this folder as
`Interface/AddOns/Disorder_ItemManager`. Developer tools are a separate addon in a separate repo, beside this one:
`../disorder-itemmanager-debug`.

## Read first

- `docs/WORKING.md`: how we work with the user, and the checks.
- `docs/NOTES.md`: how the addon works now, the writing style, what the game does, decisions in force.
- `docs/TODO.md`: the plan and everything still open.

## As needed

- `docs/REDESIGN.md`: the next redesign, an idea still being talked over (show the order instead of making it), and
  the drag-and-drop redesign of the Ordering window, merged into `main` 2026-12-10.
- `docs/HISTORY.md`: how we got to the view-based version (2026-12-11 on) and what was stripped out on the way.
- `docs/PREHISTORY.md`: lookup only; the sorter era, when items were moved. Most of it describes code that no longer
  exists. Search it, don't read it through.
- `README.md`: the player's guide, and a short developer section.
