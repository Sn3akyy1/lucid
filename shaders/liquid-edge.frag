#version 440
// LiquidEdge's fill; written by support/shaders/liquid-edge.py, which also
// compiles it (qsb --qt6). the smooth-min union of rounded boxes, drawn only
// where it reaches past the plain union: the liquid necks and fillets between
// the bar, its pills and open panels, the way caelestia-shell's Blobs blend.
// pairs do not merge unless their boxes touch or overlap (or joinGap opens the
// gate for the notch bar); the circles belong to the shape, not the gap.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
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
    vec4 r0;
    vec4 c0;
    vec4 r1;
    vec4 c1;
    vec4 r2;
    vec4 c2;
    vec4 r3;
    vec4 c3;
    vec4 r4;
    vec4 c4;
    vec4 r5;
    vec4 c5;
    vec4 r6;
    vec4 c6;
    vec4 r7;
    vec4 c7;
    vec4 r8;
    vec4 c8;
    vec4 r9;
    vec4 c9;
    vec4 r10;
    vec4 c10;
    vec4 r11;
    vec4 c11;
    vec4 r12;
    vec4 c12;
    vec4 r13;
    vec4 c13;
    vec4 r14;
    vec4 c14;
    vec4 r15;
    vec4 c15;
    vec4 r16;
    vec4 c16;
    vec4 r17;
    vec4 c17;
    vec4 r18;
    vec4 c18;
    vec4 r19;
    vec4 c19;
    vec4 r20;
    vec4 c20;
    vec4 r21;
    vec4 c21;
    vec4 r22;
    vec4 c22;
    vec4 r23;
    vec4 c23;
    vec4 r24;
    vec4 c24;
    vec4 r25;
    vec4 c25;
    vec4 r26;
    vec4 c26;
    vec4 r27;
    vec4 c27;
    vec4 r28;
    vec4 c28;
    vec4 r29;
    vec4 c29;
    vec4 r30;
    vec4 c30;
    vec4 r31;
    vec4 c31;
};

// r = (topRight, bottomRight, bottomLeft, topLeft), as caelestia's sdRoundedBox4
float sdRoundedBox4(vec2 p, vec2 center, vec2 halfSize, vec4 r) {
    p -= center;
    r.xy = (p.x > 0.0) ? r.xy : r.wz;
    r.x  = (p.y > 0.0) ? r.y : r.x;
    vec2 q = abs(p) - halfSize + r.x;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r.x;
}

// circular smooth min: the blend fillet is a true circular arc of radius k
float smin(float a, float b, float k) {
    return max(k, min(a, b)) - length(max(vec2(k) - vec2(a, b), vec2(0.0)));
}

bool nearEnough(vec4 a, vec4 b) {
    float ax0 = a.x, ax1 = a.x + a.z;
    float ay0 = a.y, ay1 = a.y + a.w;
    float bx0 = b.x, bx1 = b.x + b.z;
    float by0 = b.y, by1 = b.y + b.w;
    float gx = max(max(ax0 - bx1, bx0 - ax1), 0.0);
    float gy = max(max(ay0 - by1, by0 - ay1), 0.0);
    return gx <= joinGap && gy <= joinGap;
}

void main() {
    vec2 pixel = vec2(areaX + qt_TexCoord0.x * areaW, areaY + qt_TexCoord0.y * areaH);

    vec4 rects[32];
    vec4 rads[32];
    rects[0] = r0;
    rads[0] = c0;
    rects[1] = r1;
    rads[1] = c1;
    rects[2] = r2;
    rads[2] = c2;
    rects[3] = r3;
    rads[3] = c3;
    rects[4] = r4;
    rads[4] = c4;
    rects[5] = r5;
    rads[5] = c5;
    rects[6] = r6;
    rads[6] = c6;
    rects[7] = r7;
    rads[7] = c7;
    rects[8] = r8;
    rads[8] = c8;
    rects[9] = r9;
    rads[9] = c9;
    rects[10] = r10;
    rads[10] = c10;
    rects[11] = r11;
    rads[11] = c11;
    rects[12] = r12;
    rads[12] = c12;
    rects[13] = r13;
    rads[13] = c13;
    rects[14] = r14;
    rads[14] = c14;
    rects[15] = r15;
    rads[15] = c15;
    rects[16] = r16;
    rads[16] = c16;
    rects[17] = r17;
    rads[17] = c17;
    rects[18] = r18;
    rads[18] = c18;
    rects[19] = r19;
    rads[19] = c19;
    rects[20] = r20;
    rads[20] = c20;
    rects[21] = r21;
    rads[21] = c21;
    rects[22] = r22;
    rads[22] = c22;
    rects[23] = r23;
    rads[23] = c23;
    rects[24] = r24;
    rads[24] = c24;
    rects[25] = r25;
    rads[25] = c25;
    rects[26] = r26;
    rads[26] = c26;
    rects[27] = r27;
    rads[27] = c27;
    rects[28] = r28;
    rads[28] = c28;
    rects[29] = r29;
    rads[29] = c29;
    rects[30] = r30;
    rads[30] = c30;
    rects[31] = r31;
    rads[31] = c31;

    float dArr[32];
    float hard = 1e9;
    for (int i = 0; i < 32; i++) {
        if (i >= shapeCount) {
            dArr[i] = 1e9;
            continue;
        }
        vec4 rc = rects[i];
        vec2 center = rc.xy + rc.zw * 0.5;
        vec2 halfSize = rc.zw * 0.5;
        vec2 reach = halfSize + vec2(smoothing * 2.0 + 2.0);
        if (abs(pixel.x - center.x) > reach.x || abs(pixel.y - center.y) > reach.y) {
            dArr[i] = 1e9;
            continue;
        }
        vec4 radii = min(rads[i], vec4(min(halfSize.x, halfSize.y)));
        float d = sdRoundedBox4(pixel, center, halfSize, radii);
        dArr[i] = d;
        hard = min(hard, d);
    }

    float merged = hard;
    for (int i = 0; i < 32; i++) {
        if (dArr[i] >= smoothing)
            continue;
        for (int j = i + 1; j < 32; j++) {
            if (dArr[j] >= smoothing)
                continue;
            if (!nearEnough(rects[i], rects[j]))
                continue;
            merged = min(merged, smin(dArr[i], dArr[j], smoothing));
        }
    }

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
}
