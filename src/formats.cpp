#include "formats.h"
#include "textencoding.h"

#include <QFile>
#include <QFileInfo>
#include <QMimeDatabase>
#include <QSet>
#include <QtEndian>
#include <QXmlStreamReader>
#include <algorithm>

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

struct ArchiveFormat {
    QString id;
    bool hasDirectory = false;
    bool needsConverter = false;
};

// Inspect names and the stored ODF mimetype without unpacking untrusted documents.
ArchiveFormat zipFormat(QFile &file)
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
    if (entries == 0xffff || start == 0xffffffff || length == 0xffffffff || length > 16 * 1024 * 1024)
        return {{}, false, true};
    if (start + length > tailStart + end || !file.seek(start))
        return {};
    QString office;
    QString odf;
    bool types = false;
    bool odfContent = false;
    bool fixedSequence = false;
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
        else if (name == "xl/workbook.bin")
            office = "xlsb";
        else if (name == "ppt/presentation.xml")
            office = "pptx";
        else if (name == "content.xml")
            odfContent = true;
        else if (name.toLower().endsWith(".fdseq"))
            fixedSequence = true;
        else if (name == "mimetype" && u16(header, 10) == 0 && u32(header, 24) <= 128) {
            if (file.seek(u32(header, 42))) {
                const auto local = file.read(30);
                if (local.size() == 30 && local.startsWith(QByteArrayLiteral("PK\x03\x04")) && u16(local, 8) == 0
                        && file.seek(file.pos() + u16(local, 26) + u16(local, 28))) {
                    const QByteArray type = file.read(u32(header, 24));
                    if (type == "application/vnd.oasis.opendocument.text") odf = "odt";
                    else if (type == "application/vnd.oasis.opendocument.spreadsheet") odf = "ods";
                    else if (type == "application/vnd.oasis.opendocument.presentation") odf = "odp";
                    else if (type == "application/vnd.oasis.opendocument.text-template") odf = "ott";
                    else if (type == "application/vnd.oasis.opendocument.spreadsheet-template") odf = "ots";
                    else if (type == "application/vnd.oasis.opendocument.presentation-template") odf = "otp";
                }
            }
        }
        if (!file.seek(next))
            return {};
    }
    if (types && !office.isEmpty())
        return {office, true, true};
    if (odfContent && !odf.isEmpty())
        return {odf, true, true};
    if (types && fixedSequence)
        return {QStringLiteral("xps"), true, false};
    return {{}, true, types || odfContent};
}

