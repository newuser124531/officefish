#include "textencoding.h"

#include <QTextCodec>
#include <QHash>
#include <utility>

namespace {
const std::pair<QByteArray, QByteArray> markers[] = {
    {QByteArray::fromHex("0000feff"), "UTF-32BE"}, {QByteArray::fromHex("fffe0000"), "UTF-32LE"},
    {QByteArray::fromHex("efbbbf"), "UTF-8"}, {QByteArray::fromHex("fffe"), "UTF-16LE"},
    {QByteArray::fromHex("feff"), "UTF-16BE"}
};
}

bool TextEncoding::decode(const QByteArray &bytes, const QByteArray &requested, QString *text, bool prefix)
{
    name = requested.isEmpty() ? QByteArray("UTF-8") : requested;
    bom.clear();
    for (const auto &marker : markers) {
        if (bytes.startsWith(marker.first) && (requested.isEmpty() || requested == marker.second)) {
            bom = marker.first;
            name = marker.second;
            break;
        }
    }
    const auto *codec = QTextCodec::codecForName(name);
    if (!codec)
        return false;
    QTextCodec::ConverterState reading(QTextCodec::IgnoreHeader);
    *text = codec->toUnicode(bytes.constData() + bom.size(), bytes.size() - bom.size(), &reading);
    if (prefix && !text->isEmpty() && text->at(text->size() - 1).isHighSurrogate())
        text->chop(1);
    if (reading.invalidChars || (!prefix && reading.remainingChars) || text->contains(QChar(0)))
        return false;
    const int crlf = text->count(QStringLiteral("\r\n"));
    const int lf = text->count('\n') - crlf;
    const int cr = text->count('\r') - crlf;
    mixedEndings.clear();
    if (!prefix && int(crlf > 0) + int(lf > 0) + int(cr > 0) > 1) {
        mixedEndings.reserve(crlf + lf + cr);
        for (int i = 0; i < text->size(); ++i) {
            if (text->at(i) == '\r') {
                if (i + 1 < text->size() && text->at(i + 1) == '\n') {
                    mixedEndings.append('B');
                    ++i;
                } else {
                    mixedEndings.append('R');
                }
            } else if (text->at(i) == '\n') {
                mixedEndings.append('N');
            }
        }
    }
    newline = QStringLiteral("\n");
    if (crlf > 0 && crlf >= lf && crlf >= cr)
        newline = QStringLiteral("\r\n");
    else if (cr > lf)
        newline = QStringLiteral("\r");
    text->replace(QStringLiteral("\r\n"), QStringLiteral("\n")).replace('\r', '\n');
    return true;
}

bool TextEncoding::encode(const QString &text, QByteArray *bytes, const QString *previous) const
{
    const auto *codec = QTextCodec::codecForName(name);
    if (!codec)
        return false;
    QString lines;
    if (previous && !mixedEndings.isEmpty()) {
        // Keep individual endings outside the changed span. Inside it, retain
        // endings by line if the edit leaves the number of lines the same.
        int prefix = 0;
        const int common = qMin(previous->size(), text.size());
        while (prefix < common && previous->at(prefix) == text.at(prefix))
            ++prefix;
        int suffix = 0;
        while (suffix < common - prefix && previous->at(previous->size() - suffix - 1) == text.at(text.size() - suffix - 1))
            ++suffix;
        const int prefixCount = text.leftRef(prefix).count('\n');
        const int suffixCount = text.rightRef(suffix).count('\n');
        const int newCount = text.count('\n');
        const int oldCount = mixedEndings.size();
        QHash<QStringRef, int> unchanged;
        if (newCount != oldCount) {
            int begin = 0;
            for (int line = 0; line < oldCount; ++line) {
                const int end = previous->indexOf('\n', begin);
                const auto key = previous->midRef(begin, end - begin);
                const auto item = unchanged.find(key);
                if (item == unchanged.end())
                    unchanged.insert(key, line);
                else
                    item.value() = -1;
                begin = end + 1;
            }
        }
        int start = 0;
        for (int index = 0; index < newCount; ++index) {
            const int end = text.indexOf('\n', start);
            const auto line = text.midRef(start, end - start);
            lines += line;
            const int old = index < prefixCount || newCount == oldCount ? index
                : index >= newCount - suffixCount ? index + oldCount - newCount
                : unchanged.value(line, -1);
            if (old >= 0) {
                const char kind = mixedEndings.at(old);
                lines += kind == 'B' ? QStringLiteral("\r\n") : kind == 'R' ? QStringLiteral("\r") : QStringLiteral("\n");
            } else {
                lines += newline;
            }
            start = end + 1;
        }
        lines += text.midRef(start);
    } else {
        lines = text;
        if (newline != QStringLiteral("\n"))
            lines.replace(QStringLiteral("\n"), newline);
    }
    QTextCodec::ConverterState writing(QTextCodec::IgnoreHeader);
    *bytes = bom + codec->fromUnicode(lines.constData(), lines.size(), &writing);
    return !writing.invalidChars && !writing.remainingChars;
}
