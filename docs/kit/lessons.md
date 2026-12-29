# Lessons from real mods

Each of these cost someone time. They were seen on Factorio 2.1; look up anything you rely on.

## The game

- The game drops a text that is left empty in the locale file and shows "Unknown key".
- A window element can't be named after one of the game's own words, such as `name` or `caption`.
- `require` inside an event or a command is refused. Tests outside the game don't notice.
- 2.1 has no `fluidbox` on buildings. Read fluids with `fluids_count` and `get_fluid`.
- `products_finished` counts crafts, with bonus crafts, not items.
- A machine that is idle with something left in its output says "output full", even far from a full stack.
- An idle furnace has no recipe. `previous_recipe` has the last one.
- A new game has almost nothing researched, so many recipes are off.
- A train stops only at a stop on its right-hand side.
- Some keyboard shortcuts that look free are taken by the game.
- Settings chosen per map keep their old value in an existing game when you change the default.
- Where a script may give the game a name, reading the value back can return an object instead. Ask for its `name` before you save or write it.

## The work

- The first design is usually about the wrong thing. Write the spec before the code: changing a page is cheaper than changing a program.
- A probe of ten lines beats an hour of reading.
- Test setups built by a script can be built again. Ones built by hand can't.
- Give a test a situation whose answer you worked out yourself. Then you know whether the figure on screen is right.
- Measure in a large factory. What is free with ten machines may not be with ten thousand.
- An exit without an error isn't a pass. A test must say that it finished.
- Code that meets something it can't handle should say so. Quietly leaving it out hides the mistake.
- Try the mod on a real save early. It holds settings nobody thought to test.
- Use your own mod for a week before you release it.
- Players forgive a small mod. They don't forgive a broken save.
