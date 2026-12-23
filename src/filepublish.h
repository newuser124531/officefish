#pragma once

#include <QByteArray>
#include <QString>
#include <functional>

class QFileDevice;

QByteArray fingerprint(const QString &path);
QString writeError(const QFileDevice &file);

// Copies use a no-replace operation. Replacements validate the expected
// contents and file identity after staging and just before the atomic commit.
bool writeNewFile(const QString &source, const QString &destination, QString *error);
bool replaceOriginal(const QString &source, const QString &destination, QByteArray &original,
                     QString *error, const std::function<void()> &beforeCommit = {});
