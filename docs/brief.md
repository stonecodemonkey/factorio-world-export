# Brief: World export

- **What the player gets:** A toolbar button that writes the names in their world to a JSON file. Their blueprint program can read that file, so they no longer type station and group names by hand and get them wrong. The layout of the file is written down in `docs/export-format.md`, so any program can be made to read it.
- **What the game does today:** Nothing like it. The names can only be read on screen, one at a time, and copied by hand.
- **Similar mods, and what is different here:** "Trainstop CSV export/import" saves only train stop names and colours. "Factory Snapshot Exporter" and "Savecraft" save general factory data for analysis. None of them saves train groups, interrupts and logistic groups in a form made for a blueprint program.
- **First version does:**
  - A shortcut button on the toolbar writes one file per save, `script-output/world-export/<save>.json`, and a short message says where it went.
  - Each map has its own ID, always the same. The player may also give the save a name in the map settings; then the file uses that name. The file always contains both, so the program can tell the saves apart. (Factorio doesn't tell mods the name of the save file.)
  - Train stops: name and train limit. Stops that share a name appear once, with how many there are.
  - Train groups, found through the trains that use them.
  - Interrupts, found the same way, with what's in them: their conditions, and the stations they send trains to with the wait conditions at each.
  - Logistic groups and the items in them.
  - Technologies the player's team has researched.
  - The file is written only on the computer of the player who pressed the button, also in multiplayer.
  - Read-only: it changes nothing in the world.
- **Added after the first draft (2026-12-29):** recipes and quality levels unlocked, planets found, and the names and places of space platforms.
- **Not in the first version:**
  - Writing the file automatically, for example on a timer or when something changes.
  - Reading a file back into the game. Factorio doesn't let mods read files.
  - Groups and interrupts that no train uses yet. The game gives mods no list of them.
