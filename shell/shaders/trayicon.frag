#version 440
// A gray tray icon in the bar's text color (TrayIcon.qml). Colored pixels, such as the dot for
// unread messages, stay as they are.
// Rebuild after a change: /usr/lib/qt6/bin/qsb --qt6 -o trayicon.frag.qsb trayicon.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float inverted;  // 1: light and dark change places, 0: all of it is ink
    vec4 ink;
};
layout(binding = 1) uniform sampler2D source;

void main()
{
    vec4 c = texture(source, qt_TexCoord0);
    vec3 plain = c.a > 0.0 ? c.rgb / c.a : vec3(0.0);
    float chroma = max(plain.r, max(plain.g, plain.b)) - min(plain.r, min(plain.g, plain.b));
    vec3 toned = mix(ink.rgb, vec3(1.0) - plain, inverted) * c.a;
    fragColor = vec4(mix(toned, c.rgb, smoothstep(0.12, 0.3, chroma)), c.a) * qt_Opacity;
}
