# Knife takedowns

Both bodies, the knife, his rifle and the camera of the five takedowns, made with Blender's Python (`pip install bpy scipy pillow torch`).

- `t_breaker.py`, `t_widow.py`, `t_ghost.py`, `t_vault.py`, `t_throw.py`: the takes. Everything is a key: hips, feet and hands as places (in the world or on the other body), chest and head as turns, the shots, slow motion, events.
- `anim.py`: planted feet, limbs that reach their keys, springs, the blade that lines up with the wound.
- `solve.py`: keeps arms, legs and bodies out of each other, with the real sizes of the suits and the armor (`boxes.py`). It turns elbows and knees and moves bodies a little; what holds, stands or stabs stays where it is. About two and a half minutes for a changed take, kept in `/tmp` after that. `solve.report(take)` says what is still inside what. Legs that are keyed crossed, or two bodies in the same place, it cannot repair: move the keys.
- `FASTER` in `anim.py` speeds up all takes at once.
- `python3 go.py t_ghost` draws a sheet, `python3 go.py t_ghost video` a film (the first number on a picture is the second on the screen, the second the moment of the story: `pace` maps one to the other, `cam` is the one shot). `stage.py` holds the paths of the two models.
- `python3 bake.py ../../src/common/Config/KnifeMotion` writes what the game plays. `tests/KnifeRules.spec.luau` checks it.
