#version 440
// A soft shadow under the text and icons of a glass panel (Glass.qml), in one pass: the
// content's alpha, taken 1 px lower and spread over about 2 px (9 taps, a small Gaussian),
// darkens what is under the content. Cheaper than MultiEffect, which blurs in several passes.
// Rebuild after a change: /usr/lib/qt6/bin/qsb --qt6 -o textshadow.frag.qsb textshadow.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 pixel;      // one pixel of the source in texture coordinates
    float strength;  // opacity of the shadow
};
layout(binding = 1) uniform sampler2D source;

void main()
{
    vec4 content = texture(source, qt_TexCoord0);
    vec2 at = qt_TexCoord0 - vec2(0.0, pixel.y);
    float a = texture(source, at).a * 0.25;
    a += (texture(source, at + vec2(pixel.x * 1.5, 0.0)).a + texture(source, at - vec2(pixel.x * 1.5, 0.0)).a
        + texture(source, at + vec2(0.0, pixel.y * 1.5)).a + texture(source, at - vec2(0.0, pixel.y * 1.5)).a) * 0.125;
    a += (texture(source, at + pixel * 1.5).a + texture(source, at - pixel * 1.5).a
        + texture(source, at + vec2(pixel.x, -pixel.y) * 1.5).a + texture(source, at - vec2(pixel.x, -pixel.y) * 1.5).a) * 0.0625;
    float shadow = a * strength;
    // Premultiplied: the content over its shadow.
    fragColor = (content + vec4(0.0, 0.0, 0.0, shadow) * (1.0 - content.a)) * qt_Opacity;
}
