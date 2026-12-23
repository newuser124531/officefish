#include "configsyntax.h"

#include <QElapsedTimer>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QRegularExpression>
#include <QXmlStreamReader>
#include <toml.hpp>
#include <yaml.h>

namespace {

void issue(QVariantList &issues, int line, const QString &message)
{
    if (issues.size() < 100)
        issues.append(QVariantMap{{"line", line}, {"message", message}});
}

void entry(QVariantList &structure, const QString &label, int depth, int line = 0)
{
    if (!label.isEmpty() && depth < 8 && structure.size() < 250)
        structure.append(QVariantMap{{"label", label.left(160)}, {"depth", depth}, {"line", line}});
}

void jsonOutline(QVariantList &structure, const QJsonValue &value, int depth)
{
    if (depth >= 8 || structure.size() >= 250)
        return;
    if (value.isObject()) {
        const auto object = value.toObject();
        for (auto item = object.begin(); item != object.end() && structure.size() < 250; ++item) {
            entry(structure, item.key(), depth);
            jsonOutline(structure, item.value(), depth + 1);
        }
    } else if (value.isArray()) {
        const auto array = value.toArray();
        for (int i = 0; i < array.size() && structure.size() < 250; ++i) {
            entry(structure, QStringLiteral("[%1]").arg(i), depth);
            jsonOutline(structure, array.at(i), depth + 1);
        }
    }
}

// Mask comments and trailing commas while keeping parser error offsets aligned.
QByteArray jsonWithComments(QByteArray bytes, int *unclosed)
{
    bool quoted = false;
    bool escaped = false;
    for (int i = 0; i < bytes.size(); ++i) {
        const char ch = bytes.at(i);
        if (quoted) {
            if (ch == '"' && !escaped)
                quoted = false;
            escaped = ch == '\\' && !escaped;
        } else if (ch == '"') {
            quoted = true;
        } else if (ch == '/' && i + 1 < bytes.size()) {
            const char next = bytes.at(i + 1);
            if (next != '/' && next != '*')
                continue;
            const int start = i;
            bytes[i++] = ' ';
            bytes[i++] = ' ';
            if (next == '/') {
                while (i < bytes.size() && bytes.at(i) != '\n')
                    bytes[i++] = ' ';
            } else {
                while (i + 1 < bytes.size() && !(bytes.at(i) == '*' && bytes.at(i + 1) == '/')) {
                    if (bytes.at(i) != '\n')
                        bytes[i] = ' ';
                    ++i;
                }
                if (i + 1 >= bytes.size()) {
                    *unclosed = start;
                    return bytes;
                }
                bytes[i++] = ' ';
                bytes[i++] = ' ';
            }
            --i;
        }
    }
    quoted = false;
    escaped = false;
    int previous = -1;
    int beforeComma = -1;
    for (int i = 0; i < bytes.size(); ++i) {
        const char ch = bytes.at(i);
        if (quoted) {
            if (ch == '"' && !escaped) {
                quoted = false;
                previous = i;
            }
            escaped = ch == '\\' && !escaped;
        } else if (ch == '"') {
            quoted = true;
        } else if (ch != ' ' && ch != '\t' && ch != '\r' && ch != '\n') {
            if ((ch == ']' || ch == '}') && previous >= 0 && bytes.at(previous) == ',' && beforeComma >= 0) {
                const char value = bytes.at(beforeComma);
                if (value != '[' && value != '{' && value != ':' && value != ',')
                    bytes[previous] = ' ';
            }
            if (ch == ',')
                beforeComma = previous;
            previous = i;
        }
    }
    return bytes;
}

void jsonAnalysis(const QString &grammar, const QString &text, QVariantList &issues, QVariantList &structure)
{
    const QByteArray original = text.toUtf8();
    int unclosed = -1;
    const QByteArray bytes = grammar == "jsonc" ? jsonWithComments(original, &unclosed) : original;
    if (unclosed >= 0) {
        issue(issues, original.left(unclosed).count('\n') + 1, QStringLiteral("Unclosed block comment"));
        return;
    }
    if (bytes.trimmed().isEmpty())
        return;
    QJsonParseError error;
    const auto json = QJsonDocument::fromJson(bytes, &error);
    if (!json.isNull()) {
        jsonOutline(structure, json.isArray() ? QJsonValue(json.array()) : QJsonValue(json.object()), 0);
    } else if (QJsonDocument::fromJson(QByteArray("[") + bytes + "]").array().size() != 1) {
        issue(issues, bytes.left(error.offset).count('\n') + 1, error.errorString());
    }
}

void yamlAnalysis(const QString &text, QVariantList &issues, QVariantList &structure)
{
    const QByteArray bytes = text.toUtf8();
    yaml_parser_t parser;
    if (!yaml_parser_initialize(&parser)) {
        issue(issues, 1, QStringLiteral("YAML parser unavailable"));
        return;
    }
    yaml_parser_set_input_string(&parser, reinterpret_cast<const unsigned char *>(bytes.constData()), size_t(bytes.size()));
    QElapsedTimer timer;
    timer.start();
    int depth = 0;
    while (timer.elapsed() < 150) {
        yaml_event_t event;
        if (!yaml_parser_parse(&parser, &event)) {
            const QString message = parser.problem ? QString::fromUtf8(parser.problem) : QStringLiteral("Invalid YAML");
            issue(issues, int(parser.problem_mark.line) + 1, message);
            break;
        }
        const int line = int(event.start_mark.line) + 1;
        const auto kind = event.type;
        if (kind == YAML_MAPPING_START_EVENT || kind == YAML_SEQUENCE_START_EVENT) {
            ++depth;
        } else if (kind == YAML_MAPPING_END_EVENT || kind == YAML_SEQUENCE_END_EVENT) {
            --depth;
        } else if (kind == YAML_SCALAR_EVENT) {
            const auto &scalar = event.data.scalar;
            entry(structure, QString::fromUtf8(reinterpret_cast<const char *>(scalar.value),
                                               int(qMin<size_t>(scalar.length, 640))), qMax(0, depth - 1), line);
        }
        yaml_event_delete(&event);
        if (kind == YAML_STREAM_END_EVENT)
            break;
    }
    if (timer.elapsed() >= 150)
        issue(issues, 1, QStringLiteral("YAML diagnostics stopped after reaching the time budget"));
    yaml_parser_delete(&parser);
}

void tomlOutline(QVariantList &structure, const toml::table &table, int depth)
{
    if (depth >= 8 || structure.size() >= 250)
        return;
    for (const auto &[key, value] : table) {
        const auto name = key.str();
        entry(structure, QString::fromUtf8(name.data(), int(name.size())), depth, int(value.source().begin.line));
        if (const auto *nested = value.as_table())
            tomlOutline(structure, *nested, depth + 1);
        if (structure.size() >= 250)
            break;
    }
}

void iniAnalysis(const QString &grammar, const QString &text, QVariantList &issues, QVariantList &structure)
{
    const auto lines = text.split('\n');
    static const QRegularExpression section(QStringLiteral(R"(^\[([^\[\]]+)\]\s*(?:[;#].*)?$)"));
    static const QRegularExpression property(QStringLiteral(R"(^((?:\\.|[^\s=:])+)(?:\s*[:=]|\s+|$))"));
    static const QRegularExpression environment(QStringLiteral(R"(^(?:export\s+)?([A-Za-z_][A-Za-z0-9_]*)\s*=)"));
    static const QRegularExpression assignment(QStringLiteral(R"(^([^=:]+?)\s*[:=])"));
    bool insideSection = false;
    bool continued = false;
    for (int index = 0; index < lines.size(); ++index) {
        const QString line = lines.at(index).trimmed();
        if (continued) {
            continued = line.endsWith('\\');
            continue;
        }
        if (line.isEmpty() || line.startsWith('#') || line.startsWith(';') || line.startsWith('!'))
            continue;
        if (line.startsWith('[')) {
            const auto token = section.match(line);
            if (!token.hasMatch())
                issue(issues, index + 1, QStringLiteral("Invalid section header"));
            else
                entry(structure, token.captured(1), 0, index + 1);
            insideSection = true;
        } else {
            const auto token = (grammar == "properties" ? property : grammar == "env" ? environment : assignment).match(line);
            if (!token.hasMatch() || token.captured(1).trimmed().isEmpty())
                issue(issues, index + 1, QStringLiteral("Expected a setting name and value"));
            else
                entry(structure, token.captured(1).trimmed(), insideSection ? 1 : 0, index + 1);
        }
        continued = line.endsWith('\\');
    }
}

}

