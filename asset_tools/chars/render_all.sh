#!/bin/sh
HERE="$(cd "$(dirname "$0")" && pwd)"
GAME="${TB_GODOT_DIR:-$HERE/../../game}"
GODOT="${GODOT:-godot}"
# render_all.sh male|female  -> tiles in chunks (parallel) then montage
cd "$HERE"
G=$1; O=${TB_SHOTS:-$HERE/renders/uniforms}
VIEWS=${2:-front,34,walk}
R=$(python3 -c "import sys;sys.path.insert(0,'.');import uniforms_catalog as c;print(' '.join(c.OUTFITS))")
set -- $R
i=0; chunks=""; cur=""
for r in "$@"; do cur="$cur,$r"; i=$((i+1)); if [ $i -eq 6 ]; then chunks="$chunks ${cur#,}"; cur=""; i=0; fi; done
[ -n "$cur" ] && chunks="$chunks ${cur#,}"
for c in $chunks; do (timeout 115 blender -b out/char_$G.blend --python render_uniforms.py -- $G $O $c $VIEWS 2>&1 | grep -E "ROLE|Traceback|Error" ) & done
wait
