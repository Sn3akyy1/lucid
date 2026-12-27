#version 440
// RoundedSurface's fill: an analytic rounded-box signed distance field with
// one-pixel coverage, measured on the display's own pixels. compile:
// qsb --qt6 -o rounded-surface.frag.qsb rounded-surface.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float surfaceWidth;
    float surfaceHeight;
    float radiusTL;
    float radiusTR;
    float radiusBR;
    float radiusBL;
    vec4 color;
};

float sdRoundedBox(vec2 p, vec2 center, vec2 halfSize, vec4 r) {
    p -= center;
    r.xy = (p.x > 0.0) ? r.xy : r.wz;
    r.x = (p.y > 0.0) ? r.y : r.x;
    vec2 q = abs(p) - halfSize + r.x;
    return min(max(q.x, q.y), 0.0) + length(max(q, 0.0)) - r.x;
}

void main() {
    vec2 size = vec2(surfaceWidth, surfaceHeight);
    vec2 halfSize = size * 0.5;
    vec2 p = qt_TexCoord0 * size;
    vec4 radii = min(vec4(radiusTR, radiusBR, radiusBL, radiusTL), vec4(min(halfSize.x, halfSize.y)));
    float d = sdRoundedBox(p, halfSize, halfSize, radii);
    // distance changes per physical pixel; clamping over that span gives a
    // single-pixel, box-filtered edge instead of the curve renderer's wider
    // two-pixel feather
    float fw = max(fwidth(d), 1e-4);
    float alpha = clamp(0.5 - d / fw, 0.0, 1.0);
    // Qt hands a QML color uniform over premultiplied (color.rgb already carries
    // color.a), so scaling both by alpha keeps the edge transparent, not dark
    fragColor = vec4(color.rgb * alpha, color.a * alpha) * qt_Opacity;
}
