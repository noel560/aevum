#version 440
// Background of the lock and login screens (ScreenShade.qml): a navy veil, then, if asked, a soft
// limit on brightness. Below the knee nothing changes; above it the relative luminance is compressed so
// that even white ends at .13, where white text has a contrast of about 5.8:1.
// Rebuild: /usr/lib/qt6/bin/qsb --qt6 -o shade.frag.qsb shade.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float veil;
    float limit;
};
layout(binding = 1) uniform sampler2D source;

const float knee = 0.08;
const float top = 0.13;

void main()
{
    vec3 color = mix(texture(source, qt_TexCoord0).rgb, vec3(0.0, 10.0, 45.0) / 255.0, veil);
    float light = dot(pow(color, vec3(2.2)), vec3(0.2126, 0.7152, 0.0722));
    if (limit > 0.5 && light > knee) {
        // Compressed evenly, not cut off: the light parts of a picture keep their shapes.
        float limited = knee + (top - knee) * (light - knee) / (1.0 - knee);
        color *= pow(limited / light, 1.0 / 2.2);
    }
    fragColor = vec4(color, 1.0) * qt_Opacity;
}