QString compoundOfficeFormat(QFile &file, const QByteArray &header)
{
    if (header.size() < 512 || u16(header, 28) != 0xfffe)
        return {};
    const auto major = u16(header, 26);
    const auto shift = u16(header, 30);
    if (!((major == 3 && shift == 9) || (major == 4 && shift == 12)))
        return {};
    const qint64 rootOffset = (qint64(u32(header, 48)) + 1) << shift;
    if (rootOffset > file.size() - 128 || !file.seek(rootOffset))
        return {};
    const QByteArray root = file.read(128);
    if (root.size() != 128 || root.at(66) != 5)
        return {};

    // The root storage's class ID distinguishes these legacy formats even when
    // the file extension is wrong and the MIME database reports generic OLE.
    const auto clsid = root.mid(80, 16).toHex();
    if (clsid == "0609020000000000c000000000000046")
        return QStringLiteral("doc");
    if (clsid == "1008020000000000c000000000000046" || clsid == "2008020000000000c000000000000046")
        return QStringLiteral("xls");
    if (clsid == "108d81649b4fcf1186ea00aa00b929e8")
        return QStringLiteral("ppt");
    return {};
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

bool reusableTemplateFormat(const QString &format)
{
    static const QSet<QString> supported = {"docx", "odt", "xlsx", "ods", "pptx", "odp"};
    return supported.contains(format);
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
    if (header.startsWith("AT&TFORM") && (header.mid(12, 4) == "DJVU" || header.mid(12, 4) == "DJVM"))
        return formatForSuffix("djvu");
    if (header.startsWith("{\\rtf"))
        return formatForSuffix("rtf");
    if (named.id == "fodt" || named.id == "fods" || named.id == "fodp") {
        QXmlStreamReader xml(header);
        const auto token = [&xml] {
            while (!xml.atEnd()) {
                const auto next = xml.readNext();
                if (next == QXmlStreamReader::DTD || next == QXmlStreamReader::StartElement)
                    return next;
            }
            return QXmlStreamReader::Invalid;
        }();
        const auto ns = QStringLiteral("urn:oasis:names:tc:opendocument:xmlns:office:1.0");
        if (token == QXmlStreamReader::StartElement && xml.namespaceUri() == ns && xml.name() == "document") {
            const QString family = named.id == "fods" ? "spreadsheet" : named.id == "fodp" ? "presentation" : "text";
            const QString mime = QStringLiteral("application/vnd.oasis.opendocument.") + family;
            if (xml.attributes().value(ns, "mimetype") == mime)
                return named;
        }
        *error = QStringLiteral("The file does not contain a matching flat OpenDocument root.");
        return {};
    }
    if (header.startsWith(QByteArrayLiteral("PK\x03\x04")) || header.startsWith(QByteArrayLiteral("PK\x05\x06"))) {
        const auto archive = zipFormat(file);
        const auto format = formatForSuffix(archive.id);
        static const QSet<QString> officeVariants = {"docm", "dotx", "xlsm", "xltx", "pptm", "ppsx"};
        if (format.valid() && officeVariants.contains(named.id) && named.save == format.id)
            return named;
        if (format.valid())
            return format;
        const bool officeArchive = reusableTemplateFormat(named.id) || officeVariants.contains(named.id)
            || named.id == "xlsb" || named.id == "ott" || named.id == "ots" || named.id == "otp";
        if (officeArchive && archive.needsConverter)
            return named;
        *error = archive.hasDirectory || archive.needsConverter
            ? QStringLiteral("This ZIP archive is not a supported office document.")
            : QStringLiteral("This ZIP archive is damaged or incomplete.");
        return {};
    }
    if (header.startsWith(QByteArray::fromHex("d0cf11e0a1b11ae1"))) {
        const auto known = formatForSuffix(compoundOfficeFormat(file, header));
        if (known.valid())
            return known;
        const QString mime = QMimeDatabase().mimeTypeForFile(path, QMimeDatabase::MatchContent).name();
        for (const QString &suffix : {QStringLiteral("xls"), QStringLiteral("doc"), QStringLiteral("ppt")}) {
            const auto legacy = formatForSuffix(suffix);
            if (legacy.mimeTypes.contains(mime))
                return legacy;
        }
        // Encrypted OOXML needs its suffix when the container reveals no editor type.
        if (named.id == "docx" || named.id == "xlsx" || named.id == "pptx" || named.id == "docm"
                || named.id == "dotx" || named.id == "xlsm" || named.id == "xltx"
                || named.id == "pptm" || named.id == "ppsx" || named.id == "doc" || named.id == "xls" || named.id == "ppt")
            return named;
        *error = QStringLiteral("This compound file is not a supported Office document.");
        return {};
    }
    if (named.source() || named.delimited())
        return named;
    if (!named.valid()) {
        // A decoded prefix distinguishes XML source and ordinary text from binary lookalikes.
        TextEncoding encoding;
        QString text;
        if (encoding.decode(header, {}, &text, file.size() > header.size())
                && std::none_of(text.cbegin(), text.cend(), [](QChar c) {
                    return c.category() == QChar::Other_Control && c != '\n' && c != '\t' && c != '\f';
                })) {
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
            static const QSet<QString> plainNames = {"makefile", "gnumakefile", "dockerfile", "containerfile",
                "cmakelists.txt", ".gitignore", ".gitattributes", ".editorconfig"};
            if (mime.inherits(QStringLiteral("text/plain")) || QFileInfo(path).suffix().isEmpty()
                    || header.isEmpty() || text.startsWith("#!")
                    || plainNames.contains(QFileInfo(path).fileName().toLower()))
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
        if (format.create) {
            const QString family = format.kind == "slide" ? "presentation"
                : format.kind == "sheet" || format.delimited() ? "spreadsheet" : "text";
            const QString suffix = format.extensions.first();
            result.append(QVariantMap{{"id", format.id}, {"family", family}, {"suffix", suffix},
                {"label", QStringLiteral("%1 (%2)").arg(format.label, suffix.toUpper())},
                {"extensions", format.extensions}});
        }
    }
    result.append(QVariantMap{{"id", "custom"}, {"family", "text"}, {"label", "Custom text file"},
        {"suffix", ""}, {"extensions", QStringList()}});
    return result;
}
