# Aevum saturation

Screen saturation (50–200%) as a KWin effect, the "Digital Vibrance" that AMD and Intel
drivers lack. Comes from [noel560/kwin-saturation](https://github.com/noel560/kwin-saturation),
GPL (see [LICENSE](LICENSE)).

Installed by `sudo session/install-saturation.sh`, loaded only in the Aevum session. It has to
be rebuilt after a KWin update; until then it is not loaded. Independent of the glass effect.

## D-Bus

    busctl --user call org.aevum.Saturation /Saturation org.aevum.Saturation setSaturation d 1.5
    busctl --user call org.aevum.Saturation /Saturation org.aevum.Saturation saturation

Values from 0.5 to 2.0 are accepted. The effect saves the value itself in
`~/.config/aevum/saturation.conf` and reads it when it is loaded and on a KWin reconfigure,
so a login starts with it. At 1.0 the effect is not active at all.

## Credit

The KWin plugin structure (shader binding via `ShaderManager`, `OffscreenEffect` usage pattern) is adapted from [lliurex/kwin-colorcorrection-effect](https://github.com/lliurex/kwin-colorcorrection-effect) (GPL), itself building on prior work by Robert Metsäranta and Matin Lotfaliei.
