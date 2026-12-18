# Disorder - Item Manager

A bag-sorting addon for WoW: Forever (a Classic-era client): the player ranks kinds of items in a list, in a panel
beside the bag, and the bag shows itself in that order. Lua, no build step: the game loads this folder as
`Interface/AddOns/Disorder_ItemManager`. The code keeps hooks for other addons to work with it, marked as hooks for
outside tools.

## How we work

1. Commit and push only when the user says so. A big redesign gets its own branch, merged when they say.
2. Build or change something only on a clear yes to that proposal; a "yes" may be answering a different question.
3. A change is done when `sh Tests/run.sh` passes: every check, and the sim. A test of new behaviour must fail without
   the change: check that it does.
4. Only the game confirms a change: the user tries it after a /reload. Their screenshots are the newest files in the
   game's `Screenshots/` folder, beside `Interface/` and `WTF/`.
5. "Thoughts?" or "let's talk about" means discuss, not build. When something looks wrong, look at the newest
   screenshots before explaining, and ask if unsure what they mean. The user's sense of how it should look and feel
   has been right every time.
6. Say only what you've seen or run; say plainly what you couldn't tell. Don't read more into a screenshot than is
   there, and don't call a check passed when part of it was skipped.
7. Nothing committed names the user's characters or account (its number, or the WTF path): use placeholders, and
   check before each commit. Local paths used only to run things are fine.
8. On WoW: Forever, a /reload picks up new files, new saved variables and whole new addon folders. Never say a
   restart is needed.
9. `BACKLOG.md` holds future work only: no history, done items, test reminders or chores outside the code.

## The addon

- No features that advise players what to do with their items.
- No chat lines when something fails: errors are caught and kept (`Core/Errors.lua`).
- Change the internals freely.
