"""Rebuild winter surfaces in a single background Blender session.
blender --background --factory-startup --python-exit-code 1 -P build.py -- output_dir
Also works with Python plus numpy.
"""
import runpy
import sys
from pathlib import Path

if "--" not in sys.argv or sys.argv.index("--") == len(sys.argv)-1:
    raise SystemExit("Pass -- output_dir")
root = Path(sys.argv[sys.argv.index("--")+1]).resolve()
for name in ("timber", "enamel", "powder", "apron"):
    script = Path(__file__).with_name(name+".py")
    sys.argv = [str(script), "--", str(root/name)]
    runpy.run_path(str(script), run_name="__main__")
