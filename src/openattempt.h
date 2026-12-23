#pragma once

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QLockFile>
#include <QSaveFile>
#include <QStandardPaths>
#include <QVariantMap>

// The journal covers the opening operation only. Recovery drafts live separately.
class OpenAttempt final
{
public:
    explicit OpenAttempt(const QString &name)
        : journal_(journalPath()), lock_(journal_ + ".lock"), name_(name)
    {
        lock_.setStaleLockTime(0);
        if (!journal_.isEmpty() && QDir().mkpath(QFileInfo(journal_).absolutePath()) && lock_.tryLock())
            record({});
    }

    ~OpenAttempt()
    {
        if (lock_.isLocked())
            QFile::remove(journal_);
    }

    void record(const QString &workspace)
    {
        if (!lock_.isLocked())
            return;
        QSaveFile file(journal_);
        if (!file.open(QIODevice::WriteOnly)
                || !file.setPermissions(QFileDevice::ReadOwner | QFileDevice::WriteOwner))
            return;
        const QByteArray data = QJsonDocument::fromVariant(
            QVariantMap{{"name", name_}, {"workspace", workspace}}).toJson(QJsonDocument::Compact);
        if (file.write(data) == data.size())
            file.commit();
    }

    static QString recover()
    {
        const QString path = journalPath();
        if (path.isEmpty() || !QFileInfo::exists(path))
            return {};
        QLockFile lock(path + ".lock");
        lock.setStaleLockTime(0);
        if (!lock.tryLock())
            return {};
        QFile file(path);
        if (!file.open(QIODevice::ReadOnly))
            return {};
        const auto json = QJsonDocument::fromJson(file.read(16384)).toVariant().toMap();
        file.close();
        QFile::remove(path);

        const QFileInfo workspace(json.value("workspace").toString());
        const QString cache = QStandardPaths::writableLocation(QStandardPaths::CacheLocation);
        const QString directory = QFileInfo(cache).canonicalFilePath();
        // Only remove the app's interrupted temporary directory, never the source file.
        if (!directory.isEmpty() && workspace.isDir() && !workspace.isSymLink()
                && workspace.fileName().startsWith("document-")
                && workspace.canonicalFilePath() == directory + '/' + workspace.fileName())
            QDir(workspace.canonicalFilePath()).removeRecursively();
        return json.value("name").toString();
    }

private:
    static QString journalPath()
    {
        const QString data = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
        return data.isEmpty() ? QString() : QDir(data).filePath("open-attempt.json");
    }

    QString journal_;
    QLockFile lock_;
    QString name_;
};
