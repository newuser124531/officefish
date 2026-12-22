#include "workbookcheck.h"

#include <QFile>
#include <QMap>
#include <QRegularExpression>
#include <QStringList>
#include <QXmlStreamReader>
#include <QtEndian>
#include <zlib.h>

namespace {

quint16 read16(const QByteArray &bytes, int offset)
{
    return qFromLittleEndian<quint16>(reinterpret_cast<const uchar *>(bytes.constData() + offset));
}

quint32 read32(const QByteArray &bytes, int offset)
{
    return qFromLittleEndian<quint32>(reinterpret_cast<const uchar *>(bytes.constData() + offset));
}

struct ZipMember {
    quint32 offset;
    quint32 compressedLength;
    quint32 length;
    quint16 method;
};

class WorkbookPackage
{
public:
    explicit WorkbookPackage(const QString &path) : file_(path)
    {
        if (!file_.open(QIODevice::ReadOnly))
            return;
        const auto start = qMax<qint64>(0, file_.size() - 65557);
        if (!file_.seek(start))
            return;
        const QByteArray tail = file_.read(65557);
        int eocd = tail.size() - 22;
        while (eocd >= 0 && (tail.mid(eocd, 4) != QByteArrayLiteral("PK\x05\x06")
                || eocd + 22 + read16(tail, eocd + 20) != tail.size()))
            --eocd;
        if (eocd < 0 || read16(tail, eocd + 4) || read16(tail, eocd + 6))
            return;
        const int count = read16(tail, eocd + 10);
        const qint64 central = read32(tail, eocd + 16);
        const qint64 end = central + read32(tail, eocd + 12);
        if (end > start + eocd || !file_.seek(central))
            return;
        for (int i = 0; i < count; ++i) {
            const QByteArray header = file_.read(46);
            if (header.size() != 46 || !header.startsWith(QByteArrayLiteral("PK\x01\x02")))
                return;
            const int length = read16(header, 28);
            const QByteArray name = file_.read(length);
            const qint64 next = file_.pos() + read16(header, 30) + read16(header, 32);
            if (name.size() != length || next > end || entries.contains(name))
                return;
            entries.insert(name, {read32(header, 42), read32(header, 20), read32(header, 24), read16(header, 10)});
            if (!file_.seek(next))
                return;
        }
        usable = entries.contains("xl/workbook.xml");
    }

    QByteArray member(const QByteArray &name)
    {
        const auto item = entries.constFind(name);
        constexpr int Limit = 32 * 1024 * 1024;
        if (item == entries.cend() || item->length > Limit || item->compressedLength > Limit || !file_.seek(item->offset))
            return {};
        const QByteArray header = file_.read(30);
        if (header.size() != 30 || !header.startsWith(QByteArrayLiteral("PK\x03\x04"))
                || !file_.seek(file_.pos() + read16(header, 26) + read16(header, 28)))
            return {};
        const QByteArray input = file_.read(item->compressedLength);
        if (input.size() != int(item->compressedLength))
            return {};
        if (item->method == 0)
            return input.size() == int(item->length) ? input : QByteArray();
        if (item->method != 8 || item->length == 0)
            return {};
        QByteArray output(int(item->length), '\0');
        z_stream stream{};
        stream.next_in = reinterpret_cast<Bytef *>(const_cast<char *>(input.constData()));
        stream.avail_in = uInt(input.size());
        stream.next_out = reinterpret_cast<Bytef *>(output.data());
        stream.avail_out = uInt(output.size());
        if (inflateInit2(&stream, -MAX_WBITS) != Z_OK)
            return {};
        const int status = inflate(&stream, Z_FINISH);
        inflateEnd(&stream);
        return status == Z_STREAM_END && stream.total_out == item->length ? output : QByteArray();
    }

