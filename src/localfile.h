#pragma once

#include <QDir>
#include <QString>
#include <QUrl>

inline QString localFilePath(const QString &argument)
{
    if (argument.contains(QChar(0)))
        return {};
    if (argument.startsWith(QLatin1Char('/')))
        return QDir::cleanPath(argument);
    QUrl uri(argument, QUrl::StrictMode);
    if (!uri.isValid() || !uri.isLocalFile() || uri.hasQuery() || uri.hasFragment()
            || (!uri.host().isEmpty() && uri.host() != QStringLiteral("localhost")))
        return {};
    uri.setAuthority(QString());
    const QString path = uri.toLocalFile();
    return path.startsWith(QLatin1Char('/')) && !path.contains(QChar(0)) ? QDir::cleanPath(path) : QString();
}
