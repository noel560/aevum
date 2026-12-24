#version 440
// The outline of a glass panel (GlassShape.qml): a rounded box whose corners are superellipses,
// the same shape as the glass effect draws (sceneSDFAndNormal in session/glass/liquid-material.patch,
// after jaxparrow07/liquidglass-kde-widgets, GPL-3), with the same 1 px soft edge.
// Rebuild after a change: /usr/lib/qt6/bin/qsb --qt6 -o glassshape.frag.qsb glassshape.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float corner;     // radius
    float roundness;  // exponent, 2: circle
    vec2 extent;      // the panel's size
    vec4 color;       // premultiplied (Qt does it)
};

void main()
{
    vec2 b = extent * 0.5;
    vec2 q = abs(qt_TexCoord0 * extent - b) - b + vec2(corner);
    float d;
    if (q.x <= 0.0 || q.y <= 0.0) {
        d = max(q.x, q.y) - corner;
    } else {
        float arc = pow(pow(q.x, roundness) + pow(q.y, roundness), 1.0 / roundness);
        vec2 g = pow(q / arc, vec2(roundness - 1.0));
        d = (arc - corner) / max(length(g), 1e-3);
    }
    fragColor = color * (1.0 - smoothstep(-0.5, 0.5, d)) * qt_Opacity;
}
