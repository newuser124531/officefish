#pragma once

#include <QStringList>
#include <QVariantList>

struct FileFormat {
    QString id;
    QString kind;
    QString save;
    QString label;
    QStringList extensions;
    QStringList mimeTypes;
    bool create = false;
    QStringList exports;

    bool valid() const { return !id.isEmpty(); }
    bool source() const { return kind == QStringLiteral("source"); }
    bool delimited() const { return kind == QStringLiteral("table"); }
};

QList<FileFormat> fileFormats();
FileFormat formatForSuffix(const QString &suffix);
FileFormat detectFormat(const QString &path, QString *error);
QVariantList creationFormats();
