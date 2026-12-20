// Fake MPRIS player for testing the shell's media widget (shell/MediaMini.qml, MediaCard.qml):
//
//   fakeplayer <bus-name-suffix> <identity> <title> <artist> <length-seconds> [noart]
//
// It registers org.mpris.MediaPlayer2.<suffix>; stdin commands change its state:
//   play | pause | stop | title <text> | artist <text> | art on|off | artfile <picture> | quit
// (artfile: that picture as the cover instead of the drawn one; empty: the drawn one again;
// an http:// address is passed on as the cover's address, e.g. from tests/media/slow-image.py)
// Position advances while playing, Play/Pause/Next/Previous/Seek from the shell work.
#include <QCoreApplication>
#include <QGuiApplication>
#include <QDBusAbstractAdaptor>
#include <QDBusConnection>
#include <QDBusMessage>
#include <QDBusObjectPath>
#include <QElapsedTimer>
#include <QImage>
#include <QPainter>
#include <QSocketNotifier>
#include <QStandardPaths>
#include <QTextStream>
#include <QUrl>
#include <unistd.h>

class Player;

class Root : public QDBusAbstractAdaptor {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.mpris.MediaPlayer2")
    Q_PROPERTY(bool CanQuit READ t CONSTANT)
    Q_PROPERTY(bool CanRaise READ f CONSTANT)
    Q_PROPERTY(bool HasTrackList READ f CONSTANT)
    Q_PROPERTY(QString Identity READ identity CONSTANT)
    Q_PROPERTY(QString DesktopEntry READ identity CONSTANT)
    Q_PROPERTY(QStringList SupportedUriSchemes READ none CONSTANT)
    Q_PROPERTY(QStringList SupportedMimeTypes READ none CONSTANT)
public:
    Root(QObject *p, QString id) : QDBusAbstractAdaptor(p), m_id(id) {}
    bool t() const { return true; }
    bool f() const { return false; }
    QString identity() const { return m_id; }
    QStringList none() const { return {}; }
public slots:
    void Quit() { QCoreApplication::quit(); }
    void Raise() {}
private:
    QString m_id;
};

