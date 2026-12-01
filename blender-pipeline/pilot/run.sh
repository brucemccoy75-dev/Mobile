#!/usr/bin/env bash
set -u
export BLENDER_EXE=${BLENDER_EXE:-blender}
S=${SKILLS_DIR:-$HOME/blender-skills/skills}
R="python3 -I $S/blender-core/scripts/run_in_blender.py"
W=$(cd "$(dirname "$0")" && pwd)
B=$W/chip.blend
cd $W
t0=$(date +%s)
step(){ echo; echo "### $1  (+$(( $(date +%s)-t0 ))s)"; }
step blockout;   $R $W/blockout.py -- $B
step uv_pack;    $R --blend $B $S/blender-retopology-uv/scripts/uv_pack.py -- --objects SM_PokerChip --method smart --res 1024 --save $B
step stack;      $R --blend $B $S/blender-hardsurface-modeling/scripts/apply_stack.py -- --objects SM_PokerChip --preset midpoly --cutters Cut0 Cut1 Cut2 Cut3 Cut4 Cut5 Cut6 Cut7 --save $B
step material;   $R --blend $B $S/blender-pbr-materials/scripts/build_pbr_material.py -- --name M_Chip --preset plastic --color 0.8 0.1 0.1 --objects SM_PokerChip --save $B
step qa;         $R --blend $B $S/blender-asset-qa/scripts/qa_check.py -- --objects SM_PokerChip --profile game
step stats;      $R --blend $B $S/blender-game-optimization/scripts/mesh_stats.py -- --objects SM_PokerChip --budget web
step lods;       $R --blend $B $S/blender-game-optimization/scripts/make_lods.py -- --objects SM_PokerChip --rename --save $B
step export;     $R --blend $B $S/blender-export-pipelines/scripts/export_asset.py -- --preset web --objects SM_PokerChip_LOD0 --out $W/SM_PokerChip.glb
step review;     $R --blend $B $S/blender-asset-qa/scripts/review_shots.py -- --objects SM_PokerChip_LOD0 --mode solid --out $W/review.png --res 384
step done; ls -la $W
