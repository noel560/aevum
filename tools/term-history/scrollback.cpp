// The length of QMLTermWidget's history. Its QML type (QMLTermSession) can only be asked for
// it: KSession::setHistorySize is exported by the library but is neither a property nor a slot.
// This module calls it, for Terminal's settings (shell/terminal/Scrollback.qml).
#include <QObject>
#include <QQmlExtensionPlugin>
#include <qqml.h>

// The library installs no headers; only the member used here is declared.
class KSession : public QObject
{
public:
    void setHistorySize(int lines);
};

class Scrollback : public QObject
{
    Q_OBJECT
public:
    Q_INVOKABLE void apply(QObject *session, int lines)
    {
        if (session && session->inherits("KSession") && lines > 0)
            static_cast<KSession *>(session)->setHistorySize(lines);
    }
};

class Plugin : public QQmlExtensionPlugin
{
    Q_OBJECT
    Q_PLUGIN_METADATA(IID QQmlExtensionInterface_iid)
public:
    void registerTypes(const char *uri) override { qmlRegisterType<Scrollback>(uri, 1, 0, "Scrollback"); }
};

#include "scrollback.moc"
