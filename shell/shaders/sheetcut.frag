#version 440
// A window of our own apps behind a dialog (AppWindow.qml): dimmed, and cut out where the
// dialog's glass is, so that the dialog's blurred picture of it (sheet.frag) takes its place and
// the sharp one does not show through. The shape is that of glassshape.frag.
// Rebuild after a change: /usr/lib/qt6/bin/qsb --qt6 -o sheetcut.frag.qsb sheetcut.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float windowCorner;  // the corners of the window: the dimming ends there too
    float corner;        // the dialog's corner: radius and exponent
    float roundness;
    float shown;         // 0..1 while the dialog fades in
    vec2 extent;         // the window's size
    vec4 hole;           // the dialog: x, y, width, height
    vec4 dim;            // premultiplied
};
layout(binding = 1) uniform sampler2D source;

float outline(vec2 p, vec2 half_, float r, float n)
{
    vec2 q = abs(p) - half_ + vec2(r);
    if (q.x <= 0.0 || q.y <= 0.0)
        return max(q.x, q.y) - r;
    float arc = pow(pow(q.x, n) + pow(q.y, n), 1.0 / n);
    return (arc - r) / max(length(pow(q / arc, vec2(n - 1.0))), 1e-3);
}

void main()
{
    vec2 at = qt_TexCoord0 * extent;
    vec4 c = texture(source, qt_TexCoord0);
    float inside = 1.0 - smoothstep(-0.5, 0.5, outline(at - extent * 0.5, extent * 0.5, windowCorner, 2.0));
    vec4 over = dim * (shown * inside);
    c = over + c * (1.0 - over.a);
    float cut = 1.0 - smoothstep(-0.5, 0.5, outline(at - hole.xy - hole.zw * 0.5, hole.zw * 0.5, corner, roundness));
    fragColor = c * (1.0 - cut * shown) * qt_Opacity;
}
