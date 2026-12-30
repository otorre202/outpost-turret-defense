# Knife takedowns

Both bodies, the knife, his rifle and the camera of the five takedowns, made with Blender's Python (`pip install bpy scipy pillow`).

- `t_breaker.py`, `t_widow.py`, `t_ghost.py`, `t_vault.py`, `t_throw.py`: the takes. Everything is a key: hips, feet and hands as places (in the world or on the other body), chest and head as turns, the shots, slow motion, events.
- `anim.py`: planted feet, limbs that reach their keys, springs, the blade that lines up with the wound.
- `python3 go.py t_ghost` draws a sheet, `python3 go.py t_ghost video` a film. `stage.py` holds the paths of the two models.
- `python3 bake.py ../../src/common/Config/KnifeMotion.luau` writes what the game plays. `tests/KnifeRules.spec.luau` checks it.
