#include "conversionprocess.h"
#include "uilanguage.h"

#include <QCoreApplication>
#include <QLocale>
#include <QSettings>
#include <QTemporaryDir>

#include <chrono>
#include <iostream>
#include <thread>

namespace {
bool check(bool passed, const char *description)
{
    if (!passed)
        std::cerr << description << '\n';
    return passed;
}

bool languageChecks()
{
    UiLanguage initial;
    const auto choices = initial.choices();
    bool ok = check(choices.size() == 47, "The interface language list must match the companion apps");
    ok &= check(!initial.select("invalid-language"), "An unknown language was accepted");
    QJsonArray supported;
    for (const auto &choice : choices) {
        const auto code = choice.toMap().value("code").toString();
        supported.append(QJsonArray{code});
        ok &= check(initial.select(code), "Could not persist a supported language");
        UiLanguage onRestart;
        ok &= check(onRestart.active() == code, "Restart failed to load the selected language");
        if (code != "en") {
            ok &= check(!onRestart.translate("OfficeFish", "Open file").isEmpty(),
                        "A language is missing its library translation");
        } else {
            ok &= check(QLocale().name() == "en_GB", "English must use en_GB");
        }
        ok &= check(onRestart.translate("OfficeFish", "Untranslated command").isNull(),
                    "Missing translations should fall back to the original text");
    }
    ok &= check(UiLanguage::match({"zh-Hant-HK"}, supported) == "zh-HK", "Hong Kong Chinese alias failed");
    ok &= check(UiLanguage::match({"zh-TW"}, supported) == "zh-Hant", "Traditional Chinese matching failed");
    ok &= check(UiLanguage::match({"yue-HK"}, supported) == "yue", "Cantonese matching failed");
    ok &= check(UiLanguage::match({"unknown", "pt-BR"}, supported) == "pt", "Preferred-language fallback failed");
    ok &= check(UiLanguage::match({"unknown"}, supported) == "en", "English fallback failed");
    return ok;
}

bool conversionChecks(const QString &directory)
{
    ConversionProcess conversion;
    bool ok = true;
    conversion.begin();
    unsigned int firstRun = 0;
    std::thread cancel;
    const int interrupted = conversion.run("/bin/sh", {"-c", "exec sleep 10"}, directory, [&](unsigned int id) {
        if (id) {
            firstRun = id;
            cancel = std::thread([&conversion, id] {
                std::this_thread::sleep_for(std::chrono::milliseconds(100));
                conversion.cancel(id);
            });
        }
    }, 3000);
    if (cancel.joinable())
        cancel.join();
    ok &= check(firstRun && interrupted != 0 && conversion.cancelled(), "Running converter did not cancel");
    ok &= check(conversion.run("/bin/sh", {"-c", "exit 0"}, directory, [](unsigned int) {}) != 0,
                "A cancelled conversion must suppress further children until the next operation");
    conversion.begin();
    unsigned int nextRun = 0;
    const auto completed = conversion.run("/bin/sh", {"-c", "exit 42"}, directory, [&](unsigned int id) {
        if (id)
            nextRun = id;
    });
    ok &= check(completed == 42 && nextRun != firstRun && !conversion.cancelled(),
                "A fresh conversion must preserve its own exit status");
    conversion.stop();
    ok &= check(conversion.run("/bin/sh", {"-c", "exit 0"}, directory, [](unsigned int) {}) != 0,
                "Shutdown must prevent more converter processes");
    return ok;
}
}

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    QTemporaryDir temporary;
    if (!temporary.isValid())
        return 1;
    app.setOrganizationName("OfficeFish");
    app.setApplicationName("officefish-system-checks");
    QSettings::setDefaultFormat(QSettings::IniFormat);
    QSettings::setPath(QSettings::IniFormat, QSettings::UserScope, temporary.path());
    const bool languageOk = languageChecks();
    const bool conversionOk = conversionChecks(temporary.path());
    return languageOk && conversionOk ? 0 : 1;
}
