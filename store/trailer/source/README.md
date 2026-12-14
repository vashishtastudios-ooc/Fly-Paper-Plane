# Trailer sources

The finished videos stay local (`*.mp4` is ignored by git).

1. Copy the `.gd` and `.tscn` files here into `res://tools/` (temporary, delete again afterwards).
2. `shots.py` writes `shots.json`: every camera move.
3. Run `res://tools/film.tscn` with `--fixed-fps 360` and user args `--size=1920x1080 --sub=6 --out=<clips>`
   (`--only=a,b` films single shots). Use a separate user folder so the player's saves are not touched.
4. `edl.py` is the cut list, `music.py` makes the soundtrack, `comp.py <out.mp4> [cut numbers]` builds the edit.

The Python scripts expect their working folder at `F:/ppp_trailer`.
