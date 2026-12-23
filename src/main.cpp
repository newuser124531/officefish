#include "office.h"
#include "activation.h"
#include "documentinput.h"
#include "sourcestyler.h"
#include "uilanguage.h"

#include <QDBusConnection>
#include <QDBusConnectionInterface>
#include <QDBusError>
#include <QDBusMessage>
#include <QFileInfo>
#include <QGuiApplication>
#include <QDebug>
#include <QQmlContext>
#include <QQmlEngine>
#include <QQuickView>
#include <QTimer>
#include <QUrl>
#include <sailfishapp.h>

#include <memory>

namespace {
bool hasRunningInstance(const QDBusConnection &bus)
{
    return bus.interface() && bus.interface()->isServiceRegistered(OfficeFishBus::Name).value();
}

int forwardToInstance(const QDBusConnection &bus, const QStringList &args)
{
    QDBusMessage forward = QDBusMessage::createMethodCall(OfficeFishBus::Name, OfficeFishBus::Path,
        OfficeFishBus::Interface, args.isEmpty() ? QStringLiteral("Activate") : QStringLiteral("Open"));
    if (!args.isEmpty())
        forward << args;
    forward << QVariantMap{};
    const QDBusMessage reply = bus.call(forward, QDBus::Block, 5000);
    if (reply.type() == QDBusMessage::ReplyMessage)
        return 0;
    qWarning() << "OfficeFish could not activate the running instance:" << reply.errorMessage();
    return 1;
}
}

int main(int argc, char **argv)
{
    std::unique_ptr<QGuiApplication> app(SailfishApp::application(argc, argv));
    app->setApplicationName(QStringLiteral("harbour-officefish"));
    app->setOrganizationName(QStringLiteral("newuser124531"));
    app->setApplicationVersion(QStringLiteral(OFFICEFISH_VERSION));
    QStringList args = app->arguments().mid(1);
    const bool dbusLaunch = args.removeAll(QStringLiteral("--dbus")) > 0;
    for (QString &arg : args) {
        if (QUrl(arg).scheme().isEmpty())
            arg = QFileInfo(arg).absoluteFilePath();
    }
    QDBusConnection bus = QDBusConnection::sessionBus();
    if (!dbusLaunch && hasRunningInstance(bus))
        return forwardToInstance(bus, args);

    UiLanguage language;
    app->installTranslator(&language);
    qmlRegisterType<SourceStyler>("OfficeFish", 1, 0, "SourceStyler");
    qmlRegisterType<DocumentInput>("OfficeFish", 1, 0, "DocumentInput");
    std::unique_ptr<QQuickView> view(SailfishApp::createView());
    DocumentActivation activation(view.get());
    auto *provider = new FrameProvider;
    view->engine()->addImageProvider(QStringLiteral("officefish"), provider);
    Office office(provider);
    view->rootContext()->setContextProperty(QStringLiteral("office"), &office);
    view->rootContext()->setContextProperty(QStringLiteral("officeLanguage"), &language);
    view->rootContext()->setContextProperty(QStringLiteral("documentActivation"), &activation);
    view->setSource(SailfishApp::pathTo(QStringLiteral("qml/harbour-officefish.qml")));
    if (view->status() == QQuickView::Error)
        return 1;

    // Export the object before claiming the name so callers can open files immediately.
    const bool registered = bus.registerObject(OfficeFishBus::Path, &activation, QDBusConnection::ExportAllSlots)
        && bus.registerService(OfficeFishBus::Name);
    if (!registered && dbusLaunch)
        return 1;
    if (!registered && hasRunningInstance(bus))
        return forwardToInstance(bus, args);

    if (!registered)
        qWarning() << "OfficeFish D-Bus activation unavailable:" << bus.lastError().message();

    if (!dbusLaunch) {
        view->show();
        QTimer::singleShot(0, &activation, [&activation, args] { activation.Open(args, {}); });
    }
    return app->exec();
}
