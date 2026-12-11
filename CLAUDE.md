# Brainrot Royale: notes for Claude

- Roblox game, real-time 1v1 tower battle with original brainrot characters. Resource is "Aura".
- Owner is a beginner and writes Dutch: README and user-facing explanations in Dutch, code and code comments may be Dutch or English (keep consistent per file).
- Partially managed Rojo project: only `src/server`, `src/client`, `src/shared` are synced (see `default.project.json`). Workspace, Lighting, StarterGui UI art and models live in the Roblox place, not in Git.
- Tools pinned in `rokit.toml` (Rojo, Selene, StyLua). Format with StyLua (`stylua.toml`), lint with Selene (`std = "roblox"`).
- Use `.luau` files with `--!strict` where practical. `*.server.luau` = Script, `*.client.luau` = LocalScript, plain `.luau` = ModuleScript.
- Phase 1 (battle vs bot) architecture: server-authoritative data simulation at 10 Hz (`src/server/Battle.luau`, `Combat.luau`, `Bot.luau`), arena parts built on the client by `src/client/ArenaBuilder.luau` (server builds no parts: StreamingEnabled streams nothing without a character), troop looks in `CharacterModels.luau`, snapshots sent to the client via RemoteEvents (`src/shared/Net.luau`). The client only renders (`BattleRenderer`), shows UI (`BattleUI`) and sends "play card X at tile (x, y)" (`Placement`). Units/towers are plain data in tile coordinates (18 x 32, see `ArenaLayout`); all card stats live in `src/shared/Cards.luau`, match settings in `GameConfig`.
- Card names and creature concepts must stay original (no lookalikes or near-names of existing brainrot memes).