    bool usable = false;
    QMap<QByteArray, ZipMember> entries;

private:
    QFile file_;
};

QStringList sharedStrings(WorkbookPackage &book)
{
    QStringList values;
    QXmlStreamReader xml(book.member("xl/sharedStrings.xml"));
    while (!xml.atEnd()) {
        xml.readNext();
        if (!xml.isStartElement() || xml.name() != "si")
            continue;
        QString text;
        while (!xml.atEnd()) {
            xml.readNext();
            if (xml.isEndElement() && xml.name() == "si")
                break;
            if (xml.isStartElement() && xml.name() == "t")
                text += xml.readElementText();
        }
        values.append(text);
    }
    return values;
}

struct NumberFormats {
    QStringList cellFormats;
    bool valid = true;
};

NumberFormats numberFormats(WorkbookPackage &book)
{
    NumberFormats result;
    if (!book.entries.contains("xl/styles.xml")) {
        result.cellFormats.append("General");
        return result;
    }
    QMap<int, QString> custom;
    QList<int> formats;
    QXmlStreamReader xml(book.member("xl/styles.xml"));
    while (!xml.atEnd()) {
        auto token = xml.readNext();
        if (token == QXmlStreamReader::DTD)
            return {{}, false};
        if (token != QXmlStreamReader::StartElement)
            continue;
        if (xml.name() == "numFmts") {
            while (xml.readNextStartElement()) {
                if (xml.name() == "numFmt") {
                    bool ok = false;
                    const int id = xml.attributes().value("numFmtId").toInt(&ok);
                    const QString code = xml.attributes().value("formatCode").toString();
                    if (!ok || id < 0 || code.isEmpty() || custom.contains(id))
                        return {{}, false};
                    custom.insert(id, code);
                }
                xml.skipCurrentElement();
            }
        } else if (xml.name() == "cellXfs") {
            while (xml.readNextStartElement()) {
                if (xml.name() == "xf") {
                    bool ok = false;
                    const auto value = xml.attributes().value("numFmtId");
                    const int id = value.isEmpty() ? 0 : value.toInt(&ok);
                    if (id < 0 || (!value.isEmpty() && !ok))
                        return {{}, false};
                    formats.append(id);
                }
                xml.skipCurrentElement();
            }
        }
    }
    for (const int id : formats) {
        if (custom.contains(id))
            result.cellFormats.append(custom.value(id));
        else if (id == 0)
            result.cellFormats.append("General");
        else if (id < 164)
            result.cellFormats.append(QStringLiteral("Built-in %1").arg(id));
        else
            return {{}, false};
    }
    result.valid = !xml.hasError() && !result.cellFormats.isEmpty();
    return result;
}

struct SheetContents {
    QMap<QString, QStringList> cells;
    bool valid = true;
    bool outsideLegacyBounds = false;
};

SheetContents readSheet(const QByteArray &bytes, const QStringList &strings, const QStringList &formats)
{
    static const QRegularExpression address(QStringLiteral("^([A-Z]+)([1-9][0-9]*)$"));
    SheetContents sheet;
    QXmlStreamReader xml(bytes);
    while (!xml.atEnd()) {
        xml.readNext();
        if (!xml.isStartElement() || xml.name() != "c")
            continue;
        const QString ref = xml.attributes().value("r").toString();
        QString type = xml.attributes().value("t").toString();
        const auto style = xml.attributes().value("s");
        bool styleOk = false;
        const int styleIndex = style.isEmpty() ? 0 : style.toInt(&styleOk);
        if (styleIndex < 0 || styleIndex >= formats.size() || (!style.isEmpty() && !styleOk)) {
            sheet.valid = false;
            return sheet;
        }
        QString data, formula;
        const auto parts = address.match(ref);
        int column = 0;
        for (const QChar ch : parts.captured(1).left(4))
            column = column * 26 + ch.unicode() - 'A' + 1;
        bool rowOk = false;
        const int row = parts.captured(2).toInt(&rowOk);
        if (!rowOk || column > 256 || row > 65536) {
            sheet.outsideLegacyBounds = true;
            return sheet;
        }
        while (!xml.atEnd()) {
            xml.readNext();
            if (xml.isEndElement() && xml.name() == "c")
                break;
            if (xml.isStartElement() && xml.name() == "f")
                formula = xml.readElementText();
            else if (xml.isStartElement() && (xml.name() == "v" || xml.name() == "t"))
                data += xml.readElementText();
        }
        if (type == "s") {
            bool ok = false;
            const int index = data.toInt(&ok);
            if (!ok || index < 0 || index >= strings.size()) {
                sheet.valid = false;
                return sheet;
            }
            data = strings.at(index);
            type = "text";
        } else if (type == "str" || type == "inlineStr") {
            type = "text";
        } else if (type.isEmpty()) {
            type = "n";
        }
        if (type == "n" && !data.isEmpty()) {
            bool ok = false;
            const double value = data.toDouble(&ok);
            if (ok)
                data = QString::number(value, 'g', 16);
        }
        if (!data.isEmpty() || !formula.isEmpty())
            sheet.cells.insert(ref, {type, data, formula, formats.at(styleIndex)});
    }
    sheet.valid = !xml.hasError();
    return sheet;
}

QStringList sheetNames(WorkbookPackage &package)
{
    QStringList names;
    QXmlStreamReader xml(package.member("xl/workbook.xml"));
    while (!xml.atEnd()) {
        if (xml.readNext() == QXmlStreamReader::StartElement && xml.name() == "sheet")
            names.append(xml.attributes().value("name").toString());
    }
    return xml.hasError() ? QStringList() : names;
}

QList<QByteArray> worksheets(const WorkbookPackage &package)
{
    static const QRegularExpression name(QStringLiteral("^xl/worksheets/sheet([1-9][0-9]*)\\.xml$"));
    QMap<int, QByteArray> found;
    for (auto item = package.entries.cbegin(); item != package.entries.cend(); ++item) {
        const auto match = name.match(QString::fromLatin1(item.key()));
        if (match.hasMatch())
            found.insert(match.captured(1).toInt(), item.key());
    }
    return found.values();
}

}

