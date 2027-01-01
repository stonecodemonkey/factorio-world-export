# World export: file format

This document describes the file the World export mod writes, so another program can read it. It describes format version **1**.

## Where the file is

The mod writes into the `script-output` folder in Factorio's [user data folder](https://wiki.factorio.com/User_data_directory):

```
script-output/world-export/<save>.json
```

`<save>` is the "Save name" map setting if the player filled it in, otherwise the save's ID (see `save.id`). In the name, each of `< > : " / \ | ? *` is replaced with `_`, the name is cut to at most 100 bytes of UTF-8, and a name Windows reserves, such as `CON`, gets a `_`. In multiplayer, only the computer of the player who pressed the button gets the file.

A program that watches several saves should tell them apart by `save.id` and `save.name` together, not by the file name. Saves of the same map, such as a copy, have the same `id`, and only the name tells them apart. Two games with the same name write to the same file; if their maps come from different seeds, the `id` shows which one wrote last.

## Rules for the whole file

- The file is one JSON object, in UTF-8, on one line.
- Keys in an object are sorted. Lists are sorted as stated below, so the same world gives the same file.
- A list is always a JSON array, `[]` when empty.
- `null` means "not set". Keys listed in this document are always present unless marked *optional*.
- Names are exactly as the player typed them in the game, including rich text such as `[item=iron-plate]`.
- Whole numbers are written without a decimal point.

## Top level

| Key | Type | Meaning |
| --- | --- | --- |
| `format` | string | Always `"world-export"`. |
| `format_version` | number | `1`. Raised when the layout changes in a way an old reader would misread. |
| `save` | object | About the save. See below. |
| `train_stops` | array | Station names, sorted by name. See below. |
| `train_groups` | array | Train groups, sorted by name. See below. |
| `interrupts` | array | Interrupts, sorted by name. See below. |
| `logistic_groups` | array | Logistic groups, sorted by kind, then name. See below. |
| `research` | array of string | Researched technologies. See below. |
| `artillery_range_modifier` | number, *optional* | How much research adds to artillery's range. See below. Left out by World export 1.0.0. |
| `recipes` | array of string | Unlocked recipes. See below. |
| `qualities` | array of string | Unlocked quality levels. See below. |
| `space_locations` | array | Planets and other places found. See below. |
| `space_platforms` | array | Space platforms, sorted by name. See below. |

## `save`

| Key | Type | Meaning |
| --- | --- | --- |
| `id` | string | The save's ID, for example `"w-1234567890"`. Made from the map's seed, so it is always the same for a save, and for every other save of the same map. |
| `name` | string or null | The "Save name" setting, trimmed. `null` if empty. |
| `tick` | number | The game tick of the export. 60 ticks are one second of game time. |
| `factorio_version` | string | For example `"2.1.28"`. |
| `mod_version` | string | The version of the World export mod. |

## `train_stops`

One entry per station name, sorted by name (byte order). All train stops of the player's team are included, on every surface.

| Key | Type | Meaning |
| --- | --- | --- |
| `name` | string | The station name. |
| `count` | number | How many train stops have this name. |
| `stops` | array | One entry per stop, sorted by `surface`, then by `limit` (no limit last). |

Each entry of `stops`:

| Key | Type | Meaning |
| --- | --- | --- |
| `surface` | string | The surface the stop is on, for example `"nauvis"`. |
| `limit` | number or null | The train limit. `null` if the stop has no limit. |
| `limit_by_circuit` | boolean | `true` if the stop's "Set train limit" circuit option is on, so a circuit may change `limit`. |

## `train_groups`

One entry per train group of the player's team that at least one train is in. The game gives mods no list of groups, so a group no train is in is not listed. All trains in a group share one schedule.

| Key | Type | Meaning |
| --- | --- | --- |
| `name` | string | The group name. |
| `trains` | number | How many trains are in the group. |
| `records` | array of record | The schedule, in order. Stops that the game added for a moment, or that an interrupt added, are left out. |
| `interrupts` | array of string | The names of the group's interrupts, in the order of the schedule. Their content is in `interrupts`. |

