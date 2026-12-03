#!/usr/bin/env python3
# palette-blend.py <config root>: writes shaders/palette-blend.frag for PaletteFade,
# with one uniform per role pair (ShaderEffect passes no arrays), and compiles it
import os, subprocess, sys
N = 64
root = sys.argv[1]
os.makedirs(f"{root}/shaders", exist_ok=True)
uni = "\n".join(f"    vec4 n{i};" for i in range(N)) + "\n" + "\n".join(f"    vec4 o{i};" for i in range(N))
look = "\n".join(f"    near(c, n{i}, o{i});" for i in range(N))
frag = f"""#version 440
// PaletteFade's blend; written by support/shaders/palette-blend.py, which also
// compiles it (qsb --qt6). `before` is the window just before a palette swap,
// `after` the window on the first frame after it, `source` the window live.
//
// a pixel whose 3x3 still matches `after` is the same content, only recoloured:
// it crossfades from `before`, exactly as a still laid over the window would,
// text edges and all. one that no longer does moved or changed since the swap,
// and is drawn live, so nothing freezes or doubles. the whole 3x3 must match, or
// a moving photo's pixel that happens to repeat would be crossfaded with
// whatever stood there before.
//
// a changed pixel that is a flat patch of exactly one of the palette's colours
// now (n: the colour now, o: what it was) is background uncovered or redrawn (the
// gaps of a strip sliding by, the card behind a ticking number): it fades from
// that colour's old self like the rest, instead of standing out new. a photo is
// never a flat patch of an exact palette colour, so it is always the photo.
//
// until `after` has landed (armed 0) every pixel counts as unchanged, which on
// that frame they are. colour Behaviors sit the swap out (Theme.paletteSwap), so
// `after` holds the new colours already, not ones still easing in.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {{
    mat4 qt_Matrix;
    float qt_Opacity;
    // 0 the old colours, 1 the new
    float progress;
    // 1 once `after` holds the first frame in the new colours
    float armed;
    // one pixel, in texture coordinates
    vec2 texel;
{uni}
}};
layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D before;
layout(binding = 3) uniform sampler2D after;

float bestD = 1e9;
vec3 bestOld = vec3(0.0);

void near(vec3 c, vec4 n, vec4 o) {{
    vec3 d = c - n.rgb;
    float dd = dot(d, d);
    if (dd < bestD) {{
        bestD = dd;
        bestOld = o.rgb;
    }}
}}

void main() {{
    vec4 now = texture(source, qt_TexCoord0);
    vec4 was = texture(before, qt_TexCoord0);
    float moved = 0.0;
    float rough = 0.0;
    for (int dy = -1; dy <= 1; dy++) {{
        for (int dx = -1; dx <= 1; dx++) {{
            vec2 uv = qt_TexCoord0 + vec2(float(dx), float(dy)) * texel;
            vec4 s = texture(source, uv);
            moved = max(moved, length(s - texture(after, uv)));
            rough = max(rough, length(s - now));
        }}
    }}
    float still = 1.0 - armed * smoothstep(0.004, 0.02, moved);
    vec3 c = now.a > 0.0 ? now.rgb / now.a : vec3(0.0);
{look}
    // within about 1/255 of a palette colour, and flat around it
    float exact = (1.0 - smoothstep(1.5e-5, 4.5e-5, bestD)) * (1.0 - smoothstep(0.004, 0.012, rough));
    vec4 recalled = vec4(mix(bestOld, c, progress) * now.a, now.a);
    vec4 changed = mix(now, recalled, exact);
    fragColor = mix(changed, mix(was, now, progress), still) * qt_Opacity;
}}
"""
p = f"{root}/shaders/palette-blend.frag"
open(p, "w").write(frag)
subprocess.run(["/usr/lib/qt6/bin/qsb", "--qt6", "-o", p + ".qsb", p], check=True)
print("wrote and compiled", p)
