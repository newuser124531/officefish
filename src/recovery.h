#pragma once

#include <QByteArray>
#include <QString>
#include <QVariant>

struct RecoveryEntry {
    QString id;
    QString original;
    QString format;
    QString snapshot;
    QByteArray originalDigest;
    QVariantMap options;
    QString updated;
    bool valid() const { return !snapshot.isEmpty(); }
};

// App-owned storage. A manifest is committed only after its complete document is available.
class RecoveryStore
{
public:
    explicit RecoveryStore(const QString &directory);
    static QString directory();
    static QString newId();
    QVariantList entries() const;
    RecoveryEntry entry(const QString &id) const;
    bool save(const RecoveryEntry &entry, const QString &source) const;
    bool discard(const QString &id) const;

private:
    QString root_;
};
