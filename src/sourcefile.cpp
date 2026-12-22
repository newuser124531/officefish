#include "sourcefile.h"

#include "md4c-html.h"
#include <tree_sitter/api.h>

#include <QRegularExpression>
#include <QStringList>
#include <QTextCodec>

#include <algorithm>
#include <memory>

extern "C" const TSLanguage *tree_sitter_python();

namespace {
constexpr int MaxIssues = 100;
const QByteArray Utf8Bom = QByteArray::fromHex("efbbbf");

void issue(QVariantList &issues, int line, const QString &message)
{
    if (issues.size() < MaxIssues)
        issues.append(QVariantMap{{"line", line}, {"message", message}});
}

void pythonIssues(QVariantList &issues, const QString &text)
{
    const QByteArray code = text.toUtf8();
    std::unique_ptr<TSParser, decltype(&ts_parser_delete)> parser(ts_parser_new(), ts_parser_delete);
    if (!ts_parser_set_language(parser.get(), tree_sitter_python())) {
        issue(issues, 1, QStringLiteral("Python parser unavailable"));
        return;
    }
    std::unique_ptr<TSTree, decltype(&ts_tree_delete)> tree(
        ts_parser_parse_string(parser.get(), nullptr, code.constData(), uint32_t(code.size())), ts_tree_delete);
    if (!tree)
        return;

    TSTreeCursor cursor = ts_tree_cursor_new(ts_tree_root_node(tree.get()));
    while (issues.size() < MaxIssues) {
        const TSNode node = ts_tree_cursor_current_node(&cursor);
        const int line = int(ts_node_start_point(node).row) + 1;
        if (ts_node_is_missing(node)) {
            issue(issues, line, QStringLiteral("Expected %1").arg(QString::fromUtf8(ts_node_type(node))));
        } else if (ts_node_is_error(node)) {
            issue(issues, line, QStringLiteral("Python syntax error"));
        } else if (ts_node_has_error(node) && ts_tree_cursor_goto_first_child(&cursor)) {
            continue;
        }
        while (!ts_tree_cursor_goto_next_sibling(&cursor)) {
            if (!ts_tree_cursor_goto_parent(&cursor)) {
                ts_tree_cursor_delete(&cursor);
                return;
            }
        }
    }
    ts_tree_cursor_delete(&cursor);
}

void texIssues(QVariantList &issues, const QStringList &lines)
{
    static const QRegularExpression environment(QStringLiteral(R"(\\(begin|end)\s*\{([^{}\s]+)\})"));
    static const QRegularExpression verb(QStringLiteral(R"(\\verb\*?([^\sA-Za-z]).*?\1)"));
    static const QStringList literalEnvironments = {"verbatim", "verbatim*", "Verbatim", "lstlisting", "minted", "comment"};
    QList<QPair<QString, int>> environments;
    QList<QPair<QString, int>> delimiters;
    QString literal;

    for (int index = 0; index < lines.size(); ++index) {
        const QString &line = lines.at(index);
        const int number = index + 1;
        int offset = 0;
        if (!literal.isEmpty()) {
            const QString end = QStringLiteral("\\end{%1}").arg(literal);
            const int close = line.indexOf(end);
            if (close < 0)
                continue;
            offset = close + end.size();
            environments.removeLast();
            literal.clear();
        }
        while (offset < line.size()) {
            const QChar ch = line.at(offset);
            if (ch == '%')
                break;
            if (ch == '\\') {
                const auto env = environment.match(line, offset, QRegularExpression::NormalMatch,
                                                   QRegularExpression::AnchoredMatchOption);
                if (env.hasMatch()) {
                    offset = env.capturedEnd();
                    const QString name = env.captured(2);
                    if (env.captured(1) == "begin") {
                        environments.append(qMakePair(name, number));
                        if (literalEnvironments.contains(name)) {
                            const QString end = QStringLiteral("\\end{%1}").arg(name);
                            const int close = line.indexOf(end, offset);
                            if (close < 0) {
                                literal = name;
                                break;
                            }
                            offset = close + end.size();
                            environments.removeLast();
                        }
                    } else if (environments.isEmpty() || environments.last().first != name) {
                        issue(issues, number, QStringLiteral("Unexpected end of %1 environment").arg(name));
                    } else {
                        environments.removeLast();
                    }
                    continue;
                }
                const auto inlineLiteral = verb.match(line, offset, QRegularExpression::NormalMatch,
                                                       QRegularExpression::AnchoredMatchOption);
                if (inlineLiteral.hasMatch()) {
                    offset = inlineLiteral.capturedEnd();
                    continue;
                }
                const QChar next = ((offset + 1 < line.size()) ? line.at(offset + 1) : QChar());
                if (next == '(' || next == '[') {
                    const QString close = next == '(' ? QStringLiteral("\\)") : QStringLiteral("\\]");
                    delimiters.append(qMakePair(close, number));
                } else if (next == ')' || next == ']') {
                    const QString close = line.mid(offset, 2);
                    if (delimiters.isEmpty() || delimiters.last().first != close)
                        issue(issues, number, QStringLiteral("Unexpected %1").arg(close));
                    else
                        delimiters.removeLast();
                }
                offset += 2;
                continue;
            }
            if (ch == '{') {
                delimiters.append(qMakePair(QStringLiteral("}"), number));
            } else if (ch == '}') {
                if (delimiters.isEmpty() || delimiters.last().first != "}")
                    issue(issues, number, QStringLiteral("Unmatched closing brace"));
                else
                    delimiters.removeLast();
            } else if (ch == '$') {
                const bool pair = ((offset + 1 < line.size()) ? line.at(offset + 1) : QChar()) == '$';
                const QString marker = pair ? QStringLiteral("$$") : QStringLiteral("$");
                if (!delimiters.isEmpty() && delimiters.last().first == marker)
                    delimiters.removeLast();
                else
                    delimiters.append(qMakePair(marker, number));
                if (pair)
                    ++offset;
            }
            ++offset;
        }
    }

    for (const auto &env : environments)
        issue(issues, env.second, QStringLiteral("Unclosed %1 environment").arg(env.first));
    for (const auto &delimiter : delimiters)
        issue(issues, delimiter.second, QStringLiteral("Missing %1").arg(delimiter.first));
}

void markdownIssues(QVariantList &issues, const QStringList &lines)
{
    static const QRegularExpression fence(QStringLiteral(R"(^ {0,3}(`{3,}|~{3,})(.*)$)"));
    int opened = -1;
    QString marker;
    for (int index = 0; index < lines.size(); ++index) {
        const auto match = fence.match(lines.at(index));
        if (!match.hasMatch())
            continue;
        const QString run = match.captured(1);
        const QString rest = match.captured(2).trimmed();
        if (opened < 0 && (run.startsWith('~') || !rest.contains('`'))) {
            opened = index;
            marker = run;
        } else if (opened >= 0 && run.startsWith(marker) && rest.isEmpty()) {
            opened = -1;
        }
    }
    if (opened >= 0)
        issue(issues, opened + 1, QStringLiteral("Unclosed fenced code block"));
}

QString markdownPreview(const QString &markdown)
{
    const QByteArray source = markdown.toUtf8();
    QByteArray html;
    const auto write = [](const MD_CHAR *bytes, MD_SIZE n, void *target) {
        static_cast<QByteArray *>(target)->append(bytes, int(n));
    };
    if (md_html(source.constData(), MD_SIZE(source.size()), write, &html,
                MD_DIALECT_GITHUB | MD_FLAG_NOHTML, 0) != 0)
        return {};

    QString preview = QString::fromUtf8(html);
    // Qt rich text resolves image resources automatically. Keep only the escaped alt text.
    static const QRegularExpression images(QStringLiteral(R"IMG(<img\b[^>]*\balt="([^"]*)"[^>]*>)IMG"));
    preview.replace(images, QStringLiteral("[\\1]"));
    return preview;
}
}

bool SourceFile::load(const QByteArray &bytes)
{
    if (bytes.size() > MaxBytes || bytes.contains('\0'))
        return false;
    originalBytes = bytes;
    bom = bytes.startsWith(Utf8Bom);
    const QByteArray utf8 = bom ? bytes.mid(Utf8Bom.size()) : bytes;
    QTextCodec::ConverterState state;
    text = QTextCodec::codecForName("UTF-8")->toUnicode(utf8.constData(), utf8.size(), &state);
    if (state.invalidChars || state.remainingChars)
        return false;

    const int crlf = utf8.count("\r\n");
    const int lf = utf8.count('\n') - crlf;
    const int cr = utf8.count('\r') - crlf;
    if (crlf > 0 && crlf >= lf && crlf >= cr)
        newline = "\r\n";
    else if (cr > lf)
        newline = "\r";
    text.replace(QStringLiteral("\r\n"), QStringLiteral("\n")).replace('\r', '\n');
    savedText = text;
    return true;
}

QByteArray SourceFile::bytes() const
{
    if (!modified())
        return originalBytes;
    QByteArray output = text.toUtf8();
    if (newline != "\n")
        output.replace("\n", newline);
    if (bom)
        output.prepend(Utf8Bom);
    return output;
}

void SourceFile::analyse(const QString &format)
{
    issues.clear();
    if (format == "py") {
        pythonIssues(issues, text);
    } else if (format == "tex") {
        texIssues(issues, text.split('\n'));
    } else {
        const auto lines = text.split('\n');
        markdownIssues(issues, lines);
        preview = markdownPreview(text);
    }
    std::stable_sort(issues.begin(), issues.end(), [](const QVariant &left, const QVariant &right) {
        return left.toMap().value("line").toInt() < right.toMap().value("line").toInt();
    });
}