## `interrupts`

One entry per interrupt name, found in the schedules of the team's trains. An interrupt no train has is not listed.

Two trains that are not in the same group can have different interrupts with the same name. Each different content is one *version*. Most interrupts have one version.

| Key | Type | Meaning |
| --- | --- | --- |
| `name` | string | The interrupt name. |
| `versions` | array | Sorted by `trains`, most first. |

Each entry of `versions`:

| Key | Type | Meaning |
| --- | --- | --- |
| `trains` | number | How many trains have this version. |
| `inside_interrupt` | boolean | `true` if it may run while another interrupt is running ("Allow interrupting other interrupts"). |
| `conditions` | array of wait condition | When the interrupt runs. |
| `targets` | array of record | Where it sends the train, in order. |

## Record

One stop in a schedule or an interrupt.

| Key | Type | Meaning |
| --- | --- | --- |
| `station` | string or null | The station name. `null` if the stop is a rail rather than a station. |
| `wait_conditions` | array of wait condition | In order. |

## Wait condition

Also used for interrupt conditions. The keys after `compare_type` are present only for the types that use them.

| Key | Type | Meaning |
| --- | --- | --- |
| `type` | string | The game's name for the condition, for example `"time"`, `"inactivity"`, `"full"`, `"empty"`, `"item_count"`, `"circuit"`, `"fuel_item_count_any"`, `"specific_destination_full"`. The full list is `WaitConditionType` in the Factorio API documentation. |
| `compare_type` | string | `"and"` or `"or"`: how it joins the condition before it. |
| `ticks` | number, *optional* | For time and inactivity. 60 ticks are one second. |
| `station` | string, *optional* | For conditions about another station. |
| `planet` | string, *optional* | For conditions about a planet (Space Age). |
| `damage` | number, *optional* | For damage conditions. |
| `condition` | object, *optional* | A comparison: `first_signal`, `comparator` (one of `"<"`, `">"`, `"="`, `"≥"`, `"≤"`, `"≠"`; the game writes the last three as these single characters, in UTF-8), and either `constant` (a number) or `second_signal`. Each part is *optional*. |
| `item` | object, *optional* | For conditions about one item: `name`, and `quality` (*optional*). |

A signal is an object with `type` (`"item"`, `"fluid"`, `"virtual"` and others; `"item"` when the game leaves it out), `name`, and `quality` (*optional*).

## `logistic_groups`

One entry per logistic group of the player's team, sorted by `kind`, then `name`. The game keeps two separate lists of groups, so the same name can appear once for each kind.

| Key | Type | Meaning |
| --- | --- | --- |
| `name` | string | The group name. |
| `kind` | string | `"with_trash"`: groups for requests, used by requester and buffer chests, constant combinators, the player and others. `"roboport"`: groups used by roboports. |
| `members` | number | How many places use the group at the moment of the export. |
| `items` | array | The group's slots that hold something, in slot order. Empty slots are left out. |

Each entry of `items`:

| Key | Type | Meaning |
| --- | --- | --- |
| `name` | string | The item, fluid or signal name, for example `"iron-plate"`. |
| `type` | string, *optional* | `"item"`, `"fluid"`, `"virtual"` and others. |
| `quality` | string, *optional* | For example `"normal"` or `"rare"`. |
| `comparator` | string, *optional* | How quality is matched, for example `"="`. |
| `min` | number, *optional* | The amount requested, or the value of a constant combinator signal. |
| `max` | number, *optional* | The amount above which the rest is trashed. |
| `minimum_delivery_count` | number, *optional* | The smallest delivery (Space Age). |
| `import_from` | string, *optional* | The planet or other place to import from (Space Age). |
| `request_from` | string, *optional* | From which sources a space platform requests the item (Space Age). Left out when the game gives none; its default is `"planet"`. |

## `research`

The names of every technology the player's team has researched, sorted, for example `["automation", "logistics"]`. Some technologies come in steps with their own names, for example `"mining-productivity-2"`. Technologies that can be researched without end, such as the last step of mining productivity, are never in the list, because the game never counts them as finished.

