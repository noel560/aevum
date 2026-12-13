#include "SaturationEffect.h"

#include <opengl/glutils.h>

#include <KConfigGroup>
#include <QDBusConnection>
#include <QDBusError>

#include <cmath>

using namespace Qt::StringLiterals;

SaturationEffect::SaturationEffect()
    : m_config(KSharedConfig::openConfig(u"aevum/saturation.conf"_s, KConfig::SimpleConfig))
{
    m_shader = KWin::ShaderManager::instance()->generateShaderFromFile(
        KWin::ShaderTrait::MapTexture, QString(), u":/aevum/saturation.frag"_s);
    if (!m_shader) {
        qCritical("SaturationEffect: shader failed to compile, the effect stays inert");
        return;
    }

    // Several quick changes (a dragged slider) are written once.
    m_saveTimer.setSingleShot(true);
    m_saveTimer.setInterval(500);
    connect(&m_saveTimer, &QTimer::timeout, this, &SaturationEffect::save);

    connect(KWin::effects, &KWin::EffectsHandler::windowAdded, this, &SaturationEffect::manage);

    // The saved value is in effect before the first frame.
    load();
    apply();

    auto bus = QDBusConnection::sessionBus();
    if (!bus.registerObject(u"/Saturation"_s, this, QDBusConnection::ExportScriptableSlots)
        || !bus.registerService(u"org.aevum.Saturation"_s)) {
        qWarning("SaturationEffect: D-Bus registration failed: %s", qPrintable(bus.lastError().message()));
    }
}

SaturationEffect::~SaturationEffect()
{
    auto bus = QDBusConnection::sessionBus();
    bus.unregisterService(u"org.aevum.Saturation"_s);
    bus.unregisterObject(u"/Saturation"_s);
    if (m_saveTimer.isActive()) {
        save();
    }
}

bool SaturationEffect::supported()
{
    return KWin::OffscreenEffect::supported();
}

bool SaturationEffect::neutral() const
{
    return std::abs(m_saturation - 1.0) < 0.005;
}

bool SaturationEffect::isActive() const
{
    return m_shader && !neutral();
}

void SaturationEffect::reconfigure(ReconfigureFlags flags)
{
    Q_UNUSED(flags)
    if (!m_shader) {
        return;
    }
    // A change not yet written would be overwritten by the old file.
    if (m_saveTimer.isActive()) {
        m_saveTimer.stop();
        save();
    }
    m_config->reparseConfiguration();
    load();
    apply();
}

void SaturationEffect::load()
{
    const double value = m_config->group(u"General"_s).readEntry("saturation", 1.0);
    m_saturation = value >= minimum && value <= maximum ? value : 1.0;
}

void SaturationEffect::save()
{
    m_config->group(u"General"_s).writeEntry("saturation", m_saturation);
    m_config->sync();
}

// Brings the windows and the shader in line with the value.
void SaturationEffect::apply()
{
    KWin::effects->makeOpenGLContextCurrent();
    {
        KWin::ShaderBinder binder(m_shader.get());
        m_shader->setUniform("aevumSaturation", float(m_saturation));
    }
    const auto windows = KWin::effects->stackingOrder();
    for (KWin::EffectWindow *window : windows) {
        if (neutral()) {
            unredirect(window);
        } else {
            manage(window);
        }
    }
    KWin::effects->addRepaintFull();
}

void SaturationEffect::manage(KWin::EffectWindow *window)
{
    if (neutral()) {
        return;
    }
    redirect(window);
    setShader(window, m_shader.get());
}

void SaturationEffect::setSaturation(double saturation)
{
    // Also rejects NaN.
    if (!(saturation >= minimum && saturation <= maximum)) {
        if (calledFromDBus()) {
            sendErrorReply(QDBusError::InvalidArgs, u"saturation must be between 0.5 and 2.0"_s);
        }
        return;
    }
    if (!m_shader) {
        return;
    }
    m_saturation = saturation;
    apply();
    m_saveTimer.start();
}
