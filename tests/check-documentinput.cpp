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

    const QVariantMap context = {{"id", "p1"}, {"origin", 10}, {"start", 13}, {"end", 13}, {"text", "teh"}};
    input.setTextContext(context);
    if (input.inputMethodQuery(Qt::ImSurroundingText).toString() != "teh"
            || input.inputMethodQuery(Qt::ImCursorPosition).toInt() != 3)
        qFatal("The input method received incorrect surrounding text or offsets.");
    int correctionCount = 0;
    QObject::connect(&input, &DocumentInput::replacementRequested, &input,
                     [&](const QVariantMap &expected, int start, int end, const QString &text) {
        if (expected != context || start != 10 || end != 13 || text != "the")
            qFatal("The correction did not retain its paragraph and original UTF-16 range.");
        ++correctionCount;
    });
    QInputMethodEvent correction;
    correction.setCommitString("the", -3, 3);
    input.inputMethodEvent(&correction);
    QInputMethodEvent outside;
    outside.setCommitString("wrong paragraph", -4, 4);
    input.inputMethodEvent(&outside);
    if (correctionCount != 1 || typed != QString::fromUtf8("aBü"))
        qFatal("A correction must be sent once, as an atomic replacement inside the context.");
}
