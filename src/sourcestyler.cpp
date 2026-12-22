#include "sourcestyler.h"

#include <QColor>
#include <QRegularExpression>
#include <QTextCharFormat>
#include <QTextCursor>
#include <QTextDocument>

namespace {
QRegularExpression sourcePattern(const QString &query, bool matchCase, bool whole)
{
    const auto literal = QRegularExpression::escape(query);
    const auto pattern = whole ? QStringLiteral("(?<![\\p{L}\\p{M}\\p{N}_])%1(?![\\p{L}\\p{M}\\p{N}_])").arg(literal) : literal;
    return QRegularExpression(pattern, matchCase ? QRegularExpression::NoPatternOption
                                                 : QRegularExpression::CaseInsensitiveOption);
}

class SourceHighlighter : public QSyntaxHighlighter
{
public:
    SourceHighlighter(QTextDocument *document, const QString &format, bool dark)
        : QSyntaxHighlighter(document), format_(format)
    {
        keyword_.setForeground(QColor(dark ? "#e4b7ff" : "#6b3488"));
        keyword_.setFontWeight(QFont::DemiBold);
        string_.setForeground(QColor(dark ? "#a5e0b4" : "#2b6645"));
        number_.setForeground(QColor(dark ? "#ffd28c" : "#855020"));
        comment_.setForeground(QColor(dark ? "#adbac3" : "#546470"));
    }

protected:
    void highlightBlock(const QString &line) override
    {
        setCurrentBlockState(0);
        if (format_ == "py") {
            highlightPython(line);
        } else if (format_ == "tex") {
            static const QRegularExpression tex(QStringLiteral(R"(\\(?:[A-Za-z@]+|[^\s])|%.*$|[{}$])"));
            auto tokens = tex.globalMatch(line);
            while (tokens.hasNext()) {
                const auto token = tokens.next();
                const QString value = token.captured();
                const auto &style = value.startsWith('%') ? comment_ : value.startsWith('\\') ? keyword_ : number_;
                setFormat(token.capturedStart(), token.capturedLength(), style);
            }
        } else if (format_ == "md") {
            static const QRegularExpression fence(QStringLiteral(R"(^ {0,3}(`{3,}|~{3,})(.*)$)"));
            static const QRegularExpression heading(QStringLiteral(R"(^\s{0,3}#{1,6}(?:\s|$).*)"));
            static const QRegularExpression inlineCode(QStringLiteral(R"(`+[^`]+`+)"));
            const auto code = fence.match(line);
            const int previous = previousBlockState();
            // The marker kind and length let shorter fences appear inside a code block.
            const int marker = code.hasMatch() ? 2 * code.capturedLength(1) + (code.captured(1).startsWith('~') ? 1 : 0) : 0;
            if (previous > 0) {
                setFormat(0, line.size(), string_);
                if (!marker || marker % 2 != previous % 2 || marker < previous || !code.captured(2).trimmed().isEmpty())
                    setCurrentBlockState(previous);
            } else if (marker && (marker % 2 || !code.captured(2).contains('`'))) {
                setCurrentBlockState(marker);
                setFormat(0, line.size(), keyword_);
            } else {
                if (heading.match(line).hasMatch())
                    setFormat(0, line.size(), keyword_);
                auto spans = inlineCode.globalMatch(line);
                while (spans.hasNext()) {
                    const auto span = spans.next();
                    setFormat(span.capturedStart(), span.capturedLength(), string_);
                }
            }
        } else if (format_ == "js" || format_ == "ts" || format_ == "json" || format_ == "yaml"
                 || format_ == "toml" || format_ == "css" || format_ == "xml" || format_ == "html" || format_ == "ini"
                 || format_ == "jsonc" || format_ == "tsx" || format_ == "env" || format_ == "properties") {
            highlightStructured(line);
        }
    }

private:
    void highlightStructured(const QString &line)
    {
        static const QRegularExpression code(QStringLiteral(
            R"CODE((//.*$|/\*.*?\*/)|("(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*'|`[^`]*`)|(\b(?:const|let|var|function|return|class|async|await|import|export|if|else|throw|new|true|false|null|undefined|type|interface|extends|implements)\b)|(\b[0-9][\w.]*))CODE"));
        static const QRegularExpression data(QStringLiteral(
            R"DATA((#.*$)|("(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*')|([\w.-]+(?=\s*[:=]))|(\b[0-9][\w.]*))DATA"));
        static const QRegularExpression markup(QStringLiteral(
            R"XML((<!--.*?-->)|("[^"]*"|'[^']*')|(</?[\w:-]+|/?>)|(&[\w#]+;))XML"));
        const bool tags = format_ == "xml" || format_ == "html";
        const bool configuration = format_ == "yaml" || format_ == "toml" || format_ == "ini" || format_ == "env" || format_ == "properties";
        auto tokens = (tags ? markup : configuration ? data : code).globalMatch(line);
        while (tokens.hasNext()) {
            const auto token = tokens.next();
            const auto &style = token.capturedLength(1) > 0 ? comment_
                : token.capturedLength(2) > 0 ? string_ : token.capturedLength(3) > 0 ? keyword_ : number_;
            setFormat(token.capturedStart(), token.capturedLength(), style);
        }
    }

    void highlightPython(const QString &line)
    {
        static const QRegularExpression token(QStringLiteral(
            R"PY(('''|""")|(#[^\n]*)|("(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*')|(\b(?:and|as|assert|async|await|break|case|class|continue|def|del|elif|else|except|False|finally|for|from|global|if|import|in|is|lambda|match|None|nonlocal|not|or|pass|raise|return|True|try|while|with|yield)\b)|(\b\d[\w.]*))PY"));
        int offset = 0;
        int state = previousBlockState();
        while (offset < line.size() || state > 0) {
            if (state > 0) {
                const QString end = state == 1 ? QStringLiteral("'''") : QStringLiteral("\"\"\"");
                int close = line.indexOf(end, offset);
                while (close >= 0) {
                    int backslashes = 0;
                    while (close - backslashes > 0 && line.at(close - backslashes - 1) == '\\')
                        ++backslashes;
                    if (backslashes % 2 == 0)
                        break;
                    close = line.indexOf(end, close + 1);
                }
                const int next = close < 0 ? line.size() : close + end.size();
                setFormat(offset, next - offset, string_);
                if (close < 0) {
                    setCurrentBlockState(state);
                    return;
                }
                offset = next;
                state = 0;
            }
            const auto match = token.match(line, offset);
            if (!match.hasMatch())
                return;
            if (!match.captured(1).isEmpty()) {
                state = match.captured(1).startsWith(QChar(0x27)) ? 1 : 2;
                setFormat(match.capturedStart(), match.capturedLength(), string_);
            } else {
                const auto &style = !match.captured(2).isEmpty() ? comment_
                    : !match.captured(3).isEmpty() ? string_ : !match.captured(4).isEmpty() ? keyword_ : number_;
                setFormat(match.capturedStart(), match.capturedLength(), style);
            }
            offset = match.capturedEnd();
        }
    }

    QString format_;
    QTextCharFormat keyword_, string_, number_, comment_;
};
}

void SourceStyler::install(QQuickTextDocument *document, const QString &format, bool dark)
{
    delete highlighter_;
    if (document)
        highlighter_ = new SourceHighlighter(document->textDocument(), format, dark);
}

QVariantMap SourceStyler::find(const QString &text, const QString &query, int start,
                               bool forward, bool matchCase, bool whole) const
{
    if (query.isEmpty())
        return {};
    const auto expression = sourcePattern(query, matchCase, whole);
    QRegularExpressionMatch found;
    if (forward) {
        found = expression.match(text, qBound(0, start, text.size()));
        if (!found.hasMatch())
            found = expression.match(text);
    } else {
        auto matches = expression.globalMatch(text);
        QRegularExpressionMatch last;
        while (matches.hasNext()) {
            last = matches.next();
            if (last.capturedEnd() <= start)
                found = last;
        }
        if (!found.hasMatch())
            found = last;
    }
    return found.hasMatch() ? QVariantMap{{"start", found.capturedStart()}, {"end", found.capturedEnd()}}
                            : QVariantMap();
}

int SourceStyler::countMatches(const QString &text, const QString &query, bool matchCase, bool whole) const
{
    if (query.isEmpty())
        return 0;
    auto matches = sourcePattern(query, matchCase, whole).globalMatch(text);
    int count = 0;
    while (matches.hasNext()) {
        matches.next();
        ++count;
    }
    return count;
}

int SourceStyler::replace(QQuickTextDocument *document, const QString &text, const QString &query,
                          const QString &replacement, int first, int last, bool all, bool matchCase, bool whole) const
{
    if (!document || !document->textDocument() || query.isEmpty()
            || document->textDocument()->characterCount() != text.size() + 1)
        return 0;
    const auto expression = sourcePattern(query, matchCase, whole);
    QTextCursor cursor(document->textDocument());
    if (!all) {
        if (first < 0 || last <= first || last > text.size())
            return 0;
        const auto match = expression.match(text, first);
        if (!match.hasMatch() || match.capturedStart() != first || match.capturedEnd() != last)
            return 0;
        cursor.setPosition(first);
        cursor.setPosition(last, QTextCursor::KeepAnchor);
        cursor.insertText(replacement);
        return 1;
    }

    // Build the replacement from the original ranges so inserted text is never searched again.
    auto matches = expression.globalMatch(text);
    QString output;
    int offset = 0;
    int count = 0;
    while (matches.hasNext()) {
        const auto match = matches.next();
        output += text.midRef(offset, match.capturedStart() - offset);
        output += replacement;
        offset = match.capturedEnd();
        ++count;
    }
    if (count) {
        output += text.midRef(offset);
        cursor.beginEditBlock();
        cursor.select(QTextCursor::Document);
        cursor.insertText(output);
        cursor.endEditBlock();
    }
    return count;
}