## `artillery_range_modifier`

How much the team's research has added to artillery's range, as a part of the base range: `0` with no research, `0.9` after three levels of 30%. An artillery turret of normal quality then reaches 224 × (1 + 0.9) = 425.6 tiles. The smallest range doesn't change. New in World export 1.1.0; a file without it says nothing about the research.

## `recipes`

The names of every recipe the player's team can use, sorted. Recipes that the game hides from the crafting menu are left out.

## `qualities`

The names of the unlocked quality levels, lowest first, for example `["normal", "uncommon"]`. Always has `"normal"`.

## `space_locations`

One entry per planet or other place in space that the team has unlocked, sorted by name. Without Space Age it holds only Nauvis.

| Key | Type | Meaning |
| --- | --- | --- |
| `name` | string | The game's name for it, for example `"vulcanus"`. |
| `planet` | boolean | `false` for a place that isn't a planet, such as `"solar-system-edge"`. |

## `space_platforms`

One entry per platform of the team, sorted by name. Two platforms can have the same name. One that is being deleted is left out.

| Key | Type | Meaning |
| --- | --- | --- |
| `name` | string | The platform's name. |
| `location` | string or null | The place it is at. `null` while it travels. |

## Example

A small save: two stations, one train group with an interrupt, one logistic group, one technology. This is the file the mod wrote in a test game, laid out over several lines so it is easier to read. The list of recipes is shortened, and the platform was added by hand. The real file is on one line.

```json
{
  "format": "world-export",
  "format_version": 1,
  "interrupts": [
    {
      "name": "Refuel",
      "versions": [
        {
          "conditions": [
            {
              "compare_type": "and",
              "condition": {
                "comparator": "<",
                "constant": 10,
                "first_signal": { "name": "coal", "type": "item" }
              },
              "type": "fuel_item_count_any"
            }
          ],
          "inside_interrupt": false,
          "targets": [
            {
              "station": "Fuel",
              "wait_conditions": [ { "compare_type": "and", "ticks": 120, "type": "inactivity" } ]
            }
          ],
          "trains": 1
        }
      ]
    }
  ],
  "logistic_groups": [
    {
      "items": [
        { "comparator": "=", "min": 200, "name": "iron-gear-wheel", "quality": "normal", "type": "item" }
      ],
      "kind": "with_trash",
      "members": 1,
      "name": "Mall"
    }
  ],
  "qualities": [ "normal" ],
  "recipes": [ "iron-chest", "iron-gear-wheel", "long-handed-inserter" ],
  "research": [ "automation" ],
  "save": {
    "factorio_version": "2.1.28",
    "id": "w-3832175410",
    "mod_version": "0.1.0",
    "name": null,
    "tick": 9
  },
  "space_locations": [ { "name": "nauvis", "planet": true } ],
  "space_platforms": [ { "location": "nauvis", "name": "Ice hauler" } ],
  "train_groups": [
    {
      "interrupts": [ "Refuel" ],
      "name": "Iron ore",
      "records": [
        {
          "station": "Iron [item=iron-ore]",
          "wait_conditions": [ { "compare_type": "and", "type": "full" } ]
        },
        {
          "station": "Smelter",
          "wait_conditions": [
            { "compare_type": "and", "type": "empty" },
            { "compare_type": "or", "ticks": 1800, "type": "time" }
          ]
        }
      ],
      "trains": 1
    }
  ],
  "train_stops": [
    {
      "count": 1,
      "name": "Iron [item=iron-ore]",
      "stops": [ { "limit": 2, "limit_by_circuit": false, "surface": "nauvis" } ]
    },
    {
      "count": 1,
      "name": "Smelter",
      "stops": [ { "limit": null, "limit_by_circuit": false, "surface": "nauvis" } ]
    }
  ]
}
```

In the test game the surface was called `modkit-test`; it is shown here as `nauvis`, the name it has in a normal game.

## Changes to this format

A reader should check `format` and `format_version`. New keys may be added without raising `format_version`, so a reader should ignore keys it doesn't know. Removing or changing the meaning of a key raises `format_version`.
