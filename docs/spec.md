# World export: specification

## 1. What the game already does

- Shows each train stop's name and train limit, each train's group, schedule and interrupts, each logistic group and its items, and the research tree, one at a time, on screen.
- Lets a player copy a blueprint string. That string holds only what is in the blueprint, not the names used elsewhere in the world.
- Has no way to write these lists to a file. The mod adds only that.

## 2. What this mod adds

- A button on the shortcut bar (the row of buttons at the bottom right of the screen), named "Export world".
- Pressing it writes one JSON file for the current save into the `script-output/world-export/` folder in Factorio's user data folder. A message in chat names the file.
- The file holds:
  - **Save:** the save's ID, its name if the player gave one, the game tick of the export, the Factorio version, and the version of the file layout.
  - **Train stops:** each station name once, with every stop that has it: its surface (which planet or world it is on), its train limit, and whether a circuit sets that limit.
  - **Train groups:** each group name, how many trains are in it, and its schedule: the stations in order, with their wait conditions.
  - **Interrupts:** each interrupt name, its conditions, whether it may run inside another interrupt, and its targets: the stations it sends trains to, with the wait conditions at each.
  - **Logistic groups:** each group name, its kind (the game has two: for requests with trash, and for roboports), and its items with their quality and amounts.
  - **Research:** the names of the technologies the player's team has researched, and how much research has added to artillery's range (1.1.0).
  - **Recipes and quality levels** the team has unlocked. Recipes the game hides from its own lists are left out.
  - **Planets and other places in space** the team has found, and its **space platforms** with the place each one is at.
- The exact layout is written in `docs/export-format.md`, with an example. Any change to the layout raises its version number.

## 3. Rules it keeps

- **Read-only.** It changes nothing in the world. It stores nothing in the save, so it can be added to or removed from any save.
- **Nothing runs while you play.** The mod works only when the button is pressed.
- **The file is written only on the computer of the player who pressed the button**, also in multiplayer. Every computer in the game builds the export, to stay in sync, so everyone has the same short pause.
- **Same result for every player.** The export is built from game state only, in a fixed order, so multiplayer games stay in sync.
- Works with and without Space Age.

## 4. How the player uses it

- **The button.** Press "Export world" on the shortcut bar. Chat says: "World exported to script-output/world-export/<file>.json".
- **The save's ID** is made from the map's seed, the number the map was generated from, for example `w-1234567890`. It is the same every time, also when the player leaves without saving or loads an older save.
- **Setting: "Save name"** (in Settings → Mod settings → Map, so each save has its own). Empty at first. If the player fills it in, the file is named after it. If not, the file is named after the save's ID. Characters a file name can't hold (`< > : " / \ | ? *`) become `_`. Letters of every language are kept. The file itself holds the name as typed.
- **Two saves of the same map** have the same ID: a copy made with "Save as", an autosave, or a new game started from the same seed. The player gives one of them its own "Save name"; the setting's description says so.
- **The same name in two saves.** If the player gives two saves the same name, the second export overwrites the first. If their maps come from different seeds, the file's ID differs, so the program can notice. The setting's description warns about this.
- **If the export can't be built**, the player gets a message with the reason, no file is written, and the game goes on. If the disk refuses the file (full, or the file is locked), the game may not tell the mod, so chat may still name it.
- **Nothing to export.** If there are no trains, stops or groups, those lists are empty. The file is still written.
- **Stops with no limit.** The game stores "no limit" as a very large number. The file says `null` instead.
- **Interrupt targets that are a rail, not a station.** These are written with `"station": null`, and no position.
- **The same interrupt name in two trains with different content.** The file lists each different version under the one name, with how many trains use it. (Unknown 1 says whether the game allows this.)

## 5. Cost

- **Nothing runs on any tick** until the button is pressed.
- **One export** reads every train stop, train and logistic group once. Target: under 50 ms for a base with 1,000 trains and 2,000 stops. That is a single short stutter, about three frames, once per press.
- **Measured** (Factorio 2.1.28, test base of 1,000 trains, half of them in 50 groups, and 2,000 stops; file 325 kB): 46–62 ms per export over several runs, with and without Space Age. The first version took 134 ms; reading each group's schedule once and a faster JSON writer brought it down. The target is met in some runs and missed by up to 12 ms in others. Bases with more trains in groups cost less.

## 6. Unknowns, and what the game answered

Answered by Factorio 2.1.28, with and without Space Age, unless noted.

