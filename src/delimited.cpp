#include "delimited.h"

#include <QFile>
#include <QRegularExpression>
#include <QStringList>

namespace {
QChar guessedSeparator(const QString &text)
{
    int best = 0;
    QChar choice = ',';
    for (const QChar candidate : {QChar(','), QChar(';'), QChar('\t'), QChar('|')}) {
        int fields = 1, expected = 0, matching = 0;
        bool quoted = false;
        int offset = 0;
        for (; offset < text.size() && matching < 12; ++offset) {
            const QChar ch = text.at(offset);
            if (ch == '"' && (quoted || offset == 0 || text.at(offset - 1) == candidate || text.at(offset - 1) == '\n'))
                quoted = !quoted;
            else if (!quoted && ch == candidate)
                ++fields;
            else if (!quoted && ch == '\n') {
                if (!expected)
                    expected = fields;
                if (fields != expected)
                    break;
                ++matching;
                fields = 1;
            }
        }
        if (offset == text.size() && !quoted && fields > 1 && (!expected || fields == expected)) {
            expected = fields;
            ++matching;
        }
        const int score = expected > 1 ? matching * 10 + qMin(expected, 9) : 0;
        if (score > best) {
            best = score;
            choice = candidate;
        }
    }
    return choice;
}
}

bool parseTable(const QString &text, QChar separator, TableRows *rows, QString *error, bool prefix)
{
    enum class Mode { Start, Bare, Quoted, Closed };
    Mode mode = Mode::Start;
    QString field;
    QStringList row;
    rows->clear();
    int line = 1;
    auto append = [&] {
        row.append(std::move(field));
        field.clear();
        mode = Mode::Start;
    };
    for (const QChar ch : text) {
        if (ch == '"' && mode != Mode::Bare) {
            if (mode == Mode::Closed) {
                field += ch;
                mode = Mode::Quoted;
            } else {
                mode = mode == Mode::Quoted ? Mode::Closed : Mode::Quoted;
            }
        } else if (mode == Mode::Quoted) {
            field += ch;
        } else if (ch == separator) {
            append();
        } else if (ch == '\n') {
            append();
            rows->append(std::move(row));
            row.clear();
        } else if (mode == Mode::Closed) {
            *error = QStringLiteral("Unexpected text after a closing quote on line %1.").arg(line);
            return false;
        } else {
            field += ch;
            mode = Mode::Bare;
        }
        if (ch == '\n')
            ++line;
    }
    // A prefix can stop inside any field, including a quoted field that spans lines.
    if (prefix)
        return true;
    if (mode == Mode::Quoted) {
        *error = QStringLiteral("An opening quote has no closing quote before line %1.").arg(line);
        return false;
    }
    if (mode != Mode::Start || !row.isEmpty()) {
        append();
        rows->append(std::move(row));
    }
    return true;
}

namespace {
QRegularExpression decimalPattern(QChar mark)
{
    return QRegularExpression(QStringLiteral("^[+-]?[0-9]+%1[0-9]+(?:[Ee][+-]?[0-9]+)?$")
        .arg(QRegularExpression::escape(QString(mark))));
}

QString normaliseDecimal(QString value, const QRegularExpression &pattern, QChar from, QChar to)
{
    if (from != to && pattern.match(value).hasMatch())
        value.replace(from, to);
    return value;
}
}

QString tableText(const TableRows &rows, QChar separator, QChar decimalFrom, QChar decimalTo)
{
    const auto decimal = decimalPattern(decimalFrom);
    QString result;
    for (const auto &row : rows) {
        for (int column = 0; column < row.size(); ++column) {
            if (column)
                result += separator;
            QString field = normaliseDecimal(row.at(column), decimal, decimalFrom, decimalTo);
            if (field.contains(separator) || field.contains('"') || field.contains('\n')) {
                result += '"';
                result += field.replace(QStringLiteral("\""), QStringLiteral("\"\""));
                result += '"';
            } else {
                result += field;
            }
        }
        result += '\n';
    }
    return result;
}

bool DelimitedFile::load(const QByteArray &bytes, const QByteArray &codec, QChar delimiter,
                         QChar decimalMark, TableRows *rows, QString *error, bool prefix)
{
    QString text;
    if (!encoding.decode(bytes, codec, &text, prefix)) {
        *error = QStringLiteral("Cannot decode this table. Select its encoding.");
        return false;
    }
    separator = delimiter.isNull() ? guessedSeparator(text) : delimiter;
    decimal = decimalMark == ',' ? ',' : '.';
    return parseTable(text, separator, rows, error, prefix);
}

QByteArray DelimitedFile::engineCsv(const TableRows &rows) const
{
    return tableText(rows, ',', decimal, '.').toUtf8();
}

bool DelimitedFile::encode(const TableRows &rows, QByteArray *bytes) const
{
    return encoding.encode(tableText(rows, separator, '.', decimal), bytes);
}

QChar dialectCharacter(const QVariantMap &options, const QString &key)
{
    const QString text = options.value(key).toString();
    return text.size() == 1 ? text.at(0) : QChar();
}

QVariantMap previewTable(const QString &path, const QVariantMap &options)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly))
        return {{"error", file.errorString()}};
    constexpr int sampleSize = 256 * 1024;
    const QByteArray sample = file.read(sampleSize);
    if (file.error() != QFileDevice::NoError)
        return {{"error", file.errorString()}};
    const bool complete = file.atEnd();
    DelimitedFile dialect;
    TableRows rows;
    QString error;
    if (!dialect.load(sample, options.value("encoding").toByteArray(), dialectCharacter(options, "delimiter"),
                      dialectCharacter(options, "decimal"), &rows, &error, !complete))
        return {{"error", error}};
    const auto decimal = decimalPattern(dialect.decimal);
    int columns = 0;
    QVariantList preview;
    for (const auto &row : rows) {
        columns = qMax(columns, row.size());
        if (preview.size() >= 10)
            continue;
        QStringList sample;
        for (const QString &field : row.mid(0, 8))
            sample.append(normaliseDecimal(field, decimal, dialect.decimal, '.').left(160));
        preview.append(QVariant::fromValue(sample));
    }
    return {{"rows", rows.size()}, {"columns", columns}, {"sampled", !complete},
            {"encoding", QString::fromLatin1(dialect.encoding.name)}, {"delimiter", QString(dialect.separator)},
            {"decimal", QString(dialect.decimal)}, {"preview", preview}};
}
