#!/usr/bin/env python3
"""Local preview of a design's GDS -> designs/<d>/build/img/gds_preview.png

    python tools/c2v_gds.py <design> [--gds PATH] [--size 1600]

Uses the `klayout` Python package (pip install klayout). Reads
build/out/<d>.gds.gz (from `c2v pull <d> --out`) or --gds. The picture
shows the kit's cell layouts: keep it local, never publish it.
"""
import argparse
import gzip
import os
import shutil
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    ap.add_argument("design")
    ap.add_argument("--gds")
    ap.add_argument("--size", type=int, default=1600)
    a = ap.parse_args()
    b = os.path.join(ROOT, "designs", a.design, "build")
    src = a.gds or os.path.join(b, "out", a.design + ".gds.gz")
    if not os.path.exists(src):
        sys.exit("no %s - run: bin/c2v pull %s --out" % (src, a.design))
    try:
        import klayout.lay as lay
    except ImportError:
        sys.exit("needs the klayout package: pip install klayout")
    path = src
    if src.endswith(".gz"):
        tmp = tempfile.NamedTemporaryFile(suffix=".gds", delete=False)
        with gzip.open(src, "rb") as fh:
            shutil.copyfileobj(fh, tmp)
        tmp.close()
        path = tmp.name
    view = lay.LayoutView()
    view.load_layout(path, True)
    view.max_hier()
    view.zoom_fit()
    os.makedirs(os.path.join(b, "img"), exist_ok=True)
    out = os.path.join(b, "img", "gds_preview.png")
    view.save_image(out, a.size, a.size)
    if path != src:
        os.unlink(path)
    print("wrote " + os.path.relpath(out, ROOT))


if __name__ == "__main__":
    main()
