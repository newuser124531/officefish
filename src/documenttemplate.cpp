#include "documenttemplate.h"
#include "filepublish.h"
#include "formats.h"

#include <QDir>
#include <QFile>
#include <QTemporaryDir>

bool createFromTemplate(const QString &source, const QString &destination, const QString &format, QString *error)
{
    if (!reusableTemplateFormat(format)) {
        *error = QStringLiteral("Choose a reusable office document format.");
        return false;
    }
    const auto before = fingerprint(source);
    const QTemporaryDir staging;
    const QString staged = QDir(staging.path()).filePath(QStringLiteral("template.") + format);
    if (before.isEmpty() || !staging.isValid() || !QFile::copy(source, staged)
            || !QFile::setPermissions(staged, QFileDevice::ReadOwner | QFileDevice::WriteOwner)
            || fingerprint(staged) != before || fingerprint(source) != before) {
        *error = QStringLiteral("Could not copy the template. Check that it is readable and has not changed.");
        return false;
    }
    if (detectFormat(staged, error).id != format) {
        if (error->isEmpty())
            *error = QStringLiteral("The template no longer matches the selected format.");
        return false;
    }
    return writeNewFile(staged, destination, error);
}
