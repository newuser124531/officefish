#include "activation.h"
#include "localfile.h"

#include <QQuickItem>
#include <QQuickView>

DocumentActivation::DocumentActivation(QQuickView *view) : view_(view) {}

void DocumentActivation::Activate(const QVariantMap &)
{
    view_->show();
    QQuickItem *root = view_->rootObject();
    if (root && root->metaObject()->indexOfMethod("activate()") >= 0) {
        QMetaObject::invokeMethod(root, "activate");
        return;
    }
    view_->raise();
    view_->requestActivate();
}

void DocumentActivation::Open(const QStringList &uris, const QVariantMap &platformData)
{
    Activate(platformData);
    for (const QString &uri : uris) {
        const QString path = localFilePath(uri);
        if (!path.isEmpty())
            emit documentRequested(path);
    }
}

void DocumentActivation::receiveSharedFile(const QString &path)
{
    Open(QStringList{path}, {});
}
