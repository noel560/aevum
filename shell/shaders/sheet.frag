#version 440
// The glass of a dialog inside a window of our own apps (DialogSheet.qml): the blurred picture of
// what the window shows there, under a tone just dense enough for the dialog's text, with a faint
// edge. The shape is that of glassshape.frag.
// Rebuild after a change: /usr/lib/qt6/bin/qsb --qt6 -o sheet.frag.qsb sheet.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float corner;      // radius and exponent of the corner
    float roundness;
    float margin;      // how far the picture reaches past the dialog on every side
    float dark;        // 1: light text, 0: dark text
    float least;       // the least tone
    float bound;       // the brightness (encoded) the glass may reach at most, or at least
    float behind;      // the worst brightness of what the picture leaves see-through
    vec2 extent;       // the dialog's size
    vec4 tone;
    vec4 edge;         // premultiplied
    vec4 base;         // under the picture; transparent where the window's own glass is there
};
layout(binding = 1) uniform sampler2D source;

void main()
{
    vec2 p = qt_TexCoord0 * extent;
    vec2 b = extent * 0.5;
    vec2 q = abs(p - b) - b + vec2(corner);
    float d;
    if (q.x <= 0.0 || q.y <= 0.0) {
        d = max(q.x, q.y) - corner;
    } else {
        float arc = pow(pow(q.x, roundness) + pow(q.y, roundness), 1.0 / roundness);
        d = (arc - corner) / max(length(pow(q / arc, vec2(roundness - 1.0))), 1e-3);
    }
    vec4 c = texture(source, (p + vec2(margin)) / (extent + vec2(2.0 * margin)));
    c += base * (1.0 - c.a);

    // The brightness the text would stand on, and how much of the tone brings it to the bound
    // (as panelAlpha in session/glass/adaptive-tint.patch).
    vec3 w = vec3(0.2126, 0.7152, 0.0722);
    vec3 worst = c.rgb + vec3(behind) * (1.0 - c.a);
    float t = dot(w, tone.rgb);
    float y = dark > 0.5 ? pow(dot(w, pow(max(worst, vec3(0.0)), vec3(2.2))), 1.0 / 2.2) : dot(w, worst);
    float need = dark > 0.5 ? (y - bound) / max(y - t, 1e-4) : (bound - y) / max(t - y, 1e-4);
    float a = clamp(max(least, need), 0.0, 1.0);
    c = vec4(tone.rgb * a, a) + c * (1.0 - a);

    c = mix(c, vec4(edge.rgb, edge.a) + c * (1.0 - edge.a), 1.0 - smoothstep(0.5, 1.5, -d));
    fragColor = c * (1.0 - smoothstep(-0.5, 0.5, d)) * qt_Opacity;
}
