#include "Document.h"

#include <QCoreApplication>
#include <QTemporaryDir>

#include <iostream>

namespace {
bool converterCalled = false;

int cancelled(const wchar_t *task)
{
    converterCalled = task && *task;
    return -1;
}
}

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    const auto args = app.arguments();
    if (args.size() != 3)
        return 2;
    QTemporaryDir scratch;
    if (!scratch.isValid() || !eo::Document::Initialize(args.at(1).toStdWString()))
        return 2;
    bool passed;
    {
        eo::Document file;
        eo::Document::SetExternalConverter(cancelled);
        const int result = file.Open(args.at(2).toStdWString(), scratch.path().toStdWString());
        eo::Document::SetExternalConverter(nullptr);
        passed = converterCalled && result != 0
            && file.Open(args.at(2).toStdWString(), scratch.path().toStdWString()) == 0;
    }
    eo::Document::Dispose();
    if (!passed)
        std::cerr << "The engine must call the converter hook, report cancellation and permit a retry.\n";
    return passed ? 0 : 1;
}
