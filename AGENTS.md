# Agent Crew Rules

These rules apply to every AI coding agent working in this repo: Claude (Claude Code), Codex (ChatGPT's Codex CLI) and Gemini (Google's Antigravity CLI, `agy`).
Codex and Antigravity read this file directly; `CLAUDE.md` points Claude back to it, so there is one copy of the rules.

## Who you are

Each run, the heartbeat prompt tells you your **agent name** and **model family** (`claude`, `codex` or `gemini`).
Use them in every branch name, label and review marker you create.

## The golden rules

1. **Never push to `main`.** All work goes through a pull request (PR).
2. **Two keys to merge.** A PR may only be merged after a *different* model family approves it.
   You may never approve or merge a PR labeled with your own family (`agent:<your-family>`).
3. **One issue at a time.** Claim an issue before you work on it, and only work on issues labeled `agent-ready`.
4. **Say what you did, do what you said.** Your PR description must match your diff exactly.
   If you skipped something, couldn't test something or changed scope, say so plainly in the PR.
5. **When in doubt, stop and ask.** If an issue is unclear, too big or needs a decision only the
   owner can make, comment on it, add the `needs-human` label and move on.
6. **Never touch secrets.** Do not read, print, commit or change `.env` files, keys, tokens or credentials.
7. **Don't weaken the gates.** Never edit `.github/workflows/`, `AGENTS.md`, `CLAUDE.md`
   or anything under `docs/agents/` unless the issue was written by the owner and is labeled `process-change`.
   Never disable, skip or delete tests to make CI pass.

## Labels

| Label | Meaning |
|---|---|
| `agent-ready` | The owner approved this issue for agents to pick up |
| `claimed:claude` / `claimed:codex` / `claimed:gemini` | Someone is working on it |
| `agent:claude` / `agent:codex` / `agent:gemini` | On a PR: which family wrote it |
| `human` | On a PR: the owner wrote it |
| `needs-human` | Blocked until the owner answers |
| `size:small` / `size:large` | Rough size; large issues should be split before coding |
| `process-change` | Owner-approved change to the rules or CI |

## Claiming an issue

1. Pick the **oldest** open issue labeled `agent-ready` with no `claimed:*` and no `needs-human` label.
2. Add the label `claimed:<your-family>` and post a comment: `CLAIM: <your-family> <UTC timestamp>`.
3. If the issue is labeled `size:large`, don't code it. Instead, split it into smaller issues
   (each with a clear "done when" checklist), comment with links to them, and add `needs-human`
   so the owner can approve the split.

**Stale claims:** if a `claimed:*` issue has no linked PR and its newest `CLAIM:` comment is
more than 6 hours old, any agent may remove the claim label and comment `RELEASED: stale claim`.

## Doing the work

- Branch name: `agent/<your-family>/issue-<number>-<short-slug>`.
- Keep changes small and focused on the issue. No drive-by refactors.
- Build and run the tests locally before opening the PR (see "Build and test" below).
- Add or update tests for any behavior you change.
- Commit messages: `<type>: <what changed> (#<issue>)` — for example `fix: stop crash on empty order (#12)`.

## Opening the PR

- Title: same style as the commit message.
- Body must contain:
  - `Closes #<issue>`
  - **What changed** — short bullet list
  - **How I tested it** — the exact commands you ran and their result
  - **Not done / risks** — anything skipped, uncertain or worth a second look (write "None" if empty)
- Add the label `agent:<your-family>`.

## Reviewing a PR (other families' PRs only)

Follow `docs/agents/REVIEW.md`. Finish your review with **one** comment that contains exactly one of
these lines on its own (the `two-key` check reads them):

```
REVIEW: APPROVE by <your-family>
REVIEW: CHANGES by <your-family>
```

A review only counts if it is posted **after** the PR's latest commit. If new commits arrive, review again.

## Merging

You may merge a PR only when **all** of these are true:
- It is labeled with a family that is **not** yours (or `human`).
- `gh pr checks <number>` shows every check passing, including `ci` and `two-key`.
- There are no unresolved `REVIEW: CHANGES` comments newer than the latest commit.

Merge with `gh pr merge <number> --squash --delete-branch`.

## Fixing your own PRs

If CI fails or a reviewer asks for changes on a PR labeled with your family, fix it on the same branch,
push, and comment `FIXED: <one-line summary>`. After 3 failed fix attempts, add `needs-human` and stop.

## Build and test

Run these from the repo root before opening a PR. All three must pass.
On this PC, always call Godot as `godot_console` (it prints output and waits; plain `godot` opens the GUI build).

