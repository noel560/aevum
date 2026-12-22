#version 440
// A soft halo around text and icons on clear glass, where one word lies over both a light and a
// dark spot, so that neither text color suits all of it (Halo.qml): dark behind light glyphs,
// light behind dark ones, in one pass. Every sample's own brightness picks its side, so icons of
// both tones can share a layer. Two rings (12 taps) spread it over about 3 px.
// Rebuild after a change: /usr/lib/qt6/bin/qsb --qt6 -o halo.frag.qsb halo.frag

layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 pixel;      // one pixel of the source in texture coordinates
    float strength;  // opacity of the halo right at the glyph
};
layout(binding = 1) uniform sampler2D source;

// x: coverage by light glyphs, y: by dark ones.
vec2 sides(vec2 offset)
{
    vec4 c = texture(source, qt_TexCoord0 + offset * pixel);
    return dot(c.rgb, vec3(0.2126, 0.7152, 0.0722)) > 0.5 * c.a ? vec2(c.a, 0.0) : vec2(0.0, c.a);
}

void main()
{
    vec4 content = texture(source, qt_TexCoord0);
    vec2 near = sides(vec2(0.0)) * 2.0;
    near += sides(vec2(1.2, 0.0)) + sides(vec2(-1.2, 0.0)) + sides(vec2(0.0, 1.2)) + sides(vec2(0.0, -1.2));
    vec2 far = sides(vec2(2.6, 0.0)) + sides(vec2(-2.6, 0.0)) + sides(vec2(0.0, 2.6)) + sides(vec2(0.0, -2.6));
    far += sides(vec2(1.9, 1.9)) + sides(vec2(-1.9, 1.9)) + sides(vec2(1.9, -1.9)) + sides(vec2(-1.9, -1.9));
    // A thin stroke covers only a part of the taps: gained so it still reaches the strength.
    vec2 halo = clamp(near / 6.0 * 1.1 + far / 8.0 * 0.6, 0.0, 1.0) * strength;
    float a = max(halo.x, halo.y);
    float white = halo.y >= halo.x ? a : 0.0;
    // Premultiplied: the content over its halo.
    fragColor = (content + vec4(vec3(white), a) * (1.0 - content.a)) * qt_Opacity;
}
