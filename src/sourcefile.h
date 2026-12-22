#pragma once

#include <QByteArray>
#include <QString>
#include <QVariantList>

struct SourceFile {
    QByteArray originalBytes;
    QByteArray newline = "\n";
    QString savedText;
    QString text;
    QString preview;
    QVariantList issues;
    bool bom = false;

    bool load(const QByteArray &bytes);
    bool modified() const { return text != savedText; }
    QByteArray bytes() const;
    void analyse(const QString &format);
};
