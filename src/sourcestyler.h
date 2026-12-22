#pragma once

#include <QObject>
#include <QPointer>
#include <QQuickTextDocument>
#include <QSyntaxHighlighter>

class SourceStyler : public QObject
{
    Q_OBJECT
public:
    using QObject::QObject;

    Q_INVOKABLE void install(QQuickTextDocument *document, const QString &format, bool dark);

private:
    QPointer<QSyntaxHighlighter> highlighter_;
};