void analyseConfig(const QString &grammar, const QString &text, QVariantList &issues, QVariantList &structure)
{
    if (grammar == "json" || grammar == "jsonc") {
        jsonAnalysis(grammar, text, issues, structure);
    } else if (grammar == "yaml") {
        yamlAnalysis(text, issues, structure);
    } else if (grammar == "toml") {
        try {
            const auto bytes = text.toUtf8();
            tomlOutline(structure, toml::parse(std::string_view(bytes.constData(), size_t(bytes.size()))), 0);
        } catch (const toml::parse_error &error) {
            issue(issues, int(error.source().begin.line), QString::fromUtf8(error.description().data(), int(error.description().size())));
        }
    } else if (grammar == "xml" && !text.trimmed().isEmpty()) {
        QXmlStreamReader xml(text);
        int depth = 0;
        while (!xml.atEnd()) {
            const auto token = xml.readNext();
            if (token == QXmlStreamReader::DTD) {
                issue(issues, int(xml.lineNumber()), QStringLiteral("XML validation stops at the document type declaration."));
                return;
            }
            if (token == QXmlStreamReader::StartElement)
                entry(structure, xml.qualifiedName().toString(), depth++, int(xml.lineNumber()));
            else if (token == QXmlStreamReader::EndElement)
                --depth;
        }
        if (xml.hasError())
            issue(issues, int(xml.lineNumber()), xml.errorString());
    } else if (grammar == "ini" || grammar == "env" || grammar == "properties") {
        iniAnalysis(grammar, text, issues, structure);
    }
}

QString indentJson(const QString &text)
{
    // Format only whitespace outside strings. Preserve number tokens, duplicate keys and key order.
    QVariantList issues, structure;
    jsonAnalysis("json", text, issues, structure);
    if (!issues.isEmpty() || text.trimmed().isEmpty())
        return text;
    QString output;
    int depth = 0;
    QChar previous;
    bool quoted = false;
    bool escaped = false;
    auto newline = [&] { output += '\n'; output += QString(qMin(depth, 512) * 2, QChar(' ')); };
    for (const QChar ch : text) {
        if (quoted) {
            output += ch;
            if (ch == '"' && !escaped) {
                quoted = false;
                previous = ch;
            }
            escaped = ch == '\\' && !escaped;
            continue;
        }
        if (ch.isSpace())
            continue;
        const bool close = ch == ']' || ch == '}';
        const bool opened = previous == '[' || previous == '{';
        if (close)
            --depth;
        if ((close && !opened) || (!close && (opened || previous == ',')))
            newline();
        output += ch;
        if (ch == ':')
            output += ' ';
        if (ch == '[' || ch == '{')
            ++depth;
        quoted = ch == '"';
        previous = ch;
    }
    if (text.endsWith('\n'))
        output += '\n';
    return output;
}