1. **Interrupts with the same name can differ.** Two trains outside a group each got their own "Refuel" interrupt with different content, and each kept its own. So the file lists each different version under the one name, as section 4 says.
2. **Map settings are kept per save.** The game stores "Map" mod settings in the save; the kit's lessons note that an existing save keeps its old value even when the default changes. Not probed: a hidden test can't make two separate saves.
3. **The map seed** of Nauvis is a large number that differed between test games, and was the same in two sessions of the same real save. An ID with the tick in it changed whenever the player left without saving; a real save showed that.
4. **No train limit** reads as 4294967295, also after the limit is cleared. The file writes `null`.
5. **`helpers.table_to_json` writes an empty list as `{}`**, the same as an empty object. The mod therefore uses its own small JSON writer, which writes `[]` for lists, and sorts keys so the same world always gives the same file.
6. **`helpers.write_file` with a player** works in the test game without error, but no mod or test can read files. Tests check the export through the mod's remote interface (a way for tests and other mods to call it).
7. **Trains in one group share one schedule.** When a train joined a group it took the group's records and interrupts, and a record added to one train appeared in the other.
8. **Speed:** see section 5.
9. **Logistic groups** (probed): the game keeps two lists, `with_trash` and `roboport`, so one name can be in both. A group's slots come back in order with item, quality, comparator and amounts. A group stayed listed after the only building using it was removed. A new game has nothing researched.

10. **Unlocked things** (probed): the game has placeholders that must stay out: `recipe-unknown`, `parameter-0` to `parameter-9`, `quality-unknown` and `space-location-unknown`. Without the Quality mod, even "normal" quality counts as hidden, so quality levels are chosen by whether they are unlocked.
11. **Platforms** (probed): one that is being deleted stays in the game's list until it is gone. The mod leaves it out.
12. **Import planet**: the game gives it as an object, not as a name. The first version wrote `null` for it; an export of a real save showed that.
13. **File names** (probed on Windows 11): names in other alphabets work.

## 7. Milestones

| # | Work | Done when |
| --- | --- | --- |
| 1 | The button, the save's ID and name, and the file with save info and train stops. `docs/export-format.md` written for these parts. | Tests pass, and you press the button in your own game and find the file with your stations in it. |
| 2 | Train groups and interrupts, with their conditions and targets. | Tests with trains built by a script pass, and your groups and interrupts appear in your file as they are in the game. |
| 3 | Logistic groups with their items, and research. | Tests pass, and your logistic groups and research appear in your file. |
| 4 | Speed and finish: export measured in a large test base, every text the player sees checked in `locale/en`, format document complete with an example. | The measured time is within the target, and your blueprint program (or you) can read the file following `docs/export-format.md`. |
| 5 | Unlocked recipes and quality levels, planets and platforms. The mod's own picture for the button. | Tests pass, and they appear in your file as they are in the game. |

## 8. Known limits

- Factorio doesn't tell mods the name of the save file. The save's ID or the "Save name" setting stands in for it.
- Saves of the same map have the same ID, and write to the same file until one gets its own "Save name".
- Train groups and interrupts that no train uses are not in the file. The game gives mods no list of them.
- Research without an end (mining productivity and other infinite technologies) is not in the file, nor the level it has reached: the game never counts it as finished. The one exception is how much artillery's range has grown (1.1.0).
- Two games started from the same map seed have the same ID.
- The 50 ms target in section 5 is missed by up to 12 ms at that size, and bases with very many logistic groups weren't measured.
- The file is a snapshot. It is up to date only until the next change in the game; press the button again to refresh it.
- Schedules, groups and interrupts of space platforms are not in the file, only the platforms' names and places.
- In a very large base, pressing the button makes the game pause for a moment: about 50–60 ms with 1,000 trains and 2,000 stops.
- A logistic group can stay listed after nothing uses it any more, because the game keeps it. `members` is then 0.
- Tests run in a hidden single-player game. They don't prove the mod works in multiplayer until people have played it together.

## 9. Progress

- **2026-12-29:** milestones 1 to 5 are built. Their tests pass in a hidden game, with and without Space Age. 
- **2026-12-29:** the person exported a real save (164 stops, 6 train groups, 5 interrupts, 64 logistic groups, 54 platforms), with and without a "Save name". The files were correct except for the import planets, fixed since. Their blueprint program hasn't read a file yet.
- **2026-12-29:** the person tried the button in their own save: the picture is clear and there was no noticeable hitch. The last export has the right import planets, save name and ID.
- **2027-01-01:** 1.1.0 adds `artillery_range_modifier`, for the turret ranges of the person's blueprint program. Its tests pass in a hidden game. Not released.
