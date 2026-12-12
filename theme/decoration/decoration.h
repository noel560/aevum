// Az Aevum címsora és ablakgombjai a design/style.css (.win, .bar, .lights) alapján.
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

    // Az egér a gombcsoport fölött van: ilyenkor mindhárom jel látszik.
    bool groupHovered() const { return m_groupHovered; }
    // Sötét-e a címsor. Az ablak színsémájából jön, így mindig illik a tartalomhoz.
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

    QList<Button *> m_buttons; // balról jobbra
    QRectF m_groupRect;
    QRectF m_captionRect;
    bool m_buttonsLeft = false;
    bool m_groupHovered = false;
};

class Button : public KDecoration3::DecorationButton
{
    Q_OBJECT
public:
    Button(KDecoration3::DecorationButtonType type, Decoration *decoration);

    void paint(QPainter *painter, const QRectF &repaintArea) override;

    // A kör közepe. A kattintható terület ennél nagyobb.
    QPointF center;
};

} // namespace Aevum
