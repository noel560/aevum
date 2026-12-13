#version 140

// KWin's own window shader (base.frag) with our saturation in front of it: the modulation
// (opacity animations) and the color management must not be lost.
#include "colormanagement.glsl"
#include "saturation.glsl"

uniform sampler2D sampler;
uniform vec4 modulation;
uniform float aevumSaturation;

in vec2 texcoord0;

out vec4 fragColor;

void main()
{
    vec4 color = texture(sampler, texcoord0);

    // In the encoded space, around the Rec. 709 luma. The color is premultiplied, so the
    // upper limit is the alpha.
    float luma = dot(color.rgb, vec3(0.2126, 0.7152, 0.0722));
    color.rgb = clamp(mix(vec3(luma), color.rgb, aevumSaturation), vec3(0.0), vec3(color.a));

    color = encodingToNits(color, sourceNamedTransferFunction, sourceTransferFunctionParams.x, sourceTransferFunctionParams.y);
    color.rgb = (colorimetryTransform * vec4(color.rgb, 1.0)).rgb;
    color = adjustSaturation(color);
    color *= modulation;
    color.rgb = doTonemapping(color.rgb);
    fragColor = nitsToDestinationEncoding(color);
}
