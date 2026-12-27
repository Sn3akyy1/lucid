#!/usr/bin/env python3
# liquid-edge.py <config root>: writes shaders/liquid-edge.frag for LiquidEdge,
# with one uniform per shape (ShaderEffect passes no arrays), and compiles it
import os, subprocess, sys

N = 32
root = sys.argv[1]
os.makedirs(f"{root}/shaders", exist_ok=True)
decl = "\n".join(f"    vec4 r{i};\n    vec4 c{i};" for i in range(N))
load = "\n".join(f"    rects[{i}] = r{i};\n    rads[{i}] = c{i};" for i in range(N))
frag = f"""#version 440
// LiquidEdge's fill; written by support/shaders/liquid-edge.py, which also
// compiles it (qsb --qt6). the smooth-min union of rounded boxes, drawn only
// where it reaches past the plain union: the liquid necks and fillets between
// the bar, its pills and open panels, the way caelestia-shell's Blobs blend.
// pairs do not merge unless their boxes touch or overlap (or joinGap opens the
// gate for the notch bar); the circles belong to the shape, not the gap.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {{
    mat4 qt_Matrix;
    float qt_Opacity;
    float smoothing;
    float joinGap;
    float areaX;
    float areaY;
    float areaW;
    float areaH;
    int shapeCount;
    vec4 color;
{decl}
}};

// r = (topRight, bottomRight, bottomLeft, topLeft), as caelestia's sdRoundedBox4
float sdRoundedBox4(vec2 p, vec2 center, vec2 halfSize, vec4 r) {{
    p -= center;
    r.xy = (p.x > 0.0) ? r.xy : r.wz;
    r.x  = (p.y > 0.0) ? r.y : r.x;
    vec2 q = abs(p) - halfSize + r.x;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r.x;
}}

// circular smooth min: the blend fillet is a true circular arc of radius k
float smin(float a, float b, float k) {{
    return max(k, min(a, b)) - length(max(vec2(k) - vec2(a, b), vec2(0.0)));
}}

bool nearEnough(vec4 a, vec4 b) {{
    float ax0 = a.x, ax1 = a.x + a.z;
    float ay0 = a.y, ay1 = a.y + a.w;
    float bx0 = b.x, bx1 = b.x + b.z;
    float by0 = b.y, by1 = b.y + b.w;
    float gx = max(max(ax0 - bx1, bx0 - ax1), 0.0);
    float gy = max(max(ay0 - by1, by0 - ay1), 0.0);
    return gx <= joinGap && gy <= joinGap;
}}

void main() {{
    vec2 pixel = vec2(areaX + qt_TexCoord0.x * areaW, areaY + qt_TexCoord0.y * areaH);

    vec4 rects[{N}];
    vec4 rads[{N}];
{load}

    float dArr[{N}];
    float hard = 1e9;
    for (int i = 0; i < {N}; i++) {{
        if (i >= shapeCount) {{
            dArr[i] = 1e9;
            continue;
        }}
        vec4 rc = rects[i];
        vec2 center = rc.xy + rc.zw * 0.5;
        vec2 halfSize = rc.zw * 0.5;
        vec2 reach = halfSize + vec2(smoothing * 2.0 + 2.0);
        if (abs(pixel.x - center.x) > reach.x || abs(pixel.y - center.y) > reach.y) {{
            dArr[i] = 1e9;
            continue;
        }}
        vec4 radii = min(rads[i], vec4(min(halfSize.x, halfSize.y)));
        float d = sdRoundedBox4(pixel, center, halfSize, radii);
        dArr[i] = d;
        hard = min(hard, d);
    }}

    float merged = hard;
    for (int i = 0; i < {N}; i++) {{
        if (dArr[i] >= smoothing)
            continue;
        for (int j = i + 1; j < {N}; j++) {{
            if (dArr[j] >= smoothing)
                continue;
            if (!nearEnough(rects[i], rects[j]))
                continue;
            merged = min(merged, smin(dArr[i], dArr[j], smoothing));
        }}
    }}

    float fw = max(fwidth(merged), 1e-4);
    // one pixel of coverage, the same edge profile RoundedSurface uses; the
    // old smoothstep(-fw, fw, ...) feathered over two pixels and read soft
    float alpha = clamp(0.5 - merged / fw, 0.0, 1.0);
    // the shapes already paint themselves; only the extra neck is ours. without
    // the gap term every shape edge got a second half alpha ring, which read as a
    // dark outline around the pills.
    alpha *= step(0.0, hard);
    alpha *= smoothstep(0.0, fw, hard - merged);
    // Qt hands a QML color uniform over premultiplied: color.rgb already
    // carries color.a. premultiplying it once more darkened every neck and rim
    // by the surface's own alpha, which read as a black outline.
    fragColor = vec4(color.rgb * alpha, color.a * alpha) * qt_Opacity;
}}
"""
p = f"{root}/shaders/liquid-edge.frag"
open(p, "w").write(frag)
subprocess.run(["/usr/lib/qt6/bin/qsb", "--qt6", "-o", p + ".qsb", p], check=True)
print("wrote and compiled", p)
