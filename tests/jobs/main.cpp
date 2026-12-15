// A KIO copy as a KDE app makes it: QApplication with a desktop file name, KIOWidgets linked,
// so the job goes to KIO's dynamic job tracker. Prints how the job ended.
#include <KIO/CopyJob>
#include <KIO/JobUiDelegateFactory>
#include <KJobWidgets>
#include <QApplication>
#include <QTextStream>
#include <QUrl>
int main(int argc, char **argv)
{
    QApplication app(argc, argv);
    app.setDesktopFileName(QStringLiteral("org.kde.dolphin"));
    const QStringList args = app.arguments();
    auto *job = KIO::copy(QUrl::fromUserInput(args.at(1)), QUrl::fromUserInput(args.at(2)));
    job->setUiDelegate(KIO::createDefaultJobUiDelegate());
    job->uiDelegate()->setAutoErrorHandlingEnabled(false);
    QObject::connect(job, &KJob::result, [&](KJob *j) {
        QTextStream(stdout) << "result " << j->error() << " " << j->errorString() << Qt::endl;
        app.quit();
    });
    return app.exec();
}
