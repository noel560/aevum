#version 440
// A piece of glass on the lock and login screens (ScreenGlass.qml): the screen's own wallpaper, blurred
// (GlassGround.qml), bent along the edge, toned until white text reads on it, lit at the edge, with a
// soft shadow around. The outline, the light and the refraction are those of the glass effect
// (session/glass/liquid-material.patch), taken there from jaxparrow07/liquidglass-kde-widgets,
// 1-common/components/shaders/liquidglass.frag (commit 3d8e15c), GPL-3.0; itself ported from
// iyinchao/liquid-glass-studio. Lengths are logical pixels, y grows upwards.
// Rebuild: /usr/lib/qt6/bin/qsb --qt6 -o screenglass.frag.qsb screenglass.frag
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    float corner;      // radius and exponent of the corner; 2: circle
    float roundness;
    float margin;      // room around the glass for the shadow
    float lift;        // white over the glass: under the mouse, or with the keyboard on it
    vec2 extent;       // size of the glass
    vec2 place;        // its top left corner on the screen
    vec2 screen;       // size of the screen
};
layout(binding = 1) uniform sampler2D source;

const float ior = 1.5;
// As on the desktop with Refraction at Strong, its default (settings.cpp in the patch).
const float lens = 116.0;      // refractScale
const float chroma = 0.525;    // chromaStrength
const float corners = 1.0;     // strength of the corner light: Glass outline at Normal
// The brightness (encoded) the glass may have at most: white text has 5.7:1 on it, and
// still 4.5:1 with the lift of .10 over it.
const float bound = 0.40;
const vec3 weights = vec3(0.2126, 0.7152, 0.0722);

// Signed distance (negative inside) and outward normal of the superellipse-cornered box.
vec3 sceneSDFAndNormal(vec2 p)
{
    vec2 q = abs(p) - extent * 0.5 + vec2(corner);
    float d;
    vec2 nrm;
    if (q.x <= 0.0 || q.y <= 0.0) {
        d = max(q.x, q.y) - corner;
        nrm = q.x >= q.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
    } else {
        float arc = pow(pow(q.x, roundness) + pow(q.y, roundness), 1.0 / roundness);
        vec2 g = pow(q / arc, vec2(roundness - 1.0));
        float gradLen = max(length(g), 1e-3);
        d = (arc - corner) / gradLen;
        nrm = g / gradLen;
    }
    return vec3(d, nrm * sign(p + vec2(1e-20)));
}

// Light at the top left corner, fainter at the bottom right.
float cornerSpec(vec2 p, float depthPx)
{
    vec2 rest = vec2(-extent.x, extent.y) * 0.6;
    float taper = max(extent.x, extent.y) * 0.55;
    float tPx = max(exp(-distance(p, rest) / taper), exp(-distance(p, -rest) / taper) * 0.65) * 3.0;
    return (1.0 - smoothstep(tPx - 2.0, tPx, depthPx)) * corners * 0.55;
}

// A faint lip all around, stronger at the top.
float edgeSpec(vec2 ndir, float depthPx)
{
    float lip = 1.0 - smoothstep(0.0, 3.0, max(depthPx, 0.0));
    float facing = 0.35 + 0.65 * clamp(dot(ndir, normalize(vec2(-0.45, 0.90))) * 0.5 + 0.5, 0.0, 1.0);
    return lip * facing * 0.25;
}

// The picture at p, moved by `by`.
vec3 picture(vec2 p, vec2 by)
{
    vec2 at = place + extent * 0.5 + (p + by) * vec2(1.0, -1.0);
    return texture(source, clamp(at / screen, vec2(0.0), vec2(1.0))).rgb;
}

void main()
{
    vec2 p = (qt_TexCoord0 * (extent + vec2(2.0 * margin)) - vec2(margin) - extent * 0.5) * vec2(1.0, -1.0);
    vec3 dn = sceneSDFAndNormal(p);
    float mask = 1.0 - smoothstep(-0.5, 0.5, dn.x);

    // Below the glass, 6 px lower.
    float shadow = 0.32 * (1.0 - smoothstep(-margin + 6.0, margin - 6.0, sceneSDFAndNormal(p + vec2(0.0, 6.0)).x));
    vec4 around = vec4(vec3(0.0, 8.0, 40.0) / 255.0, 1.0) * shadow * (1.0 - mask);

    // Snell on a dome: at the edge the picture comes from further in, red and blue a little apart.
    float depthPx = max(-dn.x, 0.0);
    // The controls are small, so the band may reach their middle (on the desktop's panels .34 at most).
    float band = min(34.5, 0.5 * min(extent.x, extent.y));
    float t = clamp(depthPx / band, 0.0, 1.0);
    float sinI = (1.0 - t) * (1.0 - t);
    vec2 bend = -dn.yz * tan(asin(sinI) - asin(sinI / ior)) * lens;
    vec2 split = -dn.yz * chroma * band * 0.35 * (1.0 - t);
    vec3 c = vec3(picture(p, bend + split).r, picture(p, bend).g, picture(p, bend - split).b);

    // The tone, heavier at the bottom, and as much more of it as the text needs at this point.
    float fall = clamp(0.5 - p.y / extent.y, 0.0, 1.0);
    vec4 tone = mix(vec4(16.0, 20.0, 30.0, 25.5), vec4(8.0, 11.0, 18.0, 76.5), fall) / 255.0;
    float bright = pow(dot(weights, pow(max(c, vec3(0.0)), vec3(2.2))), 1.0 / 2.2);
    float dark = dot(weights, tone.rgb);
    c = mix(c, tone.rgb, clamp(max(tone.a, (bright - bound) / max(bright - dark, 1e-4)), 0.0, 1.0));
    c = mix(c, vec3(1.0), lift);
    c = mix(c, vec3(1.0), 0.07 * (1.0 - smoothstep(0.0, 1.0, depthPx)));
    c += vec3(1.0, 0.98, 0.94) * (edgeSpec(dn.yz, depthPx) + cornerSpec(p, depthPx));

    fragColor = (vec4(min(c, vec3(1.0)), 1.0) * mask + around) * qt_Opacity;
}
