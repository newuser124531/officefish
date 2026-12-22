#pragma once

#include <QObject>
#include <QPointer>
#include <QQuickTextDocument>
#include <QSyntaxHighlighter>
#include <QVariantMap>

class SourceStyler : public QObject
{
    Q_OBJECT
public:
    using QObject::QObject;

    Q_INVOKABLE void install(QQuickTextDocument *document, const QString &format, bool dark);
    Q_INVOKABLE QVariantMap find(const QString &text, const QString &query, int start,
                                 bool forward, bool matchCase, bool whole) const;
    Q_INVOKABLE int countMatches(const QString &text, const QString &query, bool matchCase, bool whole) const;
    Q_INVOKABLE int replace(QQuickTextDocument *document, const QString &text, const QString &query,
                            const QString &replacement, int first, int last, bool all, bool matchCase, bool whole) const;

private:
    QPointer<QSyntaxHighlighter> highlighter_;
};
