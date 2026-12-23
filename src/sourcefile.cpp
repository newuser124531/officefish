#include "sourcefile.h"
#include "configsyntax.h"

#include "md4c-html.h"
#include <tree_sitter/api.h>

#include <QRegularExpression>
#include <QStringList>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QImageReader>
#include <QSet>
#include <QUrl>

#include <algorithm>
#include <memory>

extern "C" {
const TSLanguage *tree_sitter_python();
const TSLanguage *tree_sitter_javascript();
const TSLanguage *tree_sitter_typescript();
const TSLanguage *tree_sitter_tsx();
}

namespace {
constexpr int MaxIssues = 100;
constexpr int DiagnosticChars = 512 * 1024;
const QPair<QString, QString> grammars[] = {
    {"txt", "Plain text"}, {"py", "Python"}, {"tex", "TeX"}, {"md", "Markdown"},
    {"js", "JavaScript and JSX"}, {"ts", "TypeScript"}, {"tsx", "TSX"},
    {"html", "HTML"}, {"css", "Stylesheet"}, {"json", "JSON"}, {"jsonc", "JSON with comments"},
    {"xml", "XML"}, {"yaml", "YAML"}, {"toml", "TOML"}, {"ini", "INI and configuration"},
    {"env", "Environment file"}, {"properties", "Properties"}, {"shell", "Shell"},
    {"make", "Makefile"}, {"docker", "Dockerfile"}, {"cmake", "CMake"},
    {"c-like", "C-family source"}, {"patch", "Patch"}, {"ignore", "Ignore file"}
};

void issue(QVariantList &issues, int line, const QString &message)
{
    if (issues.size() < MaxIssues)
        issues.append(QVariantMap{{"line", line}, {"message", message}});
}

void treeIssues(QVariantList &issues, const QString &text, const TSLanguage *language)
{
    const QByteArray code = text.toUtf8();
    std::unique_ptr<TSParser, decltype(&ts_parser_delete)> parser(ts_parser_new(), ts_parser_delete);
    if (!parser || !ts_parser_set_language(parser.get(), language)) {
        issue(issues, 1, QStringLiteral("Syntax parser unavailable"));
        return;
    }
    ts_parser_set_timeout_micros(parser.get(), 150000);
    std::unique_ptr<TSTree, decltype(&ts_tree_delete)> tree(
        ts_parser_parse_string(parser.get(), nullptr, code.constData(), uint32_t(code.size())), ts_tree_delete);
    if (!tree) {
        issue(issues, 1, QStringLiteral("Syntax check stopped after reaching the time budget"));
        return;
    }

    TSTreeCursor cursor = ts_tree_cursor_new(ts_tree_root_node(tree.get()));
    while (issues.size() < MaxIssues) {
        const TSNode node = ts_tree_cursor_current_node(&cursor);
        const int line = int(ts_node_start_point(node).row) + 1;
        if (ts_node_is_missing(node)) {
            issue(issues, line, QStringLiteral("Expected %1").arg(QString::fromUtf8(ts_node_type(node))));
        } else if (ts_node_is_error(node)) {
            issue(issues, line, QStringLiteral("Syntax error"));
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

QString staticHtmlPreview(const QString &html)
{
    // Only emit known rich-text tags and escaped text. Source attributes and
    // resource references never reach the rich-text renderer.
    static const QSet<QString> tags = {
        "p", "div", "span", "br", "hr", "h1", "h2", "h3", "h4", "h5", "h6", "b", "strong",
        "i", "em", "u", "s", "strike", "small", "sub", "sup", "code", "pre", "blockquote",
        "ul", "ol", "li", "dl", "dt", "dd", "table", "caption", "thead", "tbody", "tfoot", "tr", "th", "td"
    };
    static const QSet<QString> ignored = {
        "title", "script", "style", "iframe", "object", "svg", "math", "template", "audio", "video"
    };
    static const QRegularExpression tag(QStringLiteral(R"((/?)([A-Za-z][A-Za-z0-9:-]*)(?=[\s/>]))"));
    static const QRegularExpression entities(
        QStringLiteral(R"(&amp;((?:#[0-9]{1,7}|#[xX][0-9a-fA-F]{1,6}|[A-Za-z][A-Za-z0-9]{1,31});))"));
    auto escape = [](const QString &text) { return text.toHtmlEscaped().replace(entities, QStringLiteral("&\\1")); };

    QString output;
    int start = 0;
    while (start < html.size()) {
        const int open = html.indexOf('<', start);
        if (open < 0) {
            output += escape(html.mid(start));
            break;
        }
        output += escape(html.mid(start, open - start));
        if (html.midRef(open, 4) == QStringLiteral("<!--")) {
            const int end = html.indexOf(QStringLiteral("-->"), open + 4);
            if (end < 0)
                break;
            start = end + 3;
            continue;
        }
        const auto match = tag.match(html, open + 1, QRegularExpression::NormalMatch, QRegularExpression::AnchoredMatchOption);
        if (!match.hasMatch() && html.midRef(open, 2) != QStringLiteral("<!")) {
            output += QStringLiteral("&lt;");
            start = open + 1;
            continue;
        }
        QChar quote;
        int end = match.hasMatch() ? match.capturedEnd() : open + 2;
        for (; end < html.size(); ++end) {
            const QChar ch = html.at(end);
            if (!quote.isNull()) {
                if (ch == quote)
                    quote = QChar();
            } else if (ch == '\'' || ch == '"') {
                quote = ch;
            } else if (ch == '>') {
                break;
            }
        }
        if (end == html.size()) {
            output += escape(html.mid(open));
            break;
        }
        start = end + 1;
        const QString name = match.captured(2).toLower();
        const bool closing = !match.captured(1).isEmpty();
        if (ignored.contains(name) && !closing) {
            const QRegularExpression close(QStringLiteral("</%1\\s*>").arg(name), QRegularExpression::CaseInsensitiveOption);
            const auto finish = close.match(html, start);
            if (!finish.hasMatch())
                break;
            start = finish.capturedEnd();
        } else if (tags.contains(name)) {
            output += '<' + match.captured(1) + name + '>';
        } else if (name == "img" && !closing) {
            output += QStringLiteral("[Image omitted]");
        }
    }
    return output;
}

QString markdownPreview(const QString &markdown, const QString &path)
{
    const QByteArray source = markdown.toUtf8();
    QByteArray html;
    const auto write = [](const MD_CHAR *bytes, MD_SIZE n, void *target) {
        static_cast<QByteArray *>(target)->append(bytes, int(n));
    };
    if (md_html(source.constData(), MD_SIZE(source.size()), write, &html,
                MD_DIALECT_GITHUB | MD_FLAG_NOHTML, 0) != 0)
        return {};

    const QString rendered = QString::fromUtf8(html);
    static const QRegularExpression images(QStringLiteral(R"IMG(<img src="([^"]*)" alt="([^"]*)"[^>]*>)IMG"));
    const QString folder = QFileInfo(path).dir().canonicalPath();
    auto matches = images.globalMatch(rendered);
    QString preview;
    int offset = 0;
    int budget = 8 * 1024 * 1024;
    while (matches.hasNext()) {
        const auto match = matches.next();
        preview += rendered.mid(offset, match.capturedStart() - offset);
        offset = match.capturedEnd();
        const QUrl url = QUrl::fromEncoded(match.captured(1).toUtf8(), QUrl::StrictMode);
        const QString relative = url.path();
        const QFileInfo target(QDir(folder).filePath(relative));
        const QString actual = target.canonicalFilePath();
        const QString alt = match.captured(2);
        QByteArray data;
        QByteArray type;
        if (!folder.isEmpty() && url.isRelative() && !url.hasQuery() && !url.hasFragment()
                && !relative.startsWith('/') && actual.startsWith(folder + '/') && target.isFile()
                && target.size() <= qMin(2 * 1024 * 1024, budget)) {
            QFile image(actual);
            if (image.open(QIODevice::ReadOnly)) {
                QImageReader reader(&image);
                type = reader.format().toLower();
                const QSize size = reader.size();
                if ((type == "png" || type == "jpeg" || type == "gif") && size.isValid()
                        && qint64(size.width()) * size.height() <= 4000000 && image.seek(0))
                    data = image.readAll();
            }
        }
        budget -= data.size();
        preview += data.isEmpty() ? QStringLiteral("[%1]").arg(alt)
            : QStringLiteral("<img src=\"data:image/%1;base64,%2\" alt=\"%3\" />")
                .arg(QString::fromLatin1(type), QString::fromLatin1(data.toBase64()), alt);
    }
    return preview + rendered.mid(offset);
}
}

bool SourceFile::load(const QByteArray &bytes, const QByteArray &codec)
{
    if (!encoding.decode(bytes, codec, &text))
        return false;
    originalBytes = bytes;
    savedText = text;
    return true;
}

bool SourceFile::bytes(QByteArray *output) const
{
    if (modified())
        return encoding.encode(text, output, &savedText);
    *output = originalBytes;
    return true;
}

QString sourceGrammar(const QString &format, const QString &path, const QString &text)
{
    const QFileInfo file(path);
    const QString suffix = file.suffix().toLower();
    const QString name = file.fileName().toLower();
    if (format == "txt") {
        static const QStringList shells = {"sh", "bash", "zsh", "fish", "ksh", "dash"};
        static const QStringList cLike = {"c", "h", "cc", "cpp", "cxx", "hpp", "hxx", "cs", "java", "kt", "kts",
                                         "swift", "go", "rs", "dart", "qml"};
        if (name == "makefile" || name == "gnumakefile" || suffix == "mk")
            return QStringLiteral("make");
        if (name == "dockerfile" || name == "containerfile" || name.startsWith("dockerfile.") || name.endsWith(".dockerfile"))
            return QStringLiteral("docker");
        if (name == "cmakelists.txt" || suffix == "cmake")
            return QStringLiteral("cmake");
        if (name == ".gitignore" || name == ".dockerignore")
            return QStringLiteral("ignore");
        if (suffix == "diff" || suffix == "patch")
            return QStringLiteral("patch");
        if (cLike.contains(suffix))
            return QStringLiteral("c-like");
        if (shells.contains(suffix))
            return QStringLiteral("shell");
        if (text.startsWith("#!")) {
            const int end = text.indexOf('\n');
            const auto firstLine = text.mid(2, end >= 0 ? qMin(end - 2, 510) : 510);
            static const QRegularExpression interpreter(
                QStringLiteral(R"(^\s*(?:(?:\S*/)?env(?:\s+(?:-S|--split-string))?\s+)?(?:\S*/)?([\w.+-]+)(?=\s|$))"));
            const QString program = interpreter.match(firstLine).captured(1);
            if (shells.contains(program))
                return QStringLiteral("shell");
            static const QRegularExpression python(QStringLiteral(R"(^python(?:[23](?:\.\d+)?)?$)"));
            if (python.match(program).hasMatch())
                return QStringLiteral("py");
            if (program == "node" || program == "nodejs" || program == "bun")
                return QStringLiteral("js");
            if (program == "deno" || program == "tsx")
                return QStringLiteral("ts");
        }
    }
    if (format == "ts" && suffix == "tsx")
        return QStringLiteral("tsx");
    if (format == "json" && suffix == "jsonc")
        return QStringLiteral("jsonc");
    if (format == "ini" && (suffix == "env" || suffix == "properties"))
        return suffix;
    return format;
}

QVariantList sourceGrammars()
{
    QVariantList list{QVariantMap{{"value", ""}, {"label", "Automatic"}}};
    for (const auto &grammar : grammars)
        list.append(QVariantMap{{"value", grammar.first}, {"label", grammar.second}});
    return list;
}

bool validSourceGrammar(const QString &grammar)
{
    return grammar.isEmpty() || std::any_of(std::begin(grammars), std::end(grammars),
        [&](const auto &item) { return item.first == grammar; });
}

void SourceFile::analyse(const QString &format, const QString &path, const QString &overrideGrammar)
{
    issues.clear();
    preview.clear();
    structure.clear();
    const QString grammar = overrideGrammar.isEmpty() ? sourceGrammar(format, path, text) : overrideGrammar;
    if (format == "md")
        preview = markdownPreview(text, path);
    else if (format == "html")
        preview = staticHtmlPreview(text);
    if (grammar == "txt" || grammar == "css" || grammar == "html" || grammar == "c-like" || grammar == "patch"
            || grammar == "shell" || grammar == "make" || grammar == "docker" || grammar == "cmake" || grammar == "ignore")
        return;
    if (text.size() > DiagnosticChars) {
        issue(issues, 1, QStringLiteral("Syntax diagnostics are paused for this large file"));
        return;
    }
    const TSLanguage *language = grammar == "py" ? tree_sitter_python()
        : grammar == "js" ? tree_sitter_javascript()
        : grammar == "ts" ? tree_sitter_typescript() : grammar == "tsx" ? tree_sitter_tsx() : nullptr;
    if (language)
        treeIssues(issues, text, language);
    else if (grammar == "tex")
        texIssues(issues, text.split('\n'));
    else if (grammar == "md")
        markdownIssues(issues, text.split('\n'));
    else
        analyseConfig(grammar, text, issues, structure);
    std::stable_sort(issues.begin(), issues.end(), [](const QVariant &left, const QVariant &right) {
        return left.toMap().value("line").toInt() < right.toMap().value("line").toInt();
    });
}
