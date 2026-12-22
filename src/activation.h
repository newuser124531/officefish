#pragma once

#include <QObject>
#include <QStringList>
#include <QVariantMap>

class QQuickView;

namespace OfficeFishBus {
const QString Name = QStringLiteral("newuser124531.harbour-officefish");
const QString Path = QStringLiteral("/newuser124531/harbour_officefish");
const QString Interface = QStringLiteral("org.freedesktop.Application");
}

class DocumentActivation : public QObject
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "org.freedesktop.Application")

public:
    explicit DocumentActivation(QQuickView *view);
    Q_INVOKABLE void receiveSharedFile(const QString &path);

public slots:
    void Activate(const QVariantMap &platformData);
    void Open(const QStringList &uris, const QVariantMap &platformData);

signals:
    void documentRequested(const QString &path);

private:
    QQuickView *view_;
};
