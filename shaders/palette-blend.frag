#version 440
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
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    // 0 the old colours, 1 the new
    float progress;
    // 1 once `after` holds the first frame in the new colours
    float armed;
    // one pixel, in texture coordinates
    vec2 texel;
    vec4 n0;
    vec4 n1;
    vec4 n2;
    vec4 n3;
    vec4 n4;
    vec4 n5;
    vec4 n6;
    vec4 n7;
    vec4 n8;
    vec4 n9;
    vec4 n10;
    vec4 n11;
    vec4 n12;
    vec4 n13;
    vec4 n14;
    vec4 n15;
    vec4 n16;
    vec4 n17;
    vec4 n18;
    vec4 n19;
    vec4 n20;
    vec4 n21;
    vec4 n22;
    vec4 n23;
    vec4 n24;
    vec4 n25;
    vec4 n26;
    vec4 n27;
    vec4 n28;
    vec4 n29;
    vec4 n30;
    vec4 n31;
    vec4 n32;
    vec4 n33;
    vec4 n34;
    vec4 n35;
    vec4 n36;
    vec4 n37;
    vec4 n38;
    vec4 n39;
    vec4 n40;
    vec4 n41;
    vec4 n42;
    vec4 n43;
    vec4 n44;
    vec4 n45;
    vec4 n46;
    vec4 n47;
    vec4 n48;
    vec4 n49;
    vec4 n50;
    vec4 n51;
    vec4 n52;
    vec4 n53;
    vec4 n54;
    vec4 n55;
    vec4 n56;
    vec4 n57;
    vec4 n58;
    vec4 n59;
    vec4 n60;
    vec4 n61;
    vec4 n62;
    vec4 n63;
    vec4 o0;
    vec4 o1;
    vec4 o2;
    vec4 o3;
    vec4 o4;
    vec4 o5;
    vec4 o6;
    vec4 o7;
    vec4 o8;
    vec4 o9;
    vec4 o10;
    vec4 o11;
    vec4 o12;
    vec4 o13;
    vec4 o14;
    vec4 o15;
    vec4 o16;
    vec4 o17;
    vec4 o18;
    vec4 o19;
    vec4 o20;
    vec4 o21;
    vec4 o22;
    vec4 o23;
    vec4 o24;
    vec4 o25;
    vec4 o26;
    vec4 o27;
    vec4 o28;
    vec4 o29;
    vec4 o30;
    vec4 o31;
    vec4 o32;
    vec4 o33;
    vec4 o34;
    vec4 o35;
    vec4 o36;
    vec4 o37;
    vec4 o38;
    vec4 o39;
    vec4 o40;
    vec4 o41;
    vec4 o42;
    vec4 o43;
    vec4 o44;
    vec4 o45;
    vec4 o46;
    vec4 o47;
    vec4 o48;
    vec4 o49;
    vec4 o50;
    vec4 o51;
    vec4 o52;
    vec4 o53;
    vec4 o54;
    vec4 o55;
    vec4 o56;
    vec4 o57;
    vec4 o58;
    vec4 o59;
    vec4 o60;
    vec4 o61;
    vec4 o62;
    vec4 o63;
};
layout(binding = 1) uniform sampler2D source;
layout(binding = 2) uniform sampler2D before;
layout(binding = 3) uniform sampler2D after;

float bestD = 1e9;
vec3 bestOld = vec3(0.0);

void near(vec3 c, vec4 n, vec4 o) {
    vec3 d = c - n.rgb;
    float dd = dot(d, d);
    if (dd < bestD) {
        bestD = dd;
        bestOld = o.rgb;
    }
}

void main() {
    vec4 now = texture(source, qt_TexCoord0);
    vec4 was = texture(before, qt_TexCoord0);
    float moved = 0.0;
    float rough = 0.0;
    for (int dy = -1; dy <= 1; dy++) {
        for (int dx = -1; dx <= 1; dx++) {
            vec2 uv = qt_TexCoord0 + vec2(float(dx), float(dy)) * texel;
            vec4 s = texture(source, uv);
            moved = max(moved, length(s - texture(after, uv)));
            rough = max(rough, length(s - now));
        }
    }
    float still = 1.0 - armed * smoothstep(0.004, 0.02, moved);
    vec3 c = now.a > 0.0 ? now.rgb / now.a : vec3(0.0);
    near(c, n0, o0);
    near(c, n1, o1);
    near(c, n2, o2);
    near(c, n3, o3);
    near(c, n4, o4);
    near(c, n5, o5);
    near(c, n6, o6);
    near(c, n7, o7);
    near(c, n8, o8);
    near(c, n9, o9);
    near(c, n10, o10);
    near(c, n11, o11);
    near(c, n12, o12);
    near(c, n13, o13);
    near(c, n14, o14);
    near(c, n15, o15);
    near(c, n16, o16);
    near(c, n17, o17);
    near(c, n18, o18);
    near(c, n19, o19);
    near(c, n20, o20);
    near(c, n21, o21);
    near(c, n22, o22);
    near(c, n23, o23);
    near(c, n24, o24);
    near(c, n25, o25);
    near(c, n26, o26);
    near(c, n27, o27);
    near(c, n28, o28);
    near(c, n29, o29);
    near(c, n30, o30);
    near(c, n31, o31);
    near(c, n32, o32);
    near(c, n33, o33);
    near(c, n34, o34);
    near(c, n35, o35);
    near(c, n36, o36);
    near(c, n37, o37);
    near(c, n38, o38);
    near(c, n39, o39);
    near(c, n40, o40);
    near(c, n41, o41);
    near(c, n42, o42);
    near(c, n43, o43);
    near(c, n44, o44);
    near(c, n45, o45);
    near(c, n46, o46);
    near(c, n47, o47);
    near(c, n48, o48);
    near(c, n49, o49);
    near(c, n50, o50);
    near(c, n51, o51);
    near(c, n52, o52);
    near(c, n53, o53);
    near(c, n54, o54);
    near(c, n55, o55);
    near(c, n56, o56);
    near(c, n57, o57);
    near(c, n58, o58);
    near(c, n59, o59);
    near(c, n60, o60);
    near(c, n61, o61);
    near(c, n62, o62);
    near(c, n63, o63);
    // within about 1/255 of a palette colour, and flat around it
    float exact = (1.0 - smoothstep(1.5e-5, 4.5e-5, bestD)) * (1.0 - smoothstep(0.004, 0.012, rough));
    vec4 recalled = vec4(mix(bestOld, c, progress) * now.a, now.a);
    vec4 changed = mix(now, recalled, exact);
    fragColor = mix(changed, mix(was, now, progress), still) * qt_Opacity;
}