QString legacyWorkbookProblem(const QString &xlsx)
{
    WorkbookPackage package(xlsx);
    if (!package.usable)
        return QStringLiteral("The legacy workbook could not be checked.");
    for (auto item = package.entries.cbegin(); item != package.entries.cend(); ++item) {
        const auto &name = item.key();
        if (name.startsWith("xl/charts/") || name.startsWith("xl/drawings/") || name.startsWith("xl/pivot")
                || name.startsWith("xl/slicer") || name.startsWith("xl/tables/")
                || name.startsWith("xl/externalLinks/") || name.startsWith("xl/embeddings/")
                || name == "xl/vbaProject.bin")
            return QStringLiteral("This workbook contains objects, tables or links that need a modern format.");
    }
    const auto names = sheetNames(package);
    const auto sheets = worksheets(package);
    if (names.isEmpty() || sheets.size() != names.size())
        return QStringLiteral("The workbook's sheet structure could not be checked.");
    const auto strings = sharedStrings(package);
    const auto styles = numberFormats(package);
    if (!styles.valid)
        return QStringLiteral("The workbook's number formats could not be checked.");
    for (const auto &name : sheets) {
        const auto sheet = readSheet(package.member(name), strings, styles.cellFormats);
        if (sheet.outsideLegacyBounds)
            return QStringLiteral("A cell is outside the XLS limit of 65,536 rows and 256 columns.");
        if (!sheet.valid)
            return QStringLiteral("The workbook's cells could not be checked.");
    }
    return {};
}

bool equivalentLegacyWorkbooks(const QString &before, const QString &after)
{
    WorkbookPackage source(before), restored(after);
    if (!source.usable || !restored.usable || sheetNames(source) != sheetNames(restored))
        return false;
    const auto sourceNames = worksheets(source), restoredNames = worksheets(restored);
    if (sourceNames.isEmpty() || sourceNames.size() != restoredNames.size())
        return false;
    const auto sourceStrings = sharedStrings(source), restoredStrings = sharedStrings(restored);
    const auto sourceStyles = numberFormats(source), restoredStyles = numberFormats(restored);
    if (!sourceStyles.valid || !restoredStyles.valid)
        return false;
    for (int index = 0; index < sourceNames.size(); ++index) {
        const auto left = readSheet(source.member(sourceNames.at(index)), sourceStrings, sourceStyles.cellFormats);
        const auto right = readSheet(restored.member(restoredNames.at(index)), restoredStrings, restoredStyles.cellFormats);
        if (!left.valid || !right.valid || left.outsideLegacyBounds || right.outsideLegacyBounds || left.cells != right.cells)
            return false;
    }
    return true;
}
