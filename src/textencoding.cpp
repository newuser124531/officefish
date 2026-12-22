#include "textencoding.h"

#include <QTextCodec>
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
    newline = QStringLiteral("\n");
    if (crlf > 0 && crlf >= lf && crlf >= cr)
        newline = QStringLiteral("\r\n");
    else if (cr > lf)
        newline = QStringLiteral("\r");
    text->replace(QStringLiteral("\r\n"), QStringLiteral("\n")).replace('\r', '\n');
    return true;
}

bool TextEncoding::encode(const QString &text, QByteArray *bytes) const
{
    const auto *codec = QTextCodec::codecForName(name);
    if (!codec)
        return false;
    QString lines = text;
    if (newline != QStringLiteral("\n"))
        lines.replace(QStringLiteral("\n"), newline);
    QTextCodec::ConverterState writing(QTextCodec::IgnoreHeader);
    *bytes = bom + codec->fromUnicode(lines.constData(), lines.size(), &writing);
    return !writing.invalidChars && !writing.remainingChars;
}
