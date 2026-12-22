#include "recovery.h"

#include <QDateTime>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QSaveFile>
#include <QStandardPaths>
#include <QUuid>

#include <algorithm>

namespace {
const auto PrivateDirectory = QFileDevice::ReadOwner | QFileDevice::WriteOwner | QFileDevice::ExeOwner;
const auto PrivateFile = QFileDevice::ReadOwner | QFileDevice::WriteOwner;

bool identifier(const QString &value)
{
    static const QRegularExpression pattern(QStringLiteral("^[0-9a-f]{32}$"));
    return pattern.match(value).hasMatch();
}

bool safeDirectory(const QString &path)
{
    const QFileInfo info(path);
    return QDir::isAbsolutePath(path) && info.isDir() && !info.isSymLink()
        && info.absoluteFilePath() == info.canonicalFilePath();
}

bool privateDirectory(const QString &path)
{
    return !path.isEmpty() && QDir().mkpath(path) && safeDirectory(path)
        && QFile::setPermissions(path, PrivateDirectory);
}

bool privateWrite(const QString &path, const QByteArray &bytes)
{
    QSaveFile file(path);
    file.setDirectWriteFallback(false);
    return file.open(QIODevice::WriteOnly) && file.setPermissions(PrivateFile)
        && file.write(bytes) == bytes.size() && file.commit();
}

bool privateCopy(const QString &source, const QString &target)
{
    QFile input(source);
    QSaveFile output(target);
    output.setDirectWriteFallback(false);
    if (!input.open(QIODevice::ReadOnly) || !output.open(QIODevice::WriteOnly)
            || !output.setPermissions(PrivateFile))
        return false;
    while (!input.atEnd()) {
        const auto block = input.read(128 * 1024);
        if (block.isEmpty() || output.write(block) != block.size())
            return false;
    }
    return output.commit();
}

QVariantMap safeOptions(const QVariantMap &options)
{
    QVariantMap result;
    for (const QString &key : {QStringLiteral("asText"), QStringLiteral("encoding"),
             QStringLiteral("delimiter"), QStringLiteral("decimal"), QStringLiteral("sourceGrammar"),
             QStringLiteral("recoveryEncodingChanged")}) {
        if (options.contains(key))
            result.insert(key, options.value(key));
    }
    result.insert("imported", true);
    return result;
}
}

RecoveryStore::RecoveryStore(const QString &directory) : root_(directory) {}

QString RecoveryStore::directory()
{
    const QString data = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    return data.isEmpty() ? QString() : QDir(data).filePath(QStringLiteral("recovery"));
}

QString RecoveryStore::newId()
{
    return QUuid::createUuid().toString().remove('{').remove('}').remove('-');
}

RecoveryEntry RecoveryStore::entry(const QString &id) const
{
    if (!identifier(id) || !safeDirectory(root_))
        return {};
    const QString folder = QDir(root_).filePath(id);
    if (!safeDirectory(folder))
        return {};
    const QString manifestPath = QDir(folder).filePath("draft.json");
    if (QFileInfo(manifestPath).isSymLink())
        return {};
    QFile manifest(manifestPath);
    if (!manifest.open(QIODevice::ReadOnly) || manifest.size() > 65536)
        return {};
    const auto json = QJsonDocument::fromJson(manifest.readAll()).object();
    const QString revision = json.value("revision").toString();
    const QString original = json.value("original").toString();
    const QString format = json.value("format").toString();
    const auto digest = QByteArray::fromHex(json.value("digest").toString().toLatin1());
    static const QRegularExpression extension(QStringLiteral("^[a-z0-9]{1,12}$"));
    if (json.value("version").toInt() != 1 || !identifier(revision) || !QDir::isAbsolutePath(original)
            || !extension.match(format).hasMatch() || digest.size() != 32)
        return {};
    const QString snapshot = QDir(folder).filePath(revision + '.' + format);
    const QFileInfo info(snapshot);
    if (!info.isFile() || info.isSymLink() || info.size() != qint64(json.value("bytes").toDouble(-1)))
        return {};
    return {id, original, format, snapshot, digest, safeOptions(json.value("options").toObject().toVariantMap()),
            json.value("updated").toString()};
}

QVariantList RecoveryStore::entries() const
{
    QVariantList list;
    if (!safeDirectory(root_))
        return list;
    for (const QString &name : QDir(root_).entryList(QDir::Dirs | QDir::NoDotAndDotDot | QDir::NoSymLinks)) {
        const auto draft = entry(name);
        if (draft.valid())
            list.append(QVariantMap{{"id", draft.id}, {"name", QFileInfo(draft.original).fileName()},
                {"original", draft.original}, {"format", draft.format}, {"updated", draft.updated}});
    }
    std::sort(list.begin(), list.end(), [](const QVariant &left, const QVariant &right) {
        return left.toMap().value("updated").toString() > right.toMap().value("updated").toString();
    });
    return list;
}

bool RecoveryStore::save(const RecoveryEntry &draft, const QString &source) const
{
    static const QRegularExpression extension(QStringLiteral("^[a-z0-9]{1,12}$"));
    if (!identifier(draft.id) || !QDir::isAbsolutePath(draft.original) || draft.originalDigest.size() != 32
            || !extension.match(draft.format).hasMatch() || !QFileInfo(source).isFile() || !privateDirectory(root_))
        return false;
    const QString folder = QDir(root_).filePath(draft.id);
    if (!privateDirectory(folder))
        return false;
    const QString revision = newId();
    const QString snapshot = QDir(folder).filePath(revision + '.' + draft.format);
    if (!privateCopy(source, snapshot))
        return false;
    const QJsonObject manifest{{"version", 1}, {"revision", revision}, {"original", draft.original},
        {"format", draft.format}, {"digest", QString::fromLatin1(draft.originalDigest.toHex())},
        {"bytes", double(QFileInfo(snapshot).size())},
        {"updated", QDateTime::currentDateTimeUtc().toString(QStringLiteral("yyyy-MM-dd'T'HH:mm:ss.zzz'Z'"))},
        {"options", QJsonObject::fromVariantMap(safeOptions(draft.options))}};
    if (!privateWrite(QDir(folder).filePath("draft.json"), QJsonDocument(manifest).toJson(QJsonDocument::Compact))) {
        QFile::remove(snapshot);
        return false;
    }
    // Remove older generations only after the new manifest is committed.
    for (const auto &file : QDir(folder).entryInfoList(QDir::Files | QDir::NoSymLinks)) {
        if (file.absoluteFilePath() != snapshot && identifier(file.completeBaseName()))
            QFile::remove(file.absoluteFilePath());
    }
    return true;
}

bool RecoveryStore::discard(const QString &id) const
{
    if (!identifier(id) || !safeDirectory(root_))
        return false;
    const QString folder = QDir(root_).filePath(id);
    return !QFileInfo::exists(folder) || (safeDirectory(folder) && QDir(folder).removeRecursively());
}
