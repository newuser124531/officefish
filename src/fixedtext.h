#pragma once

#include <QRectF>
#include <QString>
#include <QVariantList>
#include <QVector>

// Text positions and boxes have the same UTF-16 indexing as Euro-Office.
struct FixedText {
    QString text;
    QVector<QRectF> boxes;

    int nearest(const QPointF &point) const;
    QPair<int, int> word(int index) const;
    QVariantList quads(int page, int first, int last) const;
    QVector<int> matches(const QString &query, Qt::CaseSensitivity sensitivity, bool whole) const;
};
