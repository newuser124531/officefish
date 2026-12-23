#include "documentinput.h"

#include <QGuiApplication>
#include <QHash>
#include <QInputMethod>
#include <QInputMethodEvent>
#include <QKeyEvent>
#include <QKeySequence>

DocumentInput::DocumentInput(QQuickItem *parent) : QQuickItem(parent)
{
    setFlag(ItemAcceptsInputMethod);
}

void DocumentInput::setTextContext(const QVariantMap &context)
{
    if (textContext_ == context)
        return;
    textContext_ = context;
    emit textContextChanged();
    if (hasActiveFocus())
        QGuiApplication::inputMethod()->update(Qt::ImQueryInput);
}

QVariant DocumentInput::inputMethodQuery(Qt::InputMethodQuery query) const
{
    switch (query) {
    case Qt::ImEnabled: return isEnabled();
    case Qt::ImCursorRectangle: return boundingRect();
    case Qt::ImHints: return textContext_.isEmpty() ? int(Qt::ImhNoPredictiveText | Qt::ImhNoAutoUppercase) : int(Qt::ImhNone);
    case Qt::ImSurroundingText: return textContext_.value("text", QString());
    case Qt::ImCurrentSelection: return QString();
    case Qt::ImCursorPosition:
    case Qt::ImAnchorPosition: return textContext_.value("start").toInt() - textContext_.value("origin").toInt();
    default: return QQuickItem::inputMethodQuery(query);
    }
}

void DocumentInput::inputMethodEvent(QInputMethodEvent *event)
{
    if (preedit_ != event->preeditString()) {
        preedit_ = event->preeditString();
        emit preeditChanged();
    }
    const qint64 start = event->replacementStart();
    const qint64 end = start + event->replacementLength();
    if (!textContext_.isEmpty() && event->replacementLength() > 0) {
        const int caret = textContext_.value("start").toInt();
        const int origin = textContext_.value("origin").toInt();
        const int length = textContext_.value("text").toString().size();
        if (caret + start >= origin && caret + end - origin <= length)
            emit replacementRequested(textContext_, int(caret + start), int(caret + end), event->commitString());
        event->accept();
        return;
    }
    // Without surrounding text, handle deletion at the caret as keystrokes.
    if (start <= 0 && end >= 0) {
        for (qint64 count = 0; count < qMin(-start, qint64(64)); ++count)
            emit editingKey(8, false, false);
        for (qint64 count = 0; count < qMin(end, qint64(64)); ++count)
            emit editingKey(46, false, false);
    }
    if (!event->commitString().isEmpty())
        emit committed(event->commitString());
    event->accept();
}

void DocumentInput::geometryChanged(const QRectF &now, const QRectF &before)
{
    QQuickItem::geometryChanged(now, before);
    if (hasActiveFocus())
        QGuiApplication::inputMethod()->update(Qt::ImCursorRectangle);
}

void DocumentInput::keyPressEvent(QKeyEvent *event)
{
    if (event->matches(QKeySequence::Paste)) {
        emit pasteRequested();
        event->accept();
        return;
    }

    static const QHash<int, int> webKeys = {
        {Qt::Key_Backspace, 8}, {Qt::Key_Tab, 9}, {Qt::Key_Return, 13}, {Qt::Key_Enter, 13},
        {Qt::Key_End, 35}, {Qt::Key_Home, 36}, {Qt::Key_Left, 37}, {Qt::Key_Up, 38},
        {Qt::Key_Right, 39}, {Qt::Key_Down, 40}, {Qt::Key_Delete, 46}
    };
    const bool control = event->modifiers() & Qt::ControlModifier;
    const int code = webKeys.value(event->key());
    if (code) {
        emit editingKey(code, event->modifiers() & Qt::ShiftModifier, control);
    } else if (!event->text().isEmpty() && event->text().at(0).unicode() >= 0x20
               && (!control || event->modifiers().testFlag(Qt::AltModifier))) {
        emit committed(event->text());
    } else {
        event->ignore();
        return;
    }
    event->accept();
}
