# Instructions for GitHub Copilot

Read [AGENTS.md](../AGENTS.md) in the project folder before you do anything, and follow it: it holds all the rules. The skills it names are in `.github/skills`.

- Never guess a Factorio API name: look it up with `python tools/modkit.py api`.
- After every change run `python tools/modkit.py check`, then `test`.
- Never write to the person's Factorio folder, and never weaken a test to make it pass.
