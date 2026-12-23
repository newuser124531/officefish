#pragma once

#include <QImage>
#include <QList>
#include <QString>
#include <functional>

bool writeSlideHandout(const QString &path, const QList<int> &slides, const std::function<QImage(int)> &render);
