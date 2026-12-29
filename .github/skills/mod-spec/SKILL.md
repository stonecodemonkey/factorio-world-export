---
name: mod-spec
description: Write or change the specification of a Factorio mod, with milestones and a cost target. Use after the brief is agreed, or when the person changes what the mod should do.
---

# The specification

`docs/spec.md` is the one place that says what the mod does. The code follows it.

1. Read `docs/brief.md`.
2. Fill the sections already in `docs/spec.md`:
   - **What the game already does**, so the mod doesn't repeat it.
   - **What this mod adds**, as things a player can see or do.
   - **Rules it keeps**: for example read-only, or no changes to existing recipes.
   - **How the player uses it**: every button, window and setting, and what happens when something is missing or wrong.
   - **Cost**: what runs all the time, and a target. For a small mod, aim for well under 0.1 ms a tick.
   - **Unknowns**: everything you are not sure the game does. Be honest here; `mod-probe` answers them.
   - **Milestones**: three to five steps. Each ends in something the person can see, with a "done when" that can be checked.
   - **Known limits.**
   - **Progress**: leave it empty. `mod-build` fills it.
3. The first milestone is the smallest thing that works from start to end.
4. Read it to the person in plain words, one section at a time. Ask what they would change.

**A spec holds only the current design.** When something changes, rewrite the section. Don't keep old versions or a list of changes; Git has those.

**Done when** the person approves: `python tools/modkit.py approve spec "..."`. A later change needs their word again, except in Unknowns and Progress: those are records of what was found and done. Then use `mod-probe`, or `mod-build` if nothing is unknown.
