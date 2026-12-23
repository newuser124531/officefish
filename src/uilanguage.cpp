#include "uilanguage.h"

#include <QFile>
#include <QJsonDocument>
#include <QJsonObject>
#include <QLocale>
#include <QSettings>

namespace {
const auto LanguageKey = QStringLiteral("interface/language");

QJsonDocument readCatalogue(const QString &path)
{
    QFile file(path);
    return file.open(QIODevice::ReadOnly) ? QJsonDocument::fromJson(file.readAll()) : QJsonDocument();
}

QJsonArray findLanguage(const QJsonArray &languages, const QString &code)
{
    for (const auto &entry : languages) {
        const auto language = entry.toArray();
        if (language.at(0).toString() == code)
            return language;
    }
    return {};
}
}

QString UiLanguage::match(const QStringList &candidates, const QJsonArray &languages)
{
    for (QString candidate : candidates) {
        candidate.replace('_', '-');
        const QStringList parts = candidate.toLower().split('-');
        QString code = parts.value(0);
        if (code == "zh") {
            if (parts.contains("hk") || parts.contains("mo"))
                code = "zh-HK";
            else if (parts.contains("hant") || parts.contains("tw"))
                code = "zh-Hant";
            else
                code = "zh-Hans";
        } else if (code == "no" || code == "nn") {
            code = "nb";
        } else if (code == "iw") {
            code = "he";
        } else if (code == "in") {
            code = "id";
        }
        if (!findLanguage(languages, code).isEmpty())
            return code;
    }
    return QStringLiteral("en");
}

UiLanguage::UiLanguage()
    : languages_(readCatalogue(QStringLiteral(":/officefish/languages.json")).array())
{
    preference_ = QSettings().value(LanguageKey).toString();
    if (!preference_.isEmpty() && findLanguage(languages_, preference_).isEmpty())
        preference_.clear();

    initialPreference_ = preference_;
    const auto system = QLocale::system();
    active_ = preference_.isEmpty() ? match(system.uiLanguages() + QStringList{system.name()}, languages_)
                                    : preference_;
    const auto activeLanguage = findLanguage(languages_, active_);
    const auto format = activeLanguage.at(2).toString();
    QLocale::setDefault(QLocale(format.isEmpty() ? QStringLiteral("en_GB") : format));

    const auto dictionary = readCatalogue(QStringLiteral(":/officefish/interface.json")).object();
    const auto keys = dictionary.value("strings").toArray();
    const auto values = dictionary.value("translations").toObject().value(active_).toArray();
    for (int i = 0; i < qMin(keys.size(), values.size()); ++i)
        catalogue_.insert(keys.at(i).toString(), values.at(i).toString());
}

QVariantList UiLanguage::choices() const
{
    QVariantList result;
    for (const auto &entry : languages_) {
        const auto language = entry.toArray();
        result.append(QVariantMap{{"code", language.at(0).toString()}, {"label", language.at(1).toString()}});
    }
    return result;
}

bool UiLanguage::select(const QString &code)
{
    if (code == preference_)
        return true;
    if (!code.isEmpty() && findLanguage(languages_, code).isEmpty())
        return false;
    QSettings settings;
    settings.setValue(LanguageKey, code);
    settings.sync();
    if (settings.status() != QSettings::NoError)
        return false;
    preference_ = code;
    emit preferenceChanged();
    return true;
}

QString UiLanguage::translate(const char *context, const char *sourceText, const char *, int) const
{
    return qstrcmp(context, "OfficeFish") == 0 ? catalogue_.value(QString::fromUtf8(sourceText)).toString()
                                                : QString();
}
