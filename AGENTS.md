# Codex project guidance

Read [CLAUDE.md](CLAUDE.md) first. It contains the project rules, Studio workflow, save safeguards and mandatory checks. Use it as the single reference for both Roblox places.

- Edit game scripts in `src/` through Rojo. Oleg clicks Connect in Studio.
- Follow the sections on proportionate UI validation and critical UI quality review. Reuse valid Play evidence for unchanged behavior. Use TestSave for data tests, review Output and remove temporary flags.
- After each verified package, commit the intended files and push the current branch to GitHub as described under **Git workflow**. Oleg has authorized this routine. Check the remote SHA and the corresponding Actions run.
- Oleg alone publishes the Roblox places. Never publish from Studio, an API or CI.
