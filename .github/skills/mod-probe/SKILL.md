---
name: mod-probe
description: Find out how Factorio really behaves by asking the game, instead of guessing. Use when the spec lists unknowns, when the API documentation is unclear, or when a cost must be measured.
---

# Ask the game

1. Take one unknown from section 6 of `docs/spec.md`. Write it as a question with a clear answer: "Does `products_finished` count bonus crafts?"
2. Look it up first: `python tools/modkit.py api ...`. If that settles it, write the answer down and take the next one.
3. Write a small game test in `tests/game/probe_<topic>.lua` that builds the situation and reports with `t.note`:

   ```lua
   return {
     ["what an idle furnace reports"] = function(t)
       local f = t.surface.create_entity({ name = "stone-furnace", position = { 5, 5 }, force = t.player.force })
       t.after(60, function() t.note("status " .. tostring(f.status)) end)
     end,
   }
   ```

4. Run `python tools/modkit.py test`. Notes are printed under the results.
5. To measure a cost, use `t.measure("what it is", 1000, function() ... end)`. It prints the average time of one run. Timings differ between runs and computers, so run it a few times and treat it as a rough figure.
6. Write the answer in section 6 of the spec, with the game version. That needs no new approval. If an answer changes the plan, tell the person what changes and what the choices are, change the section it belongs to, and ask for their word again. Never hide a change of plan in section 6.
7. Turn a probe the mod depends on into a real test with `t.equal`, so a game update that changes the answer is noticed. Delete the others.

What a hidden game can't tell you is how something looks or feels, or how it behaves with several players. For the look, build a scene and use `python tools/modkit.py look <scene>` with the person.

**Done when** no milestone depends on a guess. Then use `mod-build`.
