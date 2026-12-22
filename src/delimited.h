#pragma once

#include "textencoding.h"

#include <QVariantMap>
#include <QVector>

using TableRows = QVector<QStringList>;

struct DelimitedFile {
    TextEncoding encoding;
    QChar separator = ',';
    QChar decimal = '.';

    bool load(const QByteArray &bytes, const QByteArray &codec, QChar delimiter,
              QChar decimalMark, TableRows *rows, QString *error, bool prefix = false);
    QByteArray engineCsv(const TableRows &rows) const;
    bool encode(const TableRows &rows, QByteArray *bytes) const;
};

bool parseTable(const QString &text, QChar separator, TableRows *rows, QString *error, bool prefix = false);
QChar dialectCharacter(const QVariantMap &options, const QString &key);
QVariantMap previewTable(const QString &path, const QVariantMap &options);
QString tableText(const TableRows &rows, QChar separator, QChar decimalFrom = '.', QChar decimalTo = '.');
