#include "filepublish.h"

#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QSaveFile>
#include <QTemporaryDir>

#include <cerrno>
#include <fcntl.h>
#include <sys/stat.h>
#include <sys/syscall.h>
#include <unistd.h>

namespace {
struct FileIdentity {
    struct stat status {};
    bool valid = false;

    explicit FileIdentity(const QString &path)
        : valid(::lstat(QFile::encodeName(path).constData(), &status) == 0) {}

    bool samePlace(const FileIdentity &other) const
    {
        return valid && other.valid && status.st_dev == other.status.st_dev && status.st_ino == other.status.st_ino;
    }

    bool sameFile(const FileIdentity &other) const
    {
        return samePlace(other) && S_ISREG(status.st_mode) && S_ISREG(other.status.st_mode)
            && status.st_size == other.status.st_size
            && status.st_mtim.tv_sec == other.status.st_mtim.tv_sec
            && status.st_mtim.tv_nsec == other.status.st_mtim.tv_nsec
            && status.st_ctim.tv_sec == other.status.st_ctim.tv_sec
            && status.st_ctim.tv_nsec == other.status.st_ctim.tv_nsec;
    }
};
}

QByteArray fingerprint(const QString &path)
{
    const FileIdentity before(path);
    QFile file(path);
    if (!before.valid || !S_ISREG(before.status.st_mode) || QFileInfo(path).canonicalFilePath() != path
            || !file.open(QIODevice::ReadOnly))
        return {};
    QCryptographicHash hash(QCryptographicHash::Sha256);
    return hash.addData(&file) && before.sameFile(FileIdentity(path)) ? hash.result() : QByteArray();
}

QString writeError(const QFileDevice &file)
{
    if (file.error() == QFileDevice::ResourceError)
        return QStringLiteral("There is insufficient storage to write this file.");
    if (file.error() == QFileDevice::PermissionsError)
        return QStringLiteral("OfficeFish does not have permission to write here.");
    return QStringLiteral("Could not write the file. %1").arg(file.errorString());
}

bool replaceOriginal(const QString &source, const QString &target, QByteArray &original,
                     QString *message, const std::function<void()> &beforeCommit)
{
    const FileIdentity destination(target);
    const QString parent = QFileInfo(target).absolutePath();
    const FileIdentity folder(parent);
    if (original.isEmpty() || !destination.valid || !S_ISREG(destination.status.st_mode)
            || QFileInfo(target).canonicalFilePath() != target) {
        *message = QStringLiteral("The original changed on disk. Use Save a copy.");
        return false;
    }
    QFile file(source);
    QSaveFile output(target);
    output.setDirectWriteFallback(false);
    if (!file.open(QIODevice::ReadOnly) || !output.open(QIODevice::WriteOnly | QIODevice::Unbuffered)) {
        *message = !file.isOpen() ? file.errorString() : writeError(output);
        return false;
    }
    QCryptographicHash saved(QCryptographicHash::Sha256);
    while (!file.atEnd()) {
        const QByteArray bytes = file.read(128 * 1024);
        if (bytes.isEmpty() || output.write(bytes) != bytes.size()) {
            *message = output.error() == QFileDevice::NoError ? file.errorString() : writeError(output);
            return false;
        }
        saved.addData(bytes);
    }
    if (!output.flush() || output.size() != file.size() || ::fsync(output.handle()) != 0) {
        *message = QStringLiteral("Could not finish staging the replacement. Check available storage.");
        return false;
    }
    if (beforeCommit)
        beforeCommit();
    if (!folder.samePlace(FileIdentity(parent)) || !destination.sameFile(FileIdentity(target))
            || fingerprint(target) != original || !destination.sameFile(FileIdentity(target))) {
        *message = QStringLiteral("The original changed on disk. Use Save a copy.");
        return false;
    }
    if (!output.commit()) {
        *message = writeError(output);
        return false;
    }
    // Track the bytes we wrote even if another process replaces the file just after commit.
    original = saved.result();
    return true;
}

// Stage copies on the destination filesystem so a newly created file is never overwritten.
bool writeNewFile(const QString &source, const QString &target, QString *message)
{
    const QFileInfo file(target);
    const QString parent = file.absolutePath();
    const FileIdentity folder(parent);
    if (!folder.valid || QFileInfo(parent).canonicalFilePath() != parent) {
        *message = QStringLiteral("The destination folder has moved or cannot be opened.");
        return false;
    }
    QTemporaryDir staging(file.dir().filePath(QStringLiteral(".officefish-XXXXXX")));
    const QString staged = QDir(staging.path()).filePath(QStringLiteral("document"));
    if (!staging.isValid()) {
        *message = QStringLiteral("Could not prepare this destination. %1").arg(staging.errorString());
        return false;
    }
    QFile input(source);
    if (!input.copy(staged)) {
        *message = writeError(input);
        return false;
    }
    QFile saved(staged);
    if (!saved.open(QIODevice::ReadOnly) || saved.size() != input.size() || ::fsync(saved.handle()) != 0) {
        *message = QStringLiteral("Could not finish staging the copy. Check available storage.");
        return false;
    }
    saved.close();
    if (!folder.samePlace(FileIdentity(parent)) || QFileInfo(parent).canonicalFilePath() != parent) {
        *message = QStringLiteral("The destination folder changed during saving.");
        return false;
    }
    const QByteArray from = QFile::encodeName(staged);
    const QByteArray to = QFile::encodeName(target);
#ifdef SYS_renameat2
    constexpr unsigned int NoReplace = 1; // Linux RENAME_NOREPLACE
    if (::syscall(SYS_renameat2, AT_FDCWD, from.constData(), AT_FDCWD, to.constData(), NoReplace) == 0)
        return true;
    const int error = errno;
    if (error != ENOSYS && error != EINVAL && error != EOPNOTSUPP) {
        *message = error == EEXIST ? QStringLiteral("A file with that name already exists.")
                 : error == ENOSPC || error == EDQUOT ? QStringLiteral("There is insufficient storage to write this file.")
                 : error == EACCES || error == EROFS ? QStringLiteral("OfficeFish does not have permission to write here.")
                 : QStringLiteral("Could not move the copy into this folder.");
        return false;
    }
#endif
    if (::link(from.constData(), to.constData()) == 0)
        return true;
    *message = errno == EEXIST ? QStringLiteral("A file with that name already exists.")
                               : QStringLiteral("This folder could not safely create a new copy.");
    return false;
}
