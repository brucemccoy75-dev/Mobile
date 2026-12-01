# Blender asset pipeline plan

Target: use [EL4CTEO/blender-skills](https://github.com/EL4CTEO/blender-skills) plus headless Blender to produce
3D assets for the two games deployed from this repo (Re-RPG, a Phaser 2D roguelike, and Poker Night at Dave's,
a three.js 3D game), and to have a local LLM run those builds from written documentation.

Status of this document: plan only. Nothing has been installed on your machine yet. Everything in section 1
was verified inside the cloud container during this session.

---

## 1. What was verified

| Check | Result |
|---|---|
| blender-skills repo | v1.3.4 (2026-11-27), MIT, 28 skills, 79 headless tests, CI runs on Blender 5.2.3 and 5.3.0 |
| Blender requirement | 5.2 LTS or newer. Latest downloads: 5.2.5 (LTS) and 5.3.0 |
| Blender 5.3.0 headless, CPU only, no GPU | Starts, Rigify / FBX / glTF add-ons present |
| Skill validator | OK (all SKILL.md files 1.2k to 1.9k tokens each) |
| Test suite with `BAS_SKIP_GPU=1` | 74 passed, 0 failed, 5 skipped (the 5 need a GPU/EGL context: EEVEE, Workbench review renders, camera tracking) |
| End-to-end pilot (`pilot/run.sh`) | Poker chip blockout, UVs, boolean/bevel stack, PBR material, QA pass, LOD chain, web GLB export: 5 seconds total |
| Pilot output | `pilot/SM_PokerChip.glb`: 56 KB, 2,684 tris, 1 material, meshopt compressed, within the `web` budget |
| Review contact sheet (`review_shots.py`) | Failed in the container only because there is no `libEGL` / GPU. Works on a normal desktop |

Takeaways: the scripts are solid and deterministic, every step returns JSON, and the whole pipeline runs
without a GPU except renders. Renders (sprites, turntables, review sheets, video) need your machine's GPU
or at least a working OpenGL/EGL stack.

---

## 2. What the games need from this

**Poker Night (three.js, `poker/`)**: real 3D props as GLB. Chips, cards, card shoe, dealer button, drinks,
ashtrays, table, chairs, room dressing. The `web` export preset (GLB + meshopt + WebP, optional KTX2) is
exactly the three.js path. Budgets from the `blender-game-optimization` skill for web: hero ≤ 30k tris,
props 1 to 10k tris, 1 to 2 materials, 2k textures, GLB ≤ 2 to 5 MB. Characters at the table are 2D
portraits today; 3D characters are a stretch goal (see quality section).

**Re-RPG (Phaser 2D, `art/`)**: no runtime 3D. The useful path is pre-rendered sprites: model once,
render 8 directions / walk cycles with `toon_setup.py` (cel shading + outlines) and `render_batch.py` at
1x and 2x, then pack into Phaser atlases. This matches the existing `@2x` PNG convention in `art/c/`.

**Video**: trailers, the poker intro (`poker/intro.mp4` exists), store screenshots. Turntables,
mood/weather shots, VSE assembly all have skills.

---

## 3. Install list

| Component | Purpose | Version / source | Required |
|---|---|---|---|
| Blender | engine | 5.3.0 (or 5.2.5 LTS for max stability). `https://download.blender.org/release/Blender5.3/` | yes |
| blender-skills | skills + scripts | `git clone https://github.com/EL4CTEO/blender-skills`, pin tag `v1.3.4` | yes |
| Python 3.9+ on the host | `run_in_blender.py` launcher (no bpy needed) | system Python | yes |
| GPU driver + OpenGL/EGL | EEVEE, Workbench, review sheets, Cycles GPU | NVIDIA / AMD / Apple | for renders |
| Node 18+ and `@gltf-transform/cli` | KTX2 texture compression, GLB inspection | `npm i -g @gltf-transform/cli` | optional |
| `uv` + `blender-mcp` | live Blender sessions driven over MCP (optional second mode) | `uvx blender-mcp` + Blender add-on | optional |
| Agent harness for the local LLM | something that can run a shell and read the skills | see section 5 | yes |
| ffmpeg | not needed, Blender bundles its own encoder for MP4 | - | no |

### 3.1 Blender install commands

Linux:
```bash
mkdir -p ~/blender && cd ~/blender
curl -L -o blender.tar.xz https://download.blender.org/release/Blender5.3/blender-5.3.0-linux-x64.tar.xz
tar -xJf blender.tar.xz --strip-components=1 && rm blender.tar.xz
sudo apt-get install -y libxi6 libxkbcommon0 libxxf86vm1 libxfixes3 libxrender1 libgl1 libegl1 libsm6
echo 'export BLENDER_EXE=$HOME/blender/blender' >> ~/.bashrc
~/blender/blender -b --version
```

Windows (PowerShell): install `blender-5.3.0-windows-x64.msi`, then
`setx BLENDER_EXE "C:\Program Files\Blender Foundation\Blender 5.3\blender.exe"`.
Use PowerShell rather than Git Bash for the scripts (the core skill documents an MSYS path-rewrite trap).

macOS (Apple silicon): install `blender-5.3.0-macos-arm64.dmg`, then
`export BLENDER_EXE=/Applications/Blender.app/Contents/MacOS/Blender`.

### 3.2 Skills install and verification

```bash
git clone https://github.com/EL4CTEO/blender-skills ~/blender-skills
cd ~/blender-skills && git checkout v1.3.4
./install/install.sh --agent all          # symlinks into ~/.claude/skills and ~/.agents/skills etc.
python tools/validate_skills.py
BAS_SKIP_GPU=0 python tools/run_tests.py   # expect 79 passed on a machine with a GPU
python skills/blender-core/scripts/run_in_blender.py skills/blender-core/scripts/env_report.py
```

The last command prints the JSON environment report (version, engines, GPU devices). Keep that output; the
local-LLM docs reference it as the "first call in every session".

---

## 4. Phases

| Phase | Work | Effort | Done when |
|---|---|---|---|
| 1. Install and verify | Section 3 on your machine | half a day | 79/79 tests pass, `pilot/run.sh` produces a GLB and `review.png` |
| 2. Source repo layout | Create a source folder/repo (not this deploy branch): `assets/src/*.blend`, `assets/textures/`, `assets/export/`, `jobs/`, `docs/llm/` | 1 hour | first commit |
| 3. Local LLM harness + docs | Pick harness (section 5), write the doc set (section 6), run the pilot job through the local model | 1 to 2 days | the local model completes `jobs/poker_chip.json` unattended |
| 4. Pilot assets | Poker: chip set, card deck, dealer button, card shoe. Re-RPG: one enemy as an 8-direction toon sprite sheet | 2 to 3 days | assets pass QA, load in three.js / Phaser |
| 5. Game integration | three.js `GLTFLoader` + `MeshoptDecoder` (and `KTX2Loader` if KTX2 is used), `NeutralToneMapping` to match Blender's Khronos PBR Neutral view; Phaser atlas packing for sprites | 1 day | props visible in the poker scene on a phone |
| 6. Scale out | `batch_process.py` over the asset library, QA gate in CI (the repo's `ci.yml` is a working recipe), nightly re-export | ongoing | CI fails when an asset fails QA or exceeds budget |

---

## 5. Local LLM: how it executes Blender builds

Two execution modes exist in the skills. Both are documented, but the plan standardizes on the first.

**Headless mode (default)**: the model runs shell commands of the form
`python <skills>/blender-core/scripts/run_in_blender.py --blend F.blend <skill>/scripts/x.py -- --flags`.
Each call starts a fresh Blender, runs one script, prints one JSON line, exits. This is the right mode for
a local model: stateless, no UI, every result is parseable, failures are isolated to one step.

**Live mode (optional)**: `blender-mcp` connects an agent to a running Blender over MCP, with `look`
(viewport screenshots) and `generate_3d` (external mesh generation). Only worth adding once the headless
flow works and only if your harness speaks MCP.

Harness options (assumption: your local model is served by Ollama or LM Studio over an OpenAI-compatible
endpoint):

| Option | Fit | Notes |
|---|---|---|
| **A. Job runner (recommended first)** | small to mid models (7B to 32B) | A tiny `run_job.py` executes a JSON job spec step by step, stops on `pass: false` or `ok: false`, and hands the model only the failing step's JSON. The model's job is to pick a job, fill parameters, and react to failures. Most reliable, smallest context. |
| **B. Agent CLI with skills** | 30B+ models with tool calling | OpenCode or Codex CLI pointed at the local endpoint. They read `~/.agents/skills`, which the installer already populates. The model reads `blender-core/SKILL.md` and drives scripts itself. Flexible, but small models drift and break the "run scripts, don't read them" rule. |
| **C. blender-mcp live** | frontier-class models | Adds `look` and `generate_3d`. Needs the MCP add-on in Blender and an MCP-capable harness. |

Plan: build A, keep B as the upgrade path for a stronger model, and leave C for later.

---

## 6. Documentation for the local model (deliverables of phase 3)

All files live in `docs/llm/` of the source repo. They are written for a model, so they are short,
prescriptive, and contain exact commands and expected JSON keys. Target sizes keep the whole set under
roughly 6k tokens so it fits a small context window alongside a job.

| File | Contents | Size target |
|---|---|---|
| `00_SYSTEM_PROMPT.md` | Role, the five rules (run scripts not code, one step per call, parse JSON, stop on `pass:false`, never ship without QA), paths (`BLENDER_EXE`, `SKILLS_DIR`, `ASSETS_DIR`) | ≤ 600 tokens |
| `01_RUNBOOK.md` | The canonical step order for a web prop and for a sprite render, each step as one command plus the JSON keys that mean success. Derived from `pilot/run.sh` and recipe 1 and 7 of `blender-workflow-recipes` | ≤ 1,500 tokens |
| `02_JOB_SPEC.md` | The JSON job contract: `name`, `blend`, `steps[]` (`script`, `args`, `expect` such as `{"pass": true}` or `{"budget.pass": true}`), `outputs[]`. Example: `jobs/poker_chip.json` | ≤ 800 tokens |
| `03_RECIPES/prop_web.md`, `sprite_sheet.md`, `turntable_video.md`, `cleanup_imported_mesh.md` | One page each. Which job to use, which parameters to change for a new asset, which gates apply | ≤ 500 tokens each |
| `04_ERRORS.md` | Error string → fix table. Seeded from the QA skill's findings table (`zfighting`, `floating`, `ngons`, `inside_out_islands`, unapplied scale...) plus launcher errors (`Blender not found; set BLENDER_EXE`, missing `libEGL`, `returncode -6`) | ≤ 1,000 tokens |
| `05_BUDGETS.md` | Poker web budgets (tris, materials, texture size, GLB size) and Re-RPG sprite specs (frame size at 1x/2x, directions, fps, padding, naming to match `art/c/*.png` and `*@2x.png`) | ≤ 500 tokens |
| `jobs/*.json` + `tools/run_job.py` | Executable examples: `poker_chip.json`, `card_deck.json`, `sprite_enemy.json`, `turntable.json`. The runner prints one JSON summary per job | code, not prose |

Authoring rules for these docs:
- Every command is copy-pasteable with `$BLENDER_EXE` and `$SKILLS_DIR` placeholders only.
- Every step lists the exact JSON field that gates progress. No adjectives.
- Blockout scripts (the only free-form Python a model writes) get a template with real-scale units in
  metres, named objects, cutters in a `Cutters` collection, and the `@@JSON@@` result line, so the model
  fills in dimensions instead of inventing structure. `pilot/blockout.py` is the seed.
- Model tiers are stated up front: 7 to 14B runs jobs and edits parameters; 30B+ may write blockouts;
  anything weaker than 7B should not be used for this.

---

## 7. Quality estimate

Scale of 1 to 10 where 10 is AAA / film quality and 5 is "acceptable in a shipped indie product without
anyone noticing it was generated". Assumes the skills are driven correctly; a strong model (Claude or
similar) versus a local 7 to 32B model is shown separately.

### Games

| Asset type | Strong model | Local 7 to 32B | Notes |
|---|---|---|---|
| Hard-surface props (chips, cards, shoe, table, chairs, bottles) | **6 to 7** | **5 to 6** | Clean topology, correct UVs, baked normals, LODs, correct export: all covered. The ceiling is procedural shapes plus preset/procedural materials; no hand-sculpted or hand-painted detail |
| Stylized / toon low-poly (Re-RPG sprites, cartoon props) | **6 to 7** | **5** | The style forgives simple geometry; cel shading and outlines are a one-call script |
| Environment / room dressing (kits, scatter, terrain) | **5 to 6** | **4** | Fine for backgrounds and set dressing, not for hero architecture |
| Organic characters built from scratch | **3 to 4** | **2** | Modeling creatures/humans procedurally is the weakest link. Rigging, skinning, retarget and export are strong, but need a decent source mesh |
| Characters from an external source mesh (scan, AI generator, purchased) through the cleanup recipe | **6** | **4 to 5** | The skills' sweet spot: cleanup, retopo to budget, bake, rig, QA, export |
| **Overall for your two games** | **6** | **5** | Shippable for mobile web props and sprites with light human touch-up; characters need a source mesh or an artist |

### Video

| Shot type | Strong model | Local 7 to 32B | Notes |
|---|---|---|---|
| Product shots / turntables of props (store pages, trailers) | **7** | **6** | Cycles plus measured PBR values plus AgX or Khronos PBR Neutral: the renderer is a 10, the models cap it |
| Mood / weather shots on an existing scene (rainy night poker room, fog) | **6** | **5** | Scripted sky, fog, puddles, rain, lightning. Reads well; composition is up to you |
| Cinematic shots with animated characters | **3 to 4** | **2 to 3** | Same character bottleneck as games, plus acting and camera work are not scripted |
| Editing / assembly of existing footage (VSE) | **6** | **5** | Utility level: cuts, overlays, encode. Not a creative editor |
| **Overall for video** | **5 to 6** | **4 to 5** | Good at turntables and set-piece mood shots, weak at character storytelling |

What moves the scores up: a source of good meshes (an AI mesh generator via `generate_3d`, Sketchfab/Poly
Haven assets, or a modeler), real texture sets instead of presets, and a human pass on silhouettes. What
moves them down: a local model under about 14B, no GPU (no visual QA), and skipping the QA gate.

---

## 8. Risks and assumptions

- Blender 5.x only. The scripts assume 5.2+ APIs; 4.x is unsupported. Pin 5.3.0 or 5.2.5 per project.
- API drift: 5.4 will land eventually. Pin the skills tag and the Blender version together; upgrade both.
- Renders and visual QA need a GPU or at least a working EGL stack. CPU-only machines can still model,
  UV, bake (Cycles CPU), optimize and export.
- The Mobile repo is a deploy branch (built bundles, no source). The plan assumes a separate source repo
  for the games where `assets/` and `docs/llm/` will live. Point me at it if it exists.
- Your local LLM stack is assumed to be Ollama or LM Studio with an OpenAI-compatible endpoint. The
  job-runner design works with any model that can run shell commands and read JSON.
- `generate_3d` depends on an external service through blender-mcp and is not part of the baseline.

---

## 9. Immediate next steps

1. Run section 3 on your machine and send me the `env_report` JSON and the test summary line.
2. Tell me which local model and server you run (name, size, how it is exposed), and where the game
   source repo is.
3. I write `docs/llm/*`, `jobs/*.json` and `tools/run_job.py` (phase 3), starting from `pilot/`.
4. First real job: the poker chip set, then the card deck.

## Files in this folder

- `PLAN.md`: this document
- `pilot/run.sh`: the verified end-to-end pipeline (set `BLENDER_EXE` and `SKILLS_DIR`)
- `pilot/blockout.py`: blockout seed script (poker chip at real scale with 8 cutters)
- `pilot/chip.blend`: the resulting scene with LOD0 to LOD3
- `pilot/SM_PokerChip.glb`: the exported web asset
