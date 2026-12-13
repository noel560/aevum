#pragma once

#include <effect/effect.h>
#include <effect/effecthandler.h>
#include <effect/offscreeneffect.h>

#include <KSharedConfig>
#include <QDBusContext>
#include <QTimer>

#include <memory>

namespace KWin {
    class GLShader;
}

// Draws every window through a saturation shader. At 100% it is inactive: no window is
// redirected offscreen and nothing changes in how KWin paints.
class SaturationEffect final : public KWin::OffscreenEffect, protected QDBusContext
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.aevum.Saturation")
public:
    static constexpr double minimum = 0.5;
    static constexpr double maximum = 2.0;

    SaturationEffect();
    ~SaturationEffect() override;

    static bool supported();
    static bool enabledByDefault() { return supported(); }

    void reconfigure(ReconfigureFlags flags) override;
    bool isActive() const override;

    // After the blur (glass), so the blurred backdrop is taken from what is already on the
    // screen and only the window itself goes through the shader.
    int requestedEffectChainPosition() const override { return 99; }
    // A fullscreen window must go through compositing too, or it would be shown unchanged.
    // Only asked while the effect is active.
    bool blocksDirectScanout() const override { return true; }

public Q_SLOTS:
    Q_SCRIPTABLE void setSaturation(double saturation);
    Q_SCRIPTABLE double saturation() const { return m_saturation; }

private:
    bool neutral() const;
    void load();
    void save();
    void apply();
    void manage(KWin::EffectWindow *window);

    std::unique_ptr<KWin::GLShader> m_shader;
    KSharedConfig::Ptr m_config;
    QTimer m_saveTimer;
    double m_saturation = 1.0;
};
