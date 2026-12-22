#pragma once

#include <QByteArray>
#include <QString>

struct TextEncoding {
    QByteArray name = "UTF-8";
    QByteArray bom;
    QString newline = QStringLiteral("\n");
    QByteArray mixedEndings;

    bool decode(const QByteArray &bytes, const QByteArray &requested, QString *text, bool prefix = false);
    bool encode(const QString &text, QByteArray *bytes, const QString *previous = nullptr) const;
};