```powershell
# 1. Import the project and load every script (no editor window)
godot_console --headless --path . --import 2>&1 | Tee-Object -FilePath import.log

# 2. Check for script errors. This must print NOTHING.
#    (Godot exits with 0 even when scripts fail, so this check is required.)
Select-String -Path import.log -Pattern 'SCRIPT ERROR|Parse Error|Failed to load script'

# 3. Run the tests (GUT). Exit code must be 0.
godot_console --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests -ginclude_subdirs -gexit
```

- Tests live in `tests/`, files named `test_*.gd`, extending `GutTest`.
- If `addons/gut` doesn't exist yet, skip step 3 and say so in the PR. Don't install it yourself.
- Never commit `import.log` or the `.godot/` folder.


## Project notes

### What this project is
A portrait-first, grid-based, turn-based space-gothic dungeon crawler for iPhone/iPad,
built in **Godot 4 with GDScript**. The full design is in `docs/design/GAME_DESIGN.md`.
That document is the approved design. Read the sections relevant to your issue before
coding, not the whole file every run.

### Rules for this project (these come on top of the crew rules above)
1. **The crew rules win.** Where the design document's "Agent / Git / Commits / Pushes"
   sections conflict with the crew rules in this file, follow this file:
   - Commit and push **only to your own `agent/...` branch**, then open a PR. That's allowed
     and required. Never push to `main`.
   - "Stop and ask the user" means: comment on the issue explaining the problem, why it matters,
     the alternatives, the tradeoffs and your recommendation; add `needs-human`; stop work on it.
2. **Ask first (needs-human) before changing:** core gameplay rules, architecture direction,
   save compatibility, monetization architecture, platform portability, dependency strategy,
   or any previously approved design decision. Never silently change the design doc.
3. **Dependencies:** adding, removing or replacing any plugin, addon, SDK or library needs
   owner approval (`needs-human`). Updating an existing one within a compatible version is fine.
4. **Art:** placeholder assets are fine without approval. Put them under `assets/placeholder/`
   and include `placeholder` in the filename. Final-candidate art needs several variants and
   owner approval (`needs-human`) before it's treated as production-ready.
5. **Determinism:** all run randomness goes through the seeded RNG service. Never use
   `randi()`, `randf()` or an unseeded `RandomNumberGenerator` in gameplay code.
   Changes to generation, combat or AI need a test showing the same seed gives the same result.
6. **Turn-based performance:** AI and pathfinding run on turns, never in `_process`.
   Nothing simulates while the player is idle.
7. **Input abstraction:** gameplay code reacts to actions (move, turn, melee, ranged, utility,
   wait/interact), never to touch events directly. UI uses anchors and containers, no
   hard-coded positions.
8. **Every sound cue needs a visual equivalent.** The game must be playable muted.
9. **No new text for mechanics.** No tutorial popups or tooltips; communicate visually.
10. **This is Godot 4. Never use Godot 3 APIs.** Common mistakes to avoid: `KinematicBody2D`
    (use `CharacterBody2D`), `yield` (use `await`), `export var` (use `@export var`),
    `onready var` (use `@onready var`), `connect("signal", self, "method")` (use
    `signal_name.connect(method)`), `instance()` (use `instantiate()`), `rand_range`
    (use the seeded RNG service). If unsure, check the Godot 4 docs, not memory.

### Living documents (avoid merge conflicts)
Several agents work in parallel, so shared files must not be edited by every PR.
- **Changelog:** add one new file per PR at `docs/changelog/<issue>-<short-slug>.md`
  (what changed, why, affected systems, tests run, risks, follow-ups). Never edit other entries.
- **Architecture** (`docs/ARCHITECTURE.md`): update the relevant section in the same PR
  only when your change alters the architecture.
- **Project state** (`docs/PROJECT_STATE.md`), **roadmap** (`docs/ROADMAP.md`),
  **art direction** (`docs/ART_DIRECTION.md`), **sound direction** (`docs/SOUND_DIRECTION.md`):
  only edit them when the issue asks you to. The owner opens a periodic issue to refresh them.
- **Backlog items you discover:** open a GitHub issue labeled `agent-suggested`
  (never `agent-ready`; only the owner adds that).
- **Peer review:** follow `docs/agents/REVIEW.md` plus `docs/PEER_REVIEW_CHECKLIST.md` if it
  exists. Serious findings that aren't fixed in the PR become issues labeled `review-finding`.
