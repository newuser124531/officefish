#pragma once

#include <QByteArray>
#include <QString>
#include <QVariantList>

struct SourceFile {
    static constexpr int MaxBytes = 2 * 1024 * 1024;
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
