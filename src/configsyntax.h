#pragma once

#include <QString>
#include <QVariantList>

void analyseConfig(const QString &grammar, const QString &text, QVariantList &issues, QVariantList &structure);
QString indentJson(const QString &text);
