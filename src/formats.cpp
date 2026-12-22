#include "formats.h"
#include "textencoding.h"

#include <QFile>
#include <QFileInfo>
#include <QMimeDatabase>
#include <QtEndian>
#include <QXmlStreamReader>

namespace {
const QList<FileFormat> &registry()
{
    static const auto list = [] {
        QList<FileFormat> result;
        QFile file(QStringLiteral(":/officefish/formats.tsv"));
        if (!file.open(QIODevice::ReadOnly))
            return result;
        file.readLine();
        while (!file.atEnd()) {
            const auto fields = QString::fromUtf8(file.readLine()).trimmed().split('\t');
            if (fields.size() == 8)
                result.append({fields.at(0), fields.at(1), fields.at(3), fields.at(4),
                               fields.at(5).split(','), fields.at(6).split(';'), fields.at(2) == "1", fields.at(7).split(',')});
        }
        return result;
    }();
    return list;
}

quint16 u16(const QByteArray &bytes, int offset)
{
    return qFromLittleEndian<quint16>(reinterpret_cast<const uchar *>(bytes.constData() + offset));
}

quint32 u32(const QByteArray &bytes, int offset)
{
    return qFromLittleEndian<quint32>(reinterpret_cast<const uchar *>(bytes.constData() + offset));
}

// Inspect names and the stored ODF mimetype without unpacking untrusted documents.
QString zipFormat(QFile &file)
{
    const auto tailStart = qMax<qint64>(0, file.size() - 65557);
    if (!file.seek(tailStart))
        return {};
    const QByteArray tail = file.read(65557);
    int end = tail.size() - 22;
    for (; end >= 0; --end) {
        if (tail.mid(end, 4) == QByteArrayLiteral("PK\x05\x06") && end + 22 + u16(tail, end + 20) == tail.size())
            break;
    }
    if (end < 0 || u16(tail, end + 4) || u16(tail, end + 6))
        return {};
    const quint16 entries = u16(tail, end + 10);
    const qint64 length = u32(tail, end + 12);
    const qint64 start = u32(tail, end + 16);
    if (entries == 0xffff || length > 16 * 1024 * 1024 || start + length > tailStart + end || !file.seek(start))
        return {};
    QString office;
    QString odf;
    bool types = false;
    bool odfContent = false;
    for (int i = 0; i < entries; ++i) {
        const auto header = file.read(46);
        if (header.size() != 46 || !header.startsWith(QByteArrayLiteral("PK\x01\x02")))
            return {};
        const int nameLength = u16(header, 28);
        const QByteArray name = file.read(nameLength);
        const qint64 next = file.pos() + u16(header, 30) + u16(header, 32);
        if (name.size() != nameLength || next > start + length)
            return {};
        if (name == "[Content_Types].xml")
            types = true;
        else if (name == "word/document.xml")
            office = "docx";
        else if (name == "xl/workbook.xml")
            office = "xlsx";
        else if (name == "ppt/presentation.xml")
            office = "pptx";
        else if (name == "content.xml")
            odfContent = true;
        else if (name == "mimetype" && u16(header, 10) == 0 && u32(header, 24) <= 128) {
            if (file.seek(u32(header, 42))) {
                const auto local = file.read(30);
                if (local.size() == 30 && local.startsWith(QByteArrayLiteral("PK\x03\x04")) && u16(local, 8) == 0
                        && file.seek(file.pos() + u16(local, 26) + u16(local, 28))) {
                    const QByteArray type = file.read(u32(header, 24));
                    if (type == "application/vnd.oasis.opendocument.text") odf = "odt";
                    else if (type == "application/vnd.oasis.opendocument.spreadsheet") odf = "ods";
                    else if (type == "application/vnd.oasis.opendocument.presentation") odf = "odp";
                }
            }
        }
        if (!file.seek(next))
            return {};
    }
    return types && !office.isEmpty() ? office : odfContent ? odf : QString();
}
}

QList<FileFormat> fileFormats()
{
    return registry();
}

FileFormat formatForSuffix(const QString &suffix)
{
    for (const auto &format : registry())
        if (format.extensions.contains(suffix.toLower()))
            return format;
    return {};
}

FileFormat detectFormat(const QString &path, QString *error)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly)) {
        *error = QStringLiteral("Cannot read this file. %1").arg(file.errorString());
        return {};
    }
    const auto header = file.peek(4096);
    const auto named = formatForSuffix(QFileInfo(path).suffix());
    if (header.trimmed().startsWith("%PDF-"))
        return formatForSuffix("pdf");
    if (header.startsWith("{\\rtf"))
        return formatForSuffix("rtf");
    if (header.startsWith(QByteArrayLiteral("PK\x03\x04"))) {
        const auto format = formatForSuffix(zipFormat(file));
        if (format.valid())
            return format;
        // A named office document can use ZIP64 or a non-standard member layout.
        // Its converter performs the final validation.
        if (named.id == "docx" || named.id == "xlsx" || named.id == "pptx"
                || named.id == "odt" || named.id == "ods" || named.id == "odp")
            return named;
        *error = QStringLiteral("This archive is damaged or is a type OfficeFish cannot open.");
        return {};
    }
    if (header.startsWith(QByteArray::fromHex("d0cf11e0a1b11ae1"))) {
        // Encrypted OOXML uses the same container as legacy Office documents.
        if (named.id == "docx" || named.id == "xlsx" || named.id == "pptx")
            return named;
        const QString mime = QMimeDatabase().mimeTypeForFile(path, QMimeDatabase::MatchContent).name();
        for (const QString &suffix : {QStringLiteral("xls"), QStringLiteral("doc"), QStringLiteral("ppt")}) {
            const auto legacy = formatForSuffix(suffix);
            if (legacy.mimeTypes.contains(mime))
                return legacy;
        }
        if (named.id == "doc" || named.id == "xls" || named.id == "ppt")
            return named;
    }
    if (named.source() || named.delimited())
        return named;
    if (!named.valid()) {
        // A decoded prefix distinguishes XML source and ordinary text from binary lookalikes.
        TextEncoding encoding;
        QString text;
        if (encoding.decode(header, {}, &text, file.size() > header.size())
                && !text.contains(QChar(0x001b))) {
            const QString trimmed = text.trimmed();
            if (trimmed.startsWith('<')) {
                QXmlStreamReader xml(trimmed);
                while (!xml.atEnd()) {
                    const auto token = xml.readNext();
                    if (token == QXmlStreamReader::DTD || token == QXmlStreamReader::StartElement)
                        return formatForSuffix("xml");
                }
            }
            const auto mime = QMimeDatabase().mimeTypeForFile(path, QMimeDatabase::MatchContent);
            if (mime.name() == QStringLiteral("text/plain") || header.isEmpty())
                return formatForSuffix("txt");
        }
    }
    *error = named.valid() ? QStringLiteral("The file is damaged or its contents do not match its format.")
                           : QStringLiteral("This format is unsupported. Try Open as text for a text file.");
    return {};
}

QVariantList creationFormats()
{
    QVariantList result;
    for (const auto &format : registry()) {
        if (format.create)
            result.append(QVariantMap{{"id", format.id}, {"label", format.label}, {"suffix", format.extensions.first()}, {"extensions", format.extensions}});
    }
    result.append(QVariantMap{{"id", "custom"}, {"label", "Custom text file"}, {"suffix", ""}, {"extensions", QStringList()}});
    return result;
}
