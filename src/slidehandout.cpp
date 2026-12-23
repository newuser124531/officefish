#include "slidehandout.h"

#include <QPageLayout>
#include <QPageSize>
#include <QPainter>
#include <QPdfWriter>
#include <QSaveFile>

bool writeSlideHandout(const QString &path, const QList<int> &slides, const std::function<QImage(int)> &render)
{
    if (slides.isEmpty())
        return false;
    QSaveFile output(path);
    if (!output.open(QIODevice::WriteOnly))
        return false;
    {
        QPdfWriter writer(&output);
        writer.setResolution(144);
        if (!writer.setPageLayout(QPageLayout(QPageSize(QPageSize::A4), QPageLayout::Portrait,
                                              QMarginsF(12, 12, 12, 12))))
            return false;
        QPainter painter;
        if (!painter.begin(&writer))
            return false;
        painter.setRenderHint(QPainter::SmoothPixmapTransform);
        const QRect page = painter.viewport();
        const int gap = writer.resolution() / 5;
        const QSize slot((page.width() - gap) / 2, (page.height() - gap) / 2);
        for (int i = 0; i < slides.size(); ++i) {
            const int cell = i % 4;
            if (i > 0 && cell == 0 && !writer.newPage())
                return false;
            const QImage image = render(slides.at(i));
            if (image.isNull())
                return false;
            const QPoint origin = page.topLeft() + QPoint((cell % 2) * (slot.width() + gap),
                                                          (cell / 2) * (slot.height() + gap));
            const QSize size = image.size().scaled(slot, Qt::KeepAspectRatio).expandedTo(QSize(1, 1));
            const QPoint centered = origin + QPoint((slot.width() - size.width()) / 2,
                                                    (slot.height() - size.height()) / 2);
            const QRect bounds(centered, size);
            painter.drawImage(bounds, image);
            painter.setPen(Qt::lightGray);
            painter.drawRect(bounds.adjusted(0, 0, -1, -1));
        }
        if (!painter.end())
            return false;
    }
    return output.commit();
}
