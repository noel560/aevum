#version 440
// QMLTermWidget paints its whole area with the scheme's background colour, always opaque.
// This takes exactly that colour out again, so the window's glass is the background. The
// glass has the same base colour, so the edges of the letters stay as they were painted.
// Rebuild after a change: /usr/lib/qt6/bin/qsb --qt6 -o key.frag.qsb key.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 key;    // the background colour of the scheme
};
layout(binding = 1) uniform sampler2D source;

void main()
{
    vec3 pixel = texture(source, qt_TexCoord0).rgb;
    vec3 diff = abs(pixel - key.rgb);
    float a = clamp(max(max(diff.r, diff.g), diff.b) * 4.0, 0.0, 1.0);
    fragColor = vec4(max(pixel - (1.0 - a) * key.rgb, 0.0), a) * qt_Opacity;
}
