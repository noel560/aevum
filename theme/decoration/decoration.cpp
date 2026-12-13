#include "decoration.h"

#include <KDecoration3/DecoratedWindow>
#include <KDecoration3/DecorationSettings>
#include <KDecoration3/DecorationShadow>
#include <KPluginFactory>

#include <QHash>
#include <QHoverEvent>
#include <QPainter>
#include <QPainterPath>
#include <QSettings>
#include <QStandardPaths>

#include <cmath>

K_PLUGIN_FACTORY_WITH_JSON(AevumDecorationFactory, "aevum.json", registerPlugin<Aevum::Decoration>();)

namespace Aevum
{

using KDecoration3::DecorationButtonType;

namespace
{
// Metrics following design/style.css.
constexpr qreal barHeight = 44;    // .bar{height:44px}
constexpr qreal buttonSize = 14;   // .lights button
constexpr qreal buttonGap = 9;     // .lights{gap:9px}
constexpr qreal buttonInset = 22;  // .win padding 8 + .bar padding 6 + .lights padding 8
constexpr qreal captionInset = 16; // .win padding + .bar padding
constexpr qreal captionGap = 10;   // .bar{gap:10px}
// In the design the window is 26px, the inner panel 19px. Here the content reaches the edge
// of the frame, so the smaller value is needed, otherwise it would cut into the corners.
constexpr qreal radius = 19;
constexpr qreal resizeGrab = 8;

struct ShadowLayer {
    qreal offset, blur, spread, alpha;
};

qreal roundedRectDistance(qreal x, qreal y, const QRectF &rect, qreal r)
{
    const qreal qx = std::abs(x - rect.center().x()) - rect.width() / 2 + r;
    const qreal qy = std::abs(y - rect.center().y()) - rect.height() / 2 + r;
    return std::hypot(std::max(qx, 0.0), std::max(qy, 0.0)) + std::min(std::max(qx, qy), 0.0) - r;
}

// --shadow and .win:not(.front). Shared by all windows.
std::shared_ptr<KDecoration3::DecorationShadow> shadowFor(bool dark, bool active)
{
    static QHash<int, std::shared_ptr<KDecoration3::DecorationShadow>> cache;
    const int key = int(dark) * 2 + int(active);
    if (auto it = cache.constFind(key); it != cache.constEnd()) {
        return *it;
    }

    const QColor color = dark ? QColor(0, 0, 0) : QColor(10, 30, 90);
    QList<ShadowLayer> layers;
    if (!active) {
        layers = {{10, 28, -10, dark ? .4 : .3}};
    } else if (dark) {
        layers = {{24, 60, -12, .65}, {4, 14, 0, .3}};
    } else {
        layers = {{24, 60, -12, .38}, {4, 14, 0, .14}};
    }

    // How far the shadow extends beyond the window.
    const QMarginsF padding(48, 24, 48, 72);
    // A sample window large enough that the shadow no longer changes in its middle.
    const qreal side = 2 * (radius + 64) + 1;
    const QRectF window(padding.left(), padding.top(), side, side);

    QImage image(int(side + padding.left() + padding.right()), int(side + padding.top() + padding.bottom()),
                 QImage::Format_ARGB32_Premultiplied);
    for (int y = 0; y < image.height(); ++y) {
        auto *line = reinterpret_cast<QRgb *>(image.scanLine(y));
        for (int x = 0; x < image.width(); ++x) {
            qreal clear = 1;
            for (const ShadowLayer &layer : std::as_const(layers)) {
                const QRectF box = window.adjusted(-layer.spread, -layer.spread, layer.spread, layer.spread).translated(0, layer.offset);
                const qreal d = roundedRectDistance(x + .5, y + .5, box, std::max(radius + layer.spread, 0.0));
                // The Gaussian sigma of a CSS blur is half the given radius.
                clear *= 1 - layer.alpha * .5 * std::erfc(d / (layer.blur / 2 * std::sqrt(2.0)));
            }
            line[x] = qPremultiply(qRgba(color.red(), color.green(), color.blue(), qRound((1 - clear) * 255)));
        }
    }

    // No shadow under the window, otherwise it would darken translucent windows.
    QPainter painter(&image);
    painter.setRenderHint(QPainter::Antialiasing);
    painter.setCompositionMode(QPainter::CompositionMode_DestinationOut);
    painter.setPen(Qt::NoPen);
    painter.setBrush(Qt::black);
    painter.drawRoundedRect(window, radius, radius);
    painter.end();

    auto shadow = std::make_shared<KDecoration3::DecorationShadow>();
    shadow->setPadding(padding);
    shadow->setInnerShadowRect(QRectF(window.center().toPoint(), QSizeF(1, 1)));
    shadow->setShadow(image);
    cache.insert(key, shadow);
    return shadow;
}

// --txt and --sub in light mode, their dark variants in dark.
QColor textColor(bool dark, bool active)
{
    if (active) {
        return dark ? QColor(0xf1, 0xf4, 0xff) : QColor(0x12, 0x1a, 0x2b);
    }
    return dark ? QColor(0xa9, 0xb2, 0xcc) : QColor(0x4f, 0x5b, 0x76);
}

// --line
QColor lineColor(bool dark)
{
    return dark ? QColor(255, 255, 255, 26) : QColor(30, 45, 90, 31);
}
}

Button::Button(DecorationButtonType type, Decoration *decoration)
    : KDecoration3::DecorationButton(type, decoration, decoration)
{
}

void Button::paint(QPainter *painter, const QRectF &repaintArea)
{
    Q_UNUSED(repaintArea)
    if (!isVisible()) {
        return;
    }
    const auto *deco = static_cast<Decoration *>(decoration());
    const bool active = deco->window()->isActive();

    QColor fill = type() == DecorationButtonType::Close ? QColor(0xff, 0x5f, 0x57)
        : type() == DecorationButtonType::Minimize      ? QColor(0xfe, 0xbc, 0x2e)
                                                        : QColor(0x28, 0xc8, 0x40);
    // Gray on an inactive window while the pointer is not over the buttons.
    const bool grey = !active && !deco->groupHovered();
    if (grey) {
        fill = lineColor(deco->isDark());
    }
    if (isPressed()) {
        fill = fill.darker(120);
    }

    painter->save();
    painter->setRenderHint(QPainter::Antialiasing);
    painter->translate(center);
    painter->setPen(Qt::NoPen);
    painter->setBrush(fill);
    painter->drawEllipse(QPointF(), buttonSize / 2, buttonSize / 2);
    painter->setPen(QPen(QColor(0, 0, 0, 51), .5));
    painter->setBrush(Qt::NoBrush);
    painter->drawEllipse(QPointF(), buttonSize / 2 - .25, buttonSize / 2 - .25);

    if (deco->groupHovered()) {
        // The design's 24×24 icons scaled down to 9px, with a 2.6 stroke.
        painter->scale(9.0 / 24, 9.0 / 24);
        painter->translate(-12, -12);
        painter->setPen(QPen(QColor(0, 0, 0, 153), 2.6, Qt::SolidLine, Qt::RoundCap, Qt::RoundJoin));
        switch (type()) {
        case DecorationButtonType::Close:
            painter->drawLine(QPointF(6, 6), QPointF(18, 18));
            painter->drawLine(QPointF(18, 6), QPointF(6, 18));
            break;
        case DecorationButtonType::Maximize:
            painter->drawLine(QPointF(12, 5), QPointF(12, 19));
            painter->drawLine(QPointF(5, 12), QPointF(19, 12));
            break;
        default:
            painter->drawLine(QPointF(5, 12), QPointF(19, 12));
            break;
        }
    }
    painter->restore();
}

Decoration::Decoration(QObject *parent, const QVariantList &args)
    : KDecoration3::Decoration(parent, args)
{
}

bool Decoration::init()
{
    auto *w = window();
    // Our apps draw their own header (shell/AppWindow.qml).
    m_bare = w->windowClass().contains(QLatin1String("org.aevum."));
    readConfig();

    // On the right side, left to right: minimize, maximize, close. Reversed on the left.
    // KWin's button order setting is shared with Plasma, so it is not used here.
    for (auto type : {DecorationButtonType::Minimize, DecorationButtonType::Maximize, DecorationButtonType::Close}) {
        auto *button = new Button(type, this);
        m_buttons.append(button);
        connect(button, &Button::visibilityChanged, this, &Decoration::updateLayout);
        connect(button, &Button::hoveredChanged, this, [this] {
            update(titleBar());
        });
    }

    auto repaint = [this] {
        update();
    };
    auto restyle = [this] {
        updateShadow();
        update();
    };
    connect(w, &KDecoration3::DecoratedWindow::captionChanged, this, repaint);
    connect(w, &KDecoration3::DecoratedWindow::activeChanged, this, restyle);
    connect(w, &KDecoration3::DecoratedWindow::paletteChanged, this, restyle);
    connect(w, &KDecoration3::DecoratedWindow::widthChanged, this, &Decoration::updateLayout);
    connect(w, &KDecoration3::DecoratedWindow::heightChanged, this, &Decoration::updateLayout);
    connect(w, &KDecoration3::DecoratedWindow::maximizedChanged, this, &Decoration::updateLayout);
    connect(w, &KDecoration3::DecoratedWindow::scaleChanged, this, &Decoration::updateLayout);
    connect(settings().get(), &KDecoration3::DecorationSettings::reconfigured, this, [this] {
        readConfig();
        updateLayout();
    });

    updateLayout();
    return true;
}

// ~/.config/aevum/decoration.conf (shell/WindowLook.qml): buttons=left|right, right by default;
// style=glass|mixed|solid, mixed by default.
void Decoration::readConfig()
{
    const QString path = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation) + QStringLiteral("/aevum/decoration.conf");
    const QSettings config(path, QSettings::IniFormat);
    m_buttonsLeft = config.value(QStringLiteral("buttons")).toString() == QLatin1String("left");
    m_glass = config.value(QStringLiteral("style")).toString() == QLatin1String("glass");
}