class Player : public QDBusAbstractAdaptor {
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.mpris.MediaPlayer2.Player")
    Q_PROPERTY(QString PlaybackStatus READ status)
    Q_PROPERTY(QVariantMap Metadata READ metadata)
    Q_PROPERTY(qlonglong Position READ position)
    Q_PROPERTY(double Volume READ volume WRITE setVolume)
    Q_PROPERTY(double Rate READ rate)
    Q_PROPERTY(bool CanGoNext READ yes)
    Q_PROPERTY(bool CanGoPrevious READ yes)
    Q_PROPERTY(bool CanPlay READ yes)
    Q_PROPERTY(bool CanPause READ yes)
    Q_PROPERTY(bool CanSeek READ yes)
    Q_PROPERTY(bool CanControl READ yes)
public:
    Player(QObject *p, QString title, QString artist, qint64 seconds, bool art)
        : QDBusAbstractAdaptor(p), m_title(title), m_artist(artist), m_length(seconds * 1000000), m_art(art) {
        m_clock.start();
        makeArt();
    }
    bool yes() const { return true; }
    double rate() const { return 1; }
    double volume() const { return m_volume; }
    void setVolume(double v) { m_volume = v; }
    QString status() const { return m_status; }
    qlonglong position() const { return m_base + (m_status == "Playing" ? m_clock.elapsed() * 1000 : 0); }
    QVariantMap metadata() const {
        QVariantMap m;
        m["mpris:trackid"] = QVariant::fromValue(QDBusObjectPath(QStringLiteral("/track/%1").arg(m_track)));
        m["mpris:length"] = QVariant::fromValue<qlonglong>(m_length);
        if (!m_title.isEmpty())
            m["xesam:title"] = m_title;
        if (!m_artist.isEmpty())
            m["xesam:artist"] = QStringList{m_artist};
        if (m_art)
            m["mpris:artUrl"] = m_given.startsWith("http://") ? m_given : QUrl::fromLocalFile(m_artFile).toString();
        return m;
    }
    void setStatus(const QString &s) {
        m_base = position();
        m_status = s;
        m_clock.restart();
        notify({{"PlaybackStatus", s}});
    }
    void edit(const QString &what, const QString &value) {
        if (what == "title") m_title = value;
        if (what == "artist") m_artist = value;
        if (what == "art") m_art = value == "on";
        if (what == "artfile") m_given = value;
        m_track++;
        makeArt();
        notify({{"Metadata", metadata()}});
    }
public slots:
    void Play() { setStatus("Playing"); }
    void Pause() { setStatus("Paused"); }
    void PlayPause() { setStatus(m_status == "Playing" ? "Paused" : "Playing"); }
    void Stop() { m_base = 0; setStatus("Stopped"); }
    void Next() { m_track++; m_base = 0; m_clock.restart(); m_title += " (next)"; notify({{"Metadata", metadata()}}); }
    void Previous() { m_track++; m_base = 0; m_clock.restart(); notify({{"Metadata", metadata()}}); }
    void Seek(qlonglong offset) { SetPosition(QDBusObjectPath(), position() + offset); }
    void SetPosition(const QDBusObjectPath &, qlonglong pos) {
        m_base = qBound<qlonglong>(0, pos, m_length);
        m_clock.restart();
        emit Seeked(m_base);
    }
signals:
    void Seeked(qlonglong position);
private:
    void notify(const QVariantMap &changed) {
        auto msg = QDBusMessage::createSignal("/org/mpris/MediaPlayer2", "org.freedesktop.DBus.Properties", "PropertiesChanged");
        msg << "org.mpris.MediaPlayer2.Player" << changed << QStringList();
        QDBusConnection::sessionBus().send(msg);
    }
    void makeArt() {
        if (!m_given.isEmpty()) {
            m_artFile = m_given;
            return;
        }
        m_artFile = QStandardPaths::writableLocation(QStandardPaths::TempLocation)
            + QStringLiteral("/fakeplayer-%1-%2.png").arg(getpid()).arg(m_track);
        QImage img(400, 400, QImage::Format_RGB32);
        QPainter p(&img);
        QLinearGradient g(0, 0, 400, 400);
        g.setColorAt(0, QColor::fromHsv((m_title.size() * 47) % 360, 200, 230));
        g.setColorAt(1, QColor::fromHsv((m_title.size() * 47 + 90) % 360, 220, 120));
        p.fillRect(img.rect(), g);
        p.setPen(Qt::white);
        p.setFont(QFont("sans", 90, QFont::Bold));
        p.drawText(img.rect(), Qt::AlignCenter, m_title.left(2).toUpper());
        p.end();
        img.save(m_artFile);
    }
    QString m_given;
    QString m_title, m_artist, m_artFile, m_status = "Paused";
    qlonglong m_length, m_base = 0;
    double m_volume = 1;
    bool m_art;
    int m_track = 1;
    QElapsedTimer m_clock;
};

int main(int argc, char **argv) {
    qputenv("QT_QPA_PLATFORM", "offscreen");
    QGuiApplication app(argc, argv);
    if (argc < 6) {
        QTextStream(stderr) << "usage: fakeplayer suffix identity title artist seconds [noart]\n";
        return 2;
    }
    auto *obj = new QObject;
    new Root(obj, argv[2]);
    auto *player = new Player(obj, argv[3], argv[4], QString(argv[5]).toLongLong(), argc < 7);
    auto bus = QDBusConnection::sessionBus();
    bus.registerObject("/org/mpris/MediaPlayer2", obj);
    bus.registerService(QStringLiteral("org.mpris.MediaPlayer2.") + argv[1]);

    QSocketNotifier in(0, QSocketNotifier::Read);
    // Raw reads: a buffered stream would read ahead and leave lines waiting without a new signal.
    QObject::connect(&in, &QSocketNotifier::activated, [&] {
        static QByteArray pending;
        char chunk[4096];
        const ssize_t got = ::read(0, chunk, sizeof chunk);
        if (got <= 0) { QCoreApplication::quit(); return; }
        pending.append(chunk, got);
        int end;
        while ((end = pending.indexOf('\n')) >= 0) {
            const QString line = QString::fromUtf8(pending.left(end));
            pending.remove(0, end + 1);
            const QString cmd = line.section(' ', 0, 0), arg = line.section(' ', 1);
            if (cmd == "play") player->Play();
            else if (cmd == "pause") player->Pause();
            else if (cmd == "stop") player->Stop();
            else if (cmd == "quit") QCoreApplication::quit();
            else if (!cmd.isEmpty()) player->edit(cmd, arg);
        }
    });
    return app.exec();
}
#include "main.moc"
