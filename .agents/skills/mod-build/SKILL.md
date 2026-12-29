---
name: mod-build
description: Build one milestone of a Factorio mod, with tests first. Use when the spec is approved and there is a milestone to build, or when the person asks for a feature that is in the spec.
---

# Build one milestone

Work on one milestone at a time, in the order of the spec.

1. Tell the person in one or two sentences what this milestone gives them.
2. Write its tests first (`docs/kit/testing.md`). Run them and see them fail for the right reason.
3. Write the smallest code that passes. Look up every API name before you use it.
4. Run `python tools/modkit.py check`, then `python tools/modkit.py test`. Fix the cause of a failure, never the test.
5. If something can be seen, add a scene in `tests/scenes`.
6. End with **Your turn**: numbered steps to see it with `python tools/modkit.py look <scene>`, what they should see, and one question about how it feels.
7. When they are happy, write it in section 9 of the spec, Progress: the milestone, the date, what was tested, what was measured and what nobody has tried yet. Offer to commit.
8. **Before the first commit**, show them the name and address that `python tools/modkit.py status` prints. Everyone can read them if the project is ever published. If they agree: `python tools/modkit.py approve identity "..."`. If not, change them first (`docs/kit/troubleshooting.md`).

In the first milestone, replace the template's example item, script, texts and tests. Nothing of the example may stay in the mod.

If the person asks for something that isn't in the spec, say so. Small and fitting: add it to the spec and build it. Large: put it under later milestones and finish this one first.

If the same thing fails three times, stop changing code. Read `.modkit/game/<run>/factorio-current.log`, say what you know and don't know, and use `mod-probe`.

**Done when** the tests pass and the person has seen it work. After the last milestone, use `mod-review`.
