#pragma once

#include <QObject>
#include <QPointer>
#include <QQuickTextDocument>
#include <QSyntaxHighlighter>
#include <QVariantMap>
#include "sourcesearch.h"

class SourceStyler : public QObject
{
    Q_OBJECT
public:
    using QObject::QObject;

    Q_INVOKABLE void install(QQuickTextDocument *document, const QString &format, bool dark);
    Q_INVOKABLE void showWhitespace(QQuickTextDocument *document, bool enabled) const;
    Q_INVOKABLE QVariantList brackets(const QString &text, int caret, const QString &grammar) const;
    Q_INVOKABLE QVariantMap find(const QString &text, const QString &query, int start,
                                 bool forward, bool matchCase, bool whole, bool regex) const;
    Q_INVOKABLE QVariantMap preview(QQuickTextDocument *document, const QString &text, const QString &query,
                                    const QString &replacement, bool matchCase, bool whole, bool regex);
    Q_INVOKABLE QVariantMap applyPreview(QQuickTextDocument *document);
    Q_INVOKABLE QVariantMap replace(QQuickTextDocument *document, const QString &text, const QString &query,
                                    const QString &replacement, int first, int last, bool matchCase, bool whole, bool regex) const;
    Q_INVOKABLE void clearPreview();

private:
    QPointer<QSyntaxHighlighter> highlighter_;
    QPointer<QTextDocument> previewDocument_;
    SourceSearchResult preview_;
    int previewRevision_ = -1;
};
