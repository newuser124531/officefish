#include "fixedtext.h"

#include <QTextBoundaryFinder>
#include <QVariantMap>
#include <algorithm>
#include <cmath>
#include <limits>

int FixedText::nearest(const QPointF &point) const
{
    int best = -1;
    double distance = std::numeric_limits<double>::infinity();
    for (int i = 0; i < boxes.size(); ++i) {
        const auto &box = boxes.at(i);
        if (box.isEmpty())
            continue;
        const double dx = std::max({box.left() - point.x(), point.x() - box.right(), 0.0});
        const double dy = std::max({box.top() - point.y(), point.y() - box.bottom(), 0.0});
        const double score = dx * dx + dy * dy * 4;
        if (score < distance) {
            best = i;
            distance = score;
        }
    }
    return best;
}

QPair<int, int> FixedText::word(int index) const
{
    if (index < 0 || index >= text.size())
        return {-1, -1};
    QTextBoundaryFinder finder(QTextBoundaryFinder::Word, text);
    finder.setPosition(index);
    const int first = finder.isAtBoundary() ? index : finder.toPreviousBoundary();
    finder.setPosition(index);
    const int end = finder.toNextBoundary();
    return {qMax(0, first), end > index ? end : index + 1};
}

QVariantList FixedText::quads(int page, int first, int last) const
{
    QVariantList result;
    QRectF line;
    auto addLine = [&] {
        if (line.isEmpty())
            return;
        result.append(QVariantMap{{"page", page}, {"points", QVariantList{
            line.left(), line.top(), line.right(), line.top(),
            line.left(), line.bottom(), line.right(), line.bottom()}}});
        line = {};
    };
    for (int i = qMax(0, first); i < qMin(last, boxes.size()); ++i) {
        const auto &box = boxes.at(i);
        if (box.isEmpty()) {
            if (i < text.size() && text.at(i) == '\n')
                addLine();
            continue;
        }
        if (!line.isEmpty() && (std::abs(box.center().y() - line.center().y()) > line.height() * 0.6
                || box.left() > line.right() + line.height() * 2 || box.right() < line.left() - line.height() * 2))
            addLine();
        line = line.united(box);
    }
    addLine();
    return result;
}

QVector<int> FixedText::matches(const QString &query, Qt::CaseSensitivity sensitivity, bool whole) const
{
    QVector<int> result;
    if (query.isEmpty())
        return result;
    QTextBoundaryFinder boundary(QTextBoundaryFinder::Word, whole ? text : QString());
    int index = 0;
    while ((index = text.indexOf(query, index, sensitivity)) >= 0) {
        const int end = index + query.size();
        bool accepted = true;
        if (whole) {
            boundary.setPosition(index);
            const bool startWord = boundary.isAtBoundary();
            boundary.setPosition(end);
            accepted = startWord && boundary.isAtBoundary();
        }
        if (accepted)
            result.append(index);
        index = accepted ? end : index + 1;
    }
    return result;
}
