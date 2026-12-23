#pragma once

#include <QJsonArray>
#include <QTranslator>
#include <QVariant>

// The interface language is independent of document content and keyboard languages.
class UiLanguage final : public QTranslator
{
    Q_OBJECT
    Q_PROPERTY(QVariantList choices READ choices CONSTANT)
    Q_PROPERTY(QString preference READ preference NOTIFY preferenceChanged)
    Q_PROPERTY(QString active READ active CONSTANT)
    Q_PROPERTY(bool restartNeeded READ restartNeeded NOTIFY preferenceChanged)

public:
    UiLanguage();

    static QString match(const QStringList &candidates, const QJsonArray &languages);
    QVariantList choices() const;
    QString preference() const { return preference_; }
    QString active() const { return active_; }
    bool restartNeeded() const { return preference_ != initialPreference_; }
    Q_INVOKABLE bool select(const QString &code);

    QString translate(const char *context, const char *sourceText, const char *disambiguation = nullptr,
                      int n = -1) const override;
    bool isEmpty() const override { return catalogue_.isEmpty(); }

signals:
    void preferenceChanged();

private:
    QJsonArray languages_;
    QVariantMap catalogue_;
    QString preference_;
    QString initialPreference_;
    QString active_;
};
