# Brainrot Royale: notes for Claude

- Roblox game, real-time 1v1 tower battle with original brainrot characters. Resource is "Aura".
- Owner is a beginner and writes Dutch: README and user-facing explanations in Dutch, code and code comments may be Dutch or English (keep consistent per file).
- Partially managed Rojo project: only `src/server`, `src/client`, `src/shared` are synced (see `default.project.json`). Workspace, Lighting, StarterGui UI art and models live in the Roblox place, not in Git.
- Tools pinned in `rokit.toml` (Rojo, Selene, StyLua). Format with StyLua (`stylua.toml`), lint with Selene (`std = "roblox"`).
- Use `.luau` files with `--!strict` where practical. `*.server.luau` = Script, `*.client.luau` = LocalScript, plain `.luau` = ModuleScript.
- Phase 0 placeholders: `src/client/Main.client.luau` shows a "Rojo werkt!" label; remove it when phase 1 starts.
