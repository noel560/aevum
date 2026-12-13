// Aevum's title bar and window buttons following design/style.css (.win, .bar, .lights).
#pragma once

#include <KDecoration3/Decoration>
#include <KDecoration3/DecorationButton>

#include <QList>

namespace Aevum
{

class Button;

class Decoration : public KDecoration3::Decoration
{
    Q_OBJECT
public:
    explicit Decoration(QObject *parent, const QVariantList &args);

    bool init() override;
    void paint(QPainter *painter, const QRectF &repaintArea) override;

    // The pointer is over the button group: all three symbols show then.
    bool groupHovered() const { return m_groupHovered; }
    // Whether the title bar is dark. Comes from the window's color scheme, so it always matches the content.
    bool isDark() const;
    QColor background() const;

protected:
    void hoverEnterEvent(QHoverEvent *event) override;
    void hoverMoveEvent(QHoverEvent *event) override;
    void hoverLeaveEvent(QHoverEvent *event) override;

private:
    void readConfig();
    void updateLayout();
    void updateShadow();
    void setGroupHovered(bool hovered);

    QList<Button *> m_buttons; // left to right
    QRectF m_groupRect;
    QRectF m_captionRect;
    bool m_buttonsLeft = false;
    bool m_glass = false;
    // One of our apps: it draws its own header, the frame has no title bar.
    bool m_bare = false;
    bool m_groupHovered = false;
};

class Button : public KDecoration3::DecorationButton
{
    Q_OBJECT
public:
    Button(KDecoration3::DecorationButtonType type, Decoration *decoration);

    void paint(QPainter *painter, const QRectF &repaintArea) override;

    // Center of the circle. The clickable area is larger.
    QPointF center;
};

} // namespace Aevum