void Decoration::updateLayout()
{
    const auto *w = window();
    const bool maximized = w->isMaximized();

    // Only the shadow, the outline, the rounding and the resize borders.
    if (m_bare) {
        setBorders(QMarginsF());
        setResizeOnlyBorders(maximized ? QMarginsF() : QMarginsF(resizeGrab, resizeGrab, resizeGrab, resizeGrab));
        setBorderRadius(KDecoration3::BorderRadius(maximized ? 0 : radius));
        setTitleBar(QRectF());
        setOpaque(false);
        updateShadow();
        update();
        return;
    }

    setBorders(QMarginsF(0, barHeight, 0, 0));
    setResizeOnlyBorders(maximized ? QMarginsF() : QMarginsF(resizeGrab, resizeGrab, resizeGrab, resizeGrab));
    // KWin clips the bottom corners out of the content, paint() draws the top ones.
    setBorderRadius(KDecoration3::BorderRadius(0, 0, maximized ? 0 : radius, maximized ? 0 : radius));
    setTitleBar(QRectF(0, 0, size().width(), barHeight));
    setOpaque(maximized && !m_glass);
    // KWin (with the glass effect or its own blur) blurs behind this part of the frame.
    QRegion blur;
    if (m_glass) {
        const qreal r = maximized ? 0 : radius;
        QPainterPath path;
        path.addRoundedRect(QRectF(0, 0, size().width(), barHeight + r), r, r);
        blur = QRegion(path.toFillPolygon().toPolygon()).intersected(QRect(0, 0, qRound(size().width()), qRound(barHeight)));
    }
    setBlurRegion(blur);

    QList<Button *> buttons;
    for (Button *button : std::as_const(m_buttons)) {
        if (button->isVisible()) {
            buttons.append(button);
        }
    }
    if (m_buttonsLeft) {
        std::reverse(buttons.begin(), buttons.end());
    }

    const qreal width = size().width();
    const qreal step = buttonSize + buttonGap;
    const qreal groupWidth = buttons.isEmpty() ? 0 : buttons.size() * step - buttonGap;
    const qreal start = m_buttonsLeft ? buttonInset : width - buttonInset - groupWidth;

    for (int i = 0; i < buttons.size(); ++i) {
        Button *button = buttons.at(i);
        button->center = QPointF(start + i * step + buttonSize / 2, barHeight / 2);
        QRectF hit(start + i * step - buttonGap / 2, 0, step, barHeight);
        // On a maximized window the outermost button is clickable up to the screen corner.
        if (maximized && i == 0 && m_buttonsLeft) {
            hit.setLeft(0);
        }
        if (maximized && i == buttons.size() - 1 && !m_buttonsLeft) {
            hit.setRight(width);
        }
        button->setGeometry(hit);
    }
    m_groupRect = QRectF(start - buttonGap, (barHeight - step) / 2, groupWidth + 2 * buttonGap, step);
    if (maximized) {
        m_groupRect.setTop(0);
        if (m_buttonsLeft) {
            m_groupRect.setLeft(0);
        } else {
            m_groupRect.setRight(width);
        }
    }

    const qreal left = m_buttonsLeft ? start + groupWidth + captionGap + 8 : captionInset;
    const qreal right = m_buttonsLeft ? width - captionInset : start - 8 - captionGap;
    m_captionRect = QRectF(left, 0, std::max(right - left, 0.0), barHeight);

    updateShadow();
    update();
}

