#!/bin/bash
# Makes the website's pictures again after changing the art. Needs Python with Pillow, for WebP.
set -euo pipefail
cd "$(dirname "$0")/.."
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT
KUDZU_SITE="$TMP" swift test --filter WebsitePictures
mkdir -p site/art
python3 - "$TMP" site/art <<'PY'
import glob, os, sys
from concurrent.futures import ThreadPoolExecutor
from PIL import Image

def convert(path):
    name = os.path.splitext(os.path.basename(path))[0]
    Image.open(path).save(f"{sys.argv[2]}/{name}.webp", quality=80, method=4)

with ThreadPoolExecutor(4) as pool:
    list(pool.map(convert, glob.glob(sys.argv[1] + "/*.png")))
PY
du -h site/art/*
