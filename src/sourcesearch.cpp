#include "sourcesearch.h"

#include <QElapsedTimer>
#include <QRegularExpression>

namespace {
const QString WorkLimit = QStringLiteral("This search needs more work than the editor allows. Narrow the expression.");

QRegularExpression expression(const SourceSearch &search)
{
    const auto body = search.regex ? search.query : QRegularExpression::escape(search.query);
    auto options = search.matchCase ? QRegularExpression::PatternOptions{} : QRegularExpression::CaseInsensitiveOption;
    const auto wrapped = search.whole
        ? QStringLiteral("(?<![\\p{L}\\p{M}\\p{N}_])(?:%1)(?![\\p{L}\\p{M}\\p{N}_])").arg(body) : body;
    if (!search.regex)
        return QRegularExpression(wrapped, options);
    options |= QRegularExpression::UseUnicodePropertiesOption | QRegularExpression::MultilineOption;
    // Both PCRE versions used by Qt 5 accept these limits. Anchor each attempt so
    // backtracking cannot restart at every position inside one engine call.
    return QRegularExpression(QStringLiteral("(*LIMIT_MATCH=10000)(*LIMIT_RECURSION=500)(?:%1)").arg(wrapped), options);
}

int advance(const QString &text, int index)
{
    return index + ((index < text.size() && text.at(index).isHighSurrogate()) ? 2 : 1);
}

template<typename Visitor>
QString visit(const QString &text, const SourceSearch &search, int from, Visitor accept)
{
    if (search.query.isEmpty())
        return {};
    if (search.regex && search.query.size() > 1024)
        return QStringLiteral("Use a regular expression of at most 1,024 characters.");
    const auto pattern = expression(search);
    if (!pattern.isValid())
        return pattern.errorString();
    if (!search.regex) {
        auto matches = pattern.globalMatch(text, from);
        while (matches.hasNext())
            if (!accept(matches.next()))
                break;
        return {};
    }

    QElapsedTimer clock;
    clock.start();
    // Validate once before telling Qt it can skip repeated UTF-16 checks.
    for (int i = 0; i < text.size(); ++i) {
        if ((i & 4095) == 0 && clock.elapsed() >= 180)
            return WorkLimit;
        if (text.at(i).isHighSurrogate()) {
            if (++i >= text.size() || !text.at(i).isLowSurrogate())
                return QStringLiteral("The document contains invalid Unicode text.");
        } else if (text.at(i).isLowSurrogate()) {
            return QStringLiteral("The document contains invalid Unicode text.");
        }
    }
    if (from < text.size() && text.at(from).isLowSurrogate())
        ++from;
    const auto flags = QRegularExpression::AnchoredMatchOption | QRegularExpression::DontCheckSubjectStringMatchOption;
    for (int offset = from; offset <= text.size();) {
        if (clock.elapsed() >= 180)
            return WorkLimit;
        const auto match = pattern.match(text, offset, QRegularExpression::NormalMatch, flags);
        if (!match.isValid())
            return WorkLimit;
        if (!match.hasMatch()) {
            offset = advance(text, offset);
        } else {
            if (!accept(match))
                break;
            offset = match.capturedLength() ? qMax(offset + 1, match.capturedEnd())
                                            : advance(text, match.capturedEnd());
        }
    }
    return {};
}

QString expanded(const QString &replacement, const QRegularExpressionMatch &match)
{
    static const QRegularExpression token(QStringLiteral(R"(\$\$|\$(\d{1,2})|\$\{([A-Za-z_]\w*)\})"));
    QString result;
    int offset = 0;
    auto references = token.globalMatch(replacement);
    while (references.hasNext()) {
        const auto ref = references.next();
        result += replacement.midRef(offset, ref.capturedStart() - offset);
        if (!ref.captured(1).isEmpty()) {
            const int index = ref.captured(1).toInt();
            result += index <= match.regularExpression().captureCount() ? match.captured(index) : ref.captured();
        } else if (!ref.captured(2).isEmpty()) {
            const QString name = ref.captured(2);
            result += match.regularExpression().namedCaptureGroups().contains(name) ? match.captured(name) : ref.captured();
        } else {
            result += '$';
        }
        offset = ref.capturedEnd();
    }
    result += replacement.midRef(offset);
    return result;
}
}

SourceSearchResult findSource(const QString &text, const SourceSearch &search, int start, bool forward)
{
    SourceSearchResult result;
    const int origin = qBound(forward ? 0 : -1, start, text.size() + 1);
    int wrappedStart = -1;
    int wrappedEnd = -1;
    auto store = [&](const QRegularExpressionMatch &found) {
        result.start = found.capturedStart();
        result.end = found.capturedEnd();
        return false;
    };
    if (forward) {
        result.error = visit(text, search, origin, store);
        if (result.start < 0 && result.error.isEmpty() && origin != 0)
            result.error = visit(text, search, 0, store);
    } else {
        result.error = visit(text, search, 0, [&](const QRegularExpressionMatch &found) {
            wrappedStart = found.capturedStart();
            wrappedEnd = found.capturedEnd();
            if (wrappedEnd <= origin)
                store(found);
            else if (result.start >= 0)
                return false;
            return true;
        });
        if (result.start < 0) {
            result.start = wrappedStart;
            result.end = wrappedEnd;
        }
    }
    if (!result.error.isEmpty())
        result.start = result.end = -1;
    return result;
}

SourceSearchResult replaceSource(const QString &text, const SourceSearch &search,
                                 const QString &replacement, int first, int last, bool all)
{
    SourceSearchResult result;
    if (!all && (first < 0 || last < first || last > text.size() || (!search.regex && first == last)))
        return result;
    int offset = 0;
    qint64 growth = 0;
    bool limited = false;
    result.error = visit(text, search, all ? 0 : first, [&](const QRegularExpressionMatch &found) {
        if (!all && (found.capturedStart() != first || found.capturedEnd() != last))
            return false;
        const auto value = search.regex ? expanded(replacement, found) : replacement;
        growth += value.size() - found.capturedLength();
        if (search.regex && growth > 16 * 1024 * 1024) {
            limited = true;
            return false;
        }
        if (!result.count) {
            result.start = found.capturedStart();
            result.exampleBefore = found.captured().left(120);
            result.exampleAfter = value.left(120);
        }
        if (all) {
            result.output += text.midRef(offset, found.capturedStart() - offset);
            result.output += value;
            offset = found.capturedEnd();
        } else {
            result.output = value;
        }
        ++result.count;
        return all;
    });
    if (limited)
        result.error = QStringLiteral("The replacements would add too much text at once.");
    if (!result.error.isEmpty()) {
        result.output.clear();
        result.count = 0;
    } else if (all && result.count) {
        result.output += text.midRef(offset);
    }
    return result;
}