void Decoration::updateShadow()
{
    setShadow(window()->isMaximized() ? nullptr : shadowFor(isDark(), window()->isActive()));
    // rim of .glass
    setBorderOutline(window()->isMaximized()
                         ? KDecoration3::BorderOutline()
                         : KDecoration3::BorderOutline(1, lineColor(isDark()), KDecoration3::BorderRadius(radius)));
}

QColor Decoration::background() const
{
    // Header color of the color scheme: KDE app toolbars use it too, so they blend together.
    const auto group = window()->isActive() ? KDecoration3::ColorGroup::Active : KDecoration3::ColorGroup::Inactive;
    QColor color = window()->color(group, KDecoration3::ColorRole::TitleBar);
    // Their content below stays solid, so the glass of the title bar is denser.
    if (m_glass) {
        color.setAlphaF(.68);
    }
    return color;
}

bool Decoration::isDark() const
{
    return window()->color(KDecoration3::ColorGroup::Active, KDecoration3::ColorRole::TitleBar).lightnessF() < .5;
}

void Decoration::paint(QPainter *painter, const QRectF &repaintArea)
{
    if (m_bare) {
        return;
    }

    const qreal r = window()->isMaximized() ? 0 : radius;

    painter->save();
    painter->setRenderHint(QPainter::Antialiasing);
    painter->setPen(Qt::NoPen);
    painter->setBrush(background());
    // Only the top corners are round: the bottom of the rounded rectangle is cut off.
    painter->setClipRect(QRectF(0, 0, size().width(), barHeight), Qt::IntersectClip);
    painter->drawRoundedRect(QRectF(0, 0, size().width(), barHeight + r), r, r);

    // .bar h2
    QFont font(QStringLiteral("Inter"));
    font.setPixelSize(15);
    font.setWeight(QFont::Bold);
    font.setLetterSpacing(QFont::PercentageSpacing, 98);
    painter->setFont(font);
    painter->setPen(textColor(isDark(), window()->isActive()));
    const QString caption = QFontMetricsF(font).elidedText(window()->caption(), Qt::ElideRight, m_captionRect.width());
    painter->drawText(m_captionRect, Qt::AlignLeft | Qt::AlignVCenter | Qt::TextSingleLine, caption);
    painter->restore();

    for (Button *button : std::as_const(m_buttons)) {
        button->paint(painter, repaintArea);
    }
}

void Decoration::setGroupHovered(bool hovered)
{
    if (m_groupHovered != hovered) {
        m_groupHovered = hovered;
        update(titleBar());
    }
}

void Decoration::hoverEnterEvent(QHoverEvent *event)
{
    KDecoration3::Decoration::hoverEnterEvent(event);
    setGroupHovered(m_groupRect.contains(event->position()));
}

void Decoration::hoverMoveEvent(QHoverEvent *event)
{
    KDecoration3::Decoration::hoverMoveEvent(event);
    setGroupHovered(m_groupRect.contains(event->position()));
}

void Decoration::hoverLeaveEvent(QHoverEvent *event)
{
    KDecoration3::Decoration::hoverLeaveEvent(event);
    setGroupHovered(false);
}

} // namespace Aevum

#include "decoration.moc"
