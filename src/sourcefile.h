#pragma once

#include "textencoding.h"

#include <QByteArray>
#include <QString>
#include <QVariantList>

struct SourceFile {
    QByteArray originalBytes;
    TextEncoding encoding;
    QString savedText;
    QString text;
    QString preview;
    QVariantList issues;
    QVariantList structure;

    bool load(const QByteArray &bytes, const QByteArray &codec = {});
    bool modified() const { return text != savedText; }
    bool bytes(QByteArray *output) const;
    void analyse(const QString &format, const QString &path = {}, const QString &overrideGrammar = {});
};

QString sourceGrammar(const QString &format, const QString &path, const QString &text = {});
QVariantList sourceGrammars();
bool validSourceGrammar(const QString &grammar);
