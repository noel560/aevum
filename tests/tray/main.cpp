// Tray icons for the nested tests (tests/tray/icons.sh): white, black, gray with a red dot, a black
// disc with a white mark, a colored one, and those named as arguments, from the icon theme.
#include <QApplication>
#include <QPainter>
#include <QSystemTrayIcon>
#include <functional>

static QIcon drawn(const std::function<void(QPainter &)> &draw)
{
    QPixmap picture(64, 64);
    picture.fill(Qt::transparent);
    QPainter p(&picture);
    p.setRenderHint(QPainter::Antialiasing);
    p.setPen(Qt::NoPen);
    draw(p);
    return picture;
}

static void ring(QPainter &p, const QColor &color)
{
    p.setPen(QPen(color, 9));
    p.drawEllipse(10, 10, 44, 44);
    p.drawLine(32, 22, 32, 42);
    p.setPen(Qt::NoPen);
}

int main(int argc, char **argv)
{
    QApplication app(argc, argv);
    QList<QIcon> icons{
        drawn([](QPainter &p) { ring(p, Qt::white); }),
        drawn([](QPainter &p) { ring(p, Qt::black); }),
        drawn([](QPainter &p) { ring(p, QColor(90, 90, 90)); p.setBrush(QColor(230, 40, 50)); p.drawEllipse(40, 40, 22, 22); }),
        drawn([](QPainter &p) {
            p.setBrush(Qt::black); p.drawEllipse(4, 4, 56, 56);
            p.setPen(QPen(Qt::white, 6));
            for (int i = 0; i < 3; i++) p.drawLine(16 + 2 * i, 22 + 10 * i, 48 - 2 * i, 22 + 10 * i);
        }),
        drawn([](QPainter &p) { p.setBrush(QColor(30, 190, 90)); p.drawEllipse(4, 4, 56, 56); }),
    };
    for (int i = 1; i < argc; i++)
        icons << QIcon::fromTheme(argv[i]);
    for (const QIcon &icon : icons)
        (new QSystemTrayIcon(icon, &app))->show();
    return app.exec();
}
