#include "documentinput.h"

#include <QCoreApplication>
#include <QInputMethodEvent>

class InputProbe : public DocumentInput
{
public:
    using DocumentInput::inputMethodEvent;
};

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    InputProbe input;
    const auto hints = Qt::InputMethodHints(input.inputMethodQuery(Qt::ImHints).toInt());
    if (!hints.testFlag(Qt::ImhNoAutoUppercase) || hints.testFlag(Qt::ImhLowercaseOnly))
        qFatal("The IME must leave manual letter case and Shift available.");

    QString typed;
    QObject::connect(&input, &DocumentInput::committed, &input,
                     [&typed](const QString &text) { typed += text; });
    QInputMethodEvent composing(QString::fromUtf8("ü"), {});
    input.inputMethodEvent(&composing);
    if (input.preedit() != QString::fromUtf8("ü") || !typed.isEmpty())
        qFatal("Uncommitted input reached the document.");

    for (const QString &text : {QStringLiteral("a"), QStringLiteral("B"), QString::fromUtf8("ü")}) {
        QInputMethodEvent event;
        event.setCommitString(text);
        input.inputMethodEvent(&event);
    }
    if (!input.preedit().isEmpty() || typed != QString::fromUtf8("aBü"))
        qFatal("Document input changed the committed case or composition.");
}
