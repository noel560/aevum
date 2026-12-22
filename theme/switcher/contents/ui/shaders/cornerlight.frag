#version 440
// The corner light of the glass panels on the switcher's card: cornerSpec of the glass effect's
// shader (session/glass/liquid-material.patch, after jaxparrow07/liquidglass-kde-widgets,
// GPL-3.0) with the same numbers; change them together. The rest of the rim is in the Plasma
// theme (theme/plasma/generate.py). The light is added: color without alpha.
// After a change: /usr/lib/qt6/bin/qsb --qt6 -o cornerlight.frag.qsb cornerlight.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 size;          // of the card, logical pixels
    float radius;
    float specStrength; // Glass outline
};

void main()
{
    vec2 b = size * 0.5;
    vec2 p = (qt_TexCoord0 * size - b) * vec2(1.0, -1.0); // from the center, y up
    vec2 q = abs(p) - b + vec2(radius);
    float d = min(max(q.x, q.y), 0.0) + length(max(q, vec2(0.0))) - radius;

    vec2 light = vec2(-b.x, b.y) * 1.2;
    float taper = max(size.x, size.y) * 0.55;
    float reach = max(exp(-distance(p, light) / taper), exp(-distance(p, -light) / taper) * 0.65) * 3.0;
    float stroke = 1.0 - smoothstep(reach - 2.0, reach, -d);
    float mask = 1.0 - smoothstep(-0.5, 0.5, d);
    fragColor = vec4(vec3(1.0, 0.98, 0.94) * stroke * specStrength * 0.55 * mask, 0.0) * qt_Opacity;
}
