---
name: mod-idea
description: Turn a wish for a Factorio mod into a one-page brief. Use when the person describes a new mod idea, says "I want a mod that...", or docs/brief.md is still empty.
---

# From a wish to a brief

The result is `docs/brief.md`: one page the person agrees with. Write no mod code in this step.

1. **Listen first.** Ask what annoyed them or what they wished for, and in which moment of play. Ask for one concrete example. One question at a time, five at most.
2. **Ask how they will use it.** Make one question of the parts that matter for this idea, in plain words:
   - One save, or several? Should each keep its own things?
   - Alone, or with friends in the same game?
   - With Space Age, without it, or both? Together with other mods?
   - How big is their factory?
   - What should happen the second time they use it, or when what it shows is old?
3. **Say it back** in two sentences. Let them correct you.
4. **Check whether the game already does it.** Many wishes are a setting, a shortcut or a circuit. If so, show them how. That is a good outcome.
5. **Check for existing mods.** Search mods.factorio.com. If you can't search the web, ask the person to search and paste what they find. If a good mod exists, say so plainly and ask what theirs would do differently.
6. **Check that it is possible.** Look up the parts of the API it needs with `python tools/modkit.py api`. Name what isn't possible and offer the nearest thing that is.
7. **Say what kind of change it is.** Some mods show or ease what the game has; others give new powers. Both are fine, but it should be the person's choice, and players will ask.
8. **Cut it down.** Find the smallest version that would already please them. Put the rest under "Not in the first version". Tell them that small mods get finished.
9. **Write the brief**, then compare it with what they said. Everything they asked for is in the first version or under "Not in the first version". Drop nothing in silence.
10. **Read it to them**, and ask whether it is what they meant.

**Done when** the person agrees. Record their words: `python tools/modkit.py approve brief "..."`. Then use `mod-spec`.
