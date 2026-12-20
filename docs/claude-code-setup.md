# Finishing setup in Claude Code

This repo was scaffolded from a Claude chat. The remaining steps need a shell on Windows, your GitHub login and the game, so they run in Claude Code.

## 1. Open the project in Claude Code

1. In the Claude desktop app, open the **Code** tab.
2. Set **Runs on** to **Local** and choose this folder: `C:\Projects\Mods\Into the Radius\LongerOilSpray`.
3. Claude Code reads `CLAUDE.md`, `.claude/rules/` and `.claude/skills/` from the folder automatically. The rules and skills start out parked in `bootstrap/` (step 3 below moves them), so restart the session after that step to load them.

## 2. Install the Superpowers plugin

LootMap used the Superpowers workflow in Cursor (brainstorm, spec, plan, subagent-driven execution). The same plugin is in Anthropic's official plugin marketplace. In the Code tab, type `/plugin install superpowers@claude-plugins-official` (or find it from the **+** menu under plugins) and install it at **user** scope so every project gets it. The git rule in `.claude/rules/git-workflow.md` already tells Claude to use branches instead of the worktrees Superpowers sometimes suggests.

## 3. Paste this as the first message

```text
Finish setting up this repo. Read CLAUDE.md and docs/dev-setup.md first.

0. Follow bootstrap/README.md to move the parked .claude, .vscode and .github files into place and delete bootstrap/. Then re-read CLAUDE.md's referenced rules and skills.
1. Check git, gh (and `gh auth status`), and lua are installed; tell me what's missing and how to install it.
2. Run scripts\Setup-DevEnvironment.ps1 -SeedTypesFrom ..\LootMap\types and confirm types\ and ue4ss-shared\ resolve. Check local.paths.psd1 points at my LuaMods folder (LootMap's local.paths.psd1 has the right game path).
3. Run scripts\Test-Scaling.ps1.
4. git init on main, make the initial commit, then ask me before creating a public GitHub repo JoeKnome/ITR-LongerOilSpray with gh and pushing.
5. Then use the in-game-check skill to run the probe described in docs/design.md.
```

## 4. Optional: personal (all-project) setup

- Copy `.claude/rules/git-workflow.md` to `%USERPROFILE%\.claude\rules\` if you want the branch-and-squash workflow in every project, not just this one. Keep it in the repo too so it's versioned with the mod.
- LootMap still has its Cursor files. To bring it over later, ask Claude Code in LootMap to port `.cursor/rules/*.mdc` the same way (CLAUDE.md + `.claude/rules/`), and to switch its `types` folder to the shared junction.
