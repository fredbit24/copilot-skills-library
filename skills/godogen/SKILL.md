---
name: godogen
description: >
  Build a game autonomously with godogen (github.com/htdt/godogen): publish a thin game repo for an
  engine and follow its runtime manifest to scaffold, generate assets, run and prove the game. Use
  when the user says "godogen", "make/build me a game", "game dev", "autonomous game development",
  "build a Godot / Bevy / Babylon.js / three.js game", "turn this game idea into a project", or asks
  to generate game art/characters/3D models/SFX/voice for a game (the bundled asset-gen skill:
  Qwen-Image, TRELLIS.2, rigged humanoids, Stable Audio, TTS, with paid APIs as fallback). Also use
  to publish a game repo (publish.sh) or to extend/publish a godogen game already started.
  Not for making videos, promos or motion graphics about a game — that is /lemo-opuscar or /onetake.
---

# Godogen

Godogen is a *generator*, not a game and not one skill: `godogen → publish.sh → game repo → the
agent builds the game`. A published repo is deliberately thin — a runtime manifest
(`CLAUDE.md`), a one-page engine guide, and the `asset-gen` skill. The agent scaffolds everything
else from the guide and proves the result from the running game.

Source lives at `~/godogen` (this skill's `scripts/setup.sh` clones/updates it), asset companion at
`~/godogen_assets`. The published game repo is where the work happens.

## 1. Setup

Run `sh "<skill base directory>/scripts/setup.sh"` (add `update` to pull both repos). It prints
`HAVE/MISS` lines for every tool and ends with:

- `GODOGEN=<path>` — the source; use it for every `publish.sh` call.
- `ASSETS=<path|MISSING>` and `ASSETS_MODE=local | docs-only | paid-api | not-installed`.
  `local` = free GPU asset generation is possible; `paid-api` = no NVIDIA GPU on this machine, so
  every asset costs money (Gemini/Grok/Tripo) — confirm spend before the first paid call;
  `docs-only` = the checkout exists but `godogen_assets/setup.sh` has not been run.

Report missing tools in your one round of questions. **Do not install system software** (Godot,
Blender, Chrome, Rust, xvfb) or paid API keys without asking; install Python/npm packages a task
actually needs, into a project venv.

## 2. One round of questions

Ask once, then build: **engine** (table below), the game idea (or point at their spec), 2D vs 3D,
watch-live vs unattended, and asset budget (local vs paid APIs).

| `--engine` | language | user watches | pick for |
| --- | --- | --- | --- |
| `godot` | C# | project / editor | desktop 2D or 3D, fewest surprises unattended (needs .NET SDK) |
| `godot-gdscript` | GDScript | project / editor | a Godot project they'll keep editing (any Godot build) |
| `bevy` | Rust | `cargo run` | code-first ECS, many entities, slowest compiles |
| `babylon` | TypeScript | live URL | browser game using engine systems: physics, GUI, particles |
| `threejs` | TypeScript | live URL | browser game where the look matters: shaders, light bundle |

No preference → `babylon` to steer from anywhere; `godot` for a desktop game. Godot is the natural
2D pick. On this (headless) box, browser engines win for live steering; desktop engines are judged
from the proof video.

## 3. Publish

```
cd "$GODOGEN" && ./publish.sh --engine <engine> --agent claude --out <dir> [--force]
```

Use `--agent claude` under OpenCode — it writes `CLAUDE.md` + `.claude/skills/asset-gen/` into
`<dir>` (the Codex flavor writes `AGENTS.md` + `.agents/skills/`, same content). Then, **read
explicitly** (don't rely on skill auto-discovery):

1. `<dir>/CLAUDE.md` — the runtime manifest: keep durable status in `README.md` (built / left /
   asset table), generate assets with the asset-gen skill, confirm spend before the first paid
   generation, read the engine guide, and judge from the running game.
2. `<dir>/<engine>.md` — the engine guide: stack, project layout, how to run, how to capture.
3. `<dir>/.claude/skills/asset-gen/SKILL.md` — asset TL;DR; its `motion.md` for gameplay-driven
   animation, `api.md` only when paid APIs are needed. It points at `${GODOGEN_ASSETS}` (baked in
   at publish time) — if that path is missing or the tools aren't on PATH, assets go through the
   paid APIs or you ask the user.

`publish.sh` refuses a non-empty target without `--force`; never wipe an existing game repo to
re-publish over the user's work without asking.

## 4. The build loop

- **Scaffold from the guide, not from memory** — the guide encodes the current engine's idioms
  (build-time scene generation for Godot, code-first ECS for Bevy, capture for each).
- **Assets**: one command per task, always `-o <project-path>`, one GPU job at a time, review every
  PNG before building on it, generate a hero asset and derive the rest with image edits. Read the
  part's README before first use.
- **Proof over claims**: judge from the running game (live URL, `cargo run`, Godot project), never
  from a clean compile. If the user hasn't seen it running, end with a 15–20 s recording of the
  game in action and watch it back before calling the work done.
- **Framing decides involvement**: an open-ended brief gets the live game early and checkpoints at
  decisions of taste/scope/cost; a finished spec gets steady non-blocking progress.
- Keep `README.md` in the game repo current: what's built, what's left, asset table.

## 5. Prerequisites by engine

Godot 4 on PATH (`.NET` build + SDK for C#) · Rust/Cargo for Bevy · Node 22.12+ for browser engines
· Chrome/Chromium with hardware WebGL2 for browser capture · ffmpeg + xvfb for desktop capture ·
Python 3 · Blender recommended (headless 3D modeling/animation fallback) · `godogen_assets` +
NVIDIA GPU for free assets · optional `GOOGLE_API_KEY` (Gemini images/TTS, Lyria), `XAI_API_KEY`
(Grok images/sprite video), `TRIPO_API_KEY` (+ `npm i -g tripo-cli`) for paid generation.

Helper scripts ship in `<published repo>/.claude/skills/asset-gen/tools/`
(`asset_gen.py`, `grid_slice.py`, `loop_audio.py`, `rembg_matting.py`); their Python deps live in
`requirements.txt` beside them — install only what a task needs, and note `onnxruntime-gpu` wants
CUDA.
