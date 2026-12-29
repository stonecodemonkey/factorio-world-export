# When something goes wrong

Paste the message to your assistant first. If that doesn't help:

| You see | Do this |
| --- | --- |
| `python` isn't recognized, or the Microsoft Store opens | Install Python from python.org and tick "Add python.exe to PATH". Then open a **new** terminal |
| `git` isn't recognized | Install Git from git-scm.com, then open a new terminal |
| Factorio wasn't found | `python tools/modkit.py doctor --factorio "D:\Games\Factorio"`, with the folder that holds `bin` and `data` |
| Factorio is too old | Update it. The hidden tests need 2.1.24 or newer |
| "check is out of date" | Something changed since it passed. Run `check` and `test` again |
| "these names may become public" | See below |
| "timed out" | The mod has a loop that never ends, or a test waits for something that never happens |
| "the game stopped before the tests reported" | The mod or a test has an error. The lines below the message name the file and line |
| "The hidden game talked to Steam" | Stop using the kit and report it. This should never happen |
| "Your mods folder already has ..." | You put a copy there yourself. Move it away, then install again |
| The assistant can't start Factorio | Some assistants run commands in a locked room. Allow the command when it asks, or run it yourself in a terminal and paste the result |
| The assistant says it is done, but nothing was tested | Ask it to run `python tools/modkit.py status` and show you |
| The assistant goes round in circles | Start a new chat. Say: "Read AGENTS.md and run status" |

## The commits show a name or address you don't want public

Do this before the project is published. Afterwards, others may already have a copy. In the mod's folder, with everything committed:

```
git config user.name "your-nickname"
git config user.email "your-no-reply-address"
git rebase --root --exec "git commit --amend --no-edit --allow-empty --reset-author"
```

This writes every commit again with the new name and today's date. Tags keep the old commits, so make them again. Run `python tools/modkit.py status` afterwards: the old name must be gone.

## More to look at

The full log of a hidden run is in `.modkit/game/<run>/factorio-current.log`.
