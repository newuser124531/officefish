#include "delimited.h"
#include "formats.h"
#include "sourcefile.h"
#include "sourcesearch.h"
#include "configsyntax.h"
#include "workbookcheck.h"
#include "recovery.h"
#include "filepublish.h"
#include "slidehandout.h"
#include "documenttemplate.h"
#include "fixedtext.h"

#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QSet>
#include <QTemporaryDir>
#include <cstdlib>
#include <csignal>
#include <sys/resource.h>
#include <sys/wait.h>
#include <unistd.h>

namespace {
void require(bool condition, const QString &message)
{
    if (!condition)
        qFatal("%s", qPrintable(message));
}

void write(const QString &path, const QByteArray &bytes)
{
    QFile file(path);
    require(file.open(QIODevice::WriteOnly) && file.write(bytes) == bytes.size(), path);
}

QByteArray read(const QString &path)
{
    QFile file(path);
    require(file.open(QIODevice::ReadOnly), path);
    return file.readAll();
}

QByteArray flatOfficeFixture(const QString &format)
{
    const QByteArray family = format == "fods" ? "spreadsheet" : format == "fodp" ? "presentation" : "text";
    return "<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n"
           "<office:document xmlns:office=\"urn:oasis:names:tc:opendocument:xmlns:office:1.0\" "
           "office:mimetype=\"application/vnd.oasis.opendocument." + family + "\">"
           "<office:body><office:" + family + "/></office:body></office:document>\n";
}

QByteArray binaryWorkbookFixture()
{
    // Container with the two identifying members. Format detection checks
    // names, while the native converter validates the actual workbook records.
    return QByteArray::fromBase64(
        "UEsDBBQAAAAAAB2zl10AAAAAAAAAAAAAAAATAAAAW0NvbnRlbnRfVHlwZXNdLnhtbFBLAwQUAAAAAAAds5ddAA"
        "AAAAAAAAAAAAAADwAAAHhsL3dvcmtib29rLmJpblBLAQIUAxQAAAAAAB2zl10AAAAAAAAAAAAAAAATAAAAAAAA"
        "AAAAAACAAQAAAABbQ29udGVudF9UeXBlc10ueG1sUEsBAhQDFAAAAAAAHbOXXQAAAAAAAAAAAAAAAA8AAAAAAA"
        "AAAAAAAIABMQAAAHhsL3dvcmtib29rLmJpblBLBQYAAAAAAgACAH4AAABeAAAAAAA=");
}

void checkPublication(const QDir &work)
{
    const QString target = work.filePath("document.txt");
    const QString staged = work.filePath("output.txt");
    const QString copy = work.filePath("copy.txt");
    write(target, "original");
    write(staged, QByteArray(8192, 'a'));
    QByteArray original = fingerprint(target);
    QString error;

    require(!writeNewFile(staged, target, &error) && read(target) == "original", "Never overwrite a copy destination");
    require(writeNewFile(staged, copy, &error) && read(copy) == read(staged), "Publish a new copy");
    require(!replaceOriginal(staged, target, original, &error, [&] {
        write(target, "external update during save");
    }) && read(target) == "external update during save", "Stop before replacing externally written bytes");

    original = fingerprint(target);
    const QString elsewhere = work.filePath("elsewhere.txt");
    write(elsewhere, "another file");
    require(!replaceOriginal(staged, target, original, &error, [&] {
        require(QFile::remove(target) && QFile::link(elsewhere, target), "Redirect destination during save");
    }) && read(elsewhere) == "another file", "Reject a destination redirected during staging");
    require(QFile::remove(target), "Remove test destination link");
    write(target, "original");
    original = fingerprint(target);

    auto fault = [&](bool interrupted) {
        const pid_t child = ::fork();
        require(child >= 0, "Create isolated writer for publication fault");
        if (child == 0) {
            if (interrupted) {
                replaceOriginal(staged, target, original, &error, [] { ::_exit(17); });
                ::_exit(1);
            }
            const struct rlimit limit {1024, 1024};
            if (::setrlimit(RLIMIT_FSIZE, &limit) != 0 || std::signal(SIGXFSZ, SIG_IGN) == SIG_ERR)
                ::_exit(2);
            ::_exit(replaceOriginal(staged, target, original, &error) ? 3 : 17);
        }
        int status = 0;
        const pid_t waited = ::waitpid(child, &status, 0);
        require(waited == child && WIFEXITED(status) && WEXITSTATUS(status) == 17,
                QStringLiteral("Writer fault %1 produced status %2").arg(interrupted).arg(status));
        require(read(target) == "original" && fingerprint(target) == original, "Writer fault preserves original file");
    };
    fault(false);
    fault(true);
    require(replaceOriginal(staged, target, original, &error)
            && read(target) == read(staged) && fingerprint(target) == original, "Retry after failed write");
}

void checkRecovery(const QDir &work)
{
    const QString storage = work.filePath("recovery");
    const RecoveryStore store(storage);
    const QString original = work.filePath("original.txt");
    const QString staged = work.filePath("staged.txt");
    const QString id = RecoveryStore::newId();
    const RecoveryEntry draft{id, original, "txt", {}, QByteArray(32, 'f'),
                              {{"password", "private-test-value"}, {"sourceGrammar", "py"}}, {}};
    write(original, "on disk");
    write(staged, "first edit");
    require(store.save(draft, staged), "Commit recovery checkpoint");
    const auto first = store.entry(id);
    require(first.valid() && read(first.snapshot) == "first edit" && read(original) == "on disk", "Keep original bytes");
    require(store.entries().size() == 1 && first.options.value("sourceGrammar") == "py"
            && !read(QFileInfo(first.snapshot).dir().filePath("draft.json")).contains("private-test-value"),
            "Recovery list and safe import options");
    require(!(QFileInfo(first.snapshot).permissions() & (QFileDevice::ReadGroup | QFileDevice::ReadOther)),
            "Recovery snapshot is private");
    write(QFileInfo(first.snapshot).dir().filePath(RecoveryStore::newId() + ".txt"), "uncommitted edit");
    require(!store.save(draft, work.filePath("missing-source.txt")) && store.entry(id).snapshot == first.snapshot,
            "Failed checkpoints retain the last committed version");
    require(QFile::remove(original) && store.entry(id).valid(), "Recover after the original is removed");
    write(staged, "later edit");
    require(store.save(draft, staged) && read(store.entry(id).snapshot) == "later edit"
            && !QFileInfo::exists(first.snapshot), "Commit a new generation and retire the old one");
    const QString linked = QDir(storage).filePath(RecoveryStore::newId());
    require(QFile::link(work.absolutePath(), linked) && !store.entry(QFileInfo(linked).fileName()).valid()
            && !store.discard("../") && !store.discard(QFileInfo(linked).fileName()), "Reject redirected recovery paths");
    require(store.discard(id) && store.entries().isEmpty(), "Discard only the selected draft");
}

void checkSourceFeatures(const QDir &work)
{
    const QList<QPair<QString, QString>> automatic = {
        {"Makefile", "make"}, {"Dockerfile", "docker"}, {"CMakeLists.txt", "cmake"},
        {".gitignore", "ignore"}, {"無題", "txt"}, {"source.cpp", "c-like"}, {"update.patch", "patch"}
    };
    for (const auto &fixture : automatic) {
        const auto path = work.filePath(fixture.first);
        const QByteArray text = QString::fromUtf8("café\r\n•\n").toUtf8();
        write(path, text);
        QString error;
        const auto format = detectFormat(path, &error);
        require(format.source() && sourceGrammar(format.id, path, QString::fromUtf8(text)) == fixture.second, fixture.first);
    }
    require(sourceGrammar("txt", "task", "#!/usr/bin/env -S python3 -u\npass\n") == "py", "Python shebang");
    require(sourceGrammar("txt", "task", "#!/bin/bash\ntrue\n") == "shell", "Direct shell shebang");
    require(sourceGrammar("txt", "task", "#!/usr/bin/node\n") == "js", "JavaScript shebang");
    require(sourceGrammar("txt", "task", "#!/path/to/unknown\n") == "txt", "Unknown shebang stays editable");
    const auto binary = work.filePath("file-without-extension");
    write(binary, QByteArray::fromHex("2303016102"));
    QString error;
    require(!detectFormat(binary, &error).valid(), "Extensionless control bytes still reject binary files");

    SourceFile mixed;
    QByteArray bytes;
    require(mixed.load("first\r\nsecond\nthird\rlast\r\n"), "Mixed line endings load");
    mixed.text.replace("third", "new");
    require(mixed.bytes(&bytes) && bytes == "first\r\nsecond\nnew\rlast\r\n", "Preserve mixed line endings during an edit");
    mixed.text.insert(0, "heading\n");
    require(mixed.bytes(&bytes) && bytes == "heading\r\nfirst\r\nsecond\nnew\rlast\r\n",
            "Preserve original endings around an inserted line and a changed span");

    const QString text = QString::fromUtf8("Alpha α\nalpha β\nalphabet γ\n");
    const auto literal = findSource(text, {"ALPHA", false, true, false}, 1, true);
    require(literal.start == 8 && literal.end == 13, "Literal case and whole-word search");
    require(sourceBrackets("f([1])", 2, "py") == qMakePair(2, 4), "Match nested square brackets");
    require(sourceBrackets("f(\"bad )\", [1])", 1, "py") == qMakePair(1, 14), "Ignore brackets in quoted strings");
    require(sourceBrackets("([)]", 1, "js") == qMakePair(-1, -1), "Reject crossing bracket pairs");
    const auto backwards = findSource(text, {"alpha", false, true, false}, 8, false);
    require(backwards.start == 0, "Previous literal match");
    const auto regex = replaceSource(text, {QString::fromUtf8(R"((?m)^(?<word>alpha) (\p{L})$)"), false, false, true},
                                     "${word} [$2] $$", -1, -1, true);
    require(regex.error.isEmpty() && regex.count == 2 && regex.output == QString::fromUtf8("Alpha [α] $\nalpha [β] $\nalphabet γ\n")
            && regex.exampleAfter == QString::fromUtf8("Alpha [α] $"), "Capture-aware replace-all preview");
    const auto anchors = replaceSource("one\ntwo", {"^", true, false, true}, "> ", -1, -1, true);
    require(anchors.count == 2 && anchors.output == "> one\n> two", "Zero-width matches advance safely");
    const auto only = replaceSource("example example", {"example", true, false, true}, "new", 8, 15, false);
    require(only.count == 1 && only.output == "new", "Replace a selected match only");
    require(!findSource("one", {"[", true, false, true}, 0, true).error.isEmpty(), "Report malformed patterns");
    const auto expensive = replaceSource(QString(600, 'a') + "!", {"^(a+)+$", true, false, true},
                                         "x", -1, -1, true);
    require(expensive.count == 0 && expensive.output.isEmpty(), "No partial write on a regex work limit");
}
}

QByteArray sampleText(const QString &id, const QString &suffix)
{
    if (id == "py") return "value = 1\n";
    if (id == "js") return suffix == "jsx" ? "let value = <span />;\n" : "const value = 1;\n";
    if (id == "ts") return suffix == "tsx" ? "let value = <span />;\n" : "let value: number = 1;\n";
    if (id == "json") return suffix == "jsonc" ? "{ /* value */ \"a\": 1, }\n" : "{\"value\":1}\n";
    if (id == "yaml") return "value:\n  number: 1\n";
    if (id == "toml") return "[value]\nnumber = 1\n";
    if (id == "xml") return "<value number=\"1\" />\n";
    if (id == "html") return "<p>Example</p>\n";
    if (id == "css") return ".sample { color: red; }\n";
    if (id == "tex") return "\\section{Example}\n";
    if (id == "md") return "# Example\n";
    if (id == "ini") return "value=1\n";
    if (id == "tsv") return "Label\tNumber\nExample\t1\n";
    if (id == "psv") return "Label|Number\nExample|1\n";
    if (id == "csv") return "Label,Number\nExample,1\n";
    return "OfficeFish fixture\n";
}

int main(int argc, char **argv)
{
    QCoreApplication app(argc, argv);
    if (argc == 4 && QString::fromLocal8Bit(argv[1]) == "--legacy-round-trip") {
        require(equivalentLegacyWorkbooks(QString::fromLocal8Bit(argv[2]), QString::fromLocal8Bit(argv[3])),
                "XLS reconversion did not preserve the checked workbook cells.");
        return 0;
    }
    require(argc == 2, "Pass the checked source directory.");
    const QDir root(QString::fromLocal8Bit(argv[1]));
    QTemporaryDir directory;
    require(directory.isValid(), "Could not create fixture directory.");
    const QDir work(directory.path());
    checkPublication(work);
    checkRecovery(work);
    checkSourceFeatures(work);
    const QHash<QString, QString> binaryFixtures = {
        {"docx", "packaging/templates/blank.docx"}, {"odt", "packaging/templates/blank.odt"},
        {"xlsx", "packaging/templates/blank.xlsx"}, {"ods", "packaging/templates/blank.ods"},
        {"doc", "tests/fixtures/legacy.doc"}, {"xls", "tests/fixtures/legacy.xls"},
        {"pptx", "tests/fixtures/slide-deck.pptx"}, {"odp", "tests/fixtures/slide-deck.odp"},
        {"ppt", "tests/fixtures/slide-deck.ppt"},
        {"pdf", "tests/fixtures/protected.pdf"},
        {"xps", "tests/fixtures/format-sample.xps"}, {"djvu", "tests/fixtures/outline-sample.djvu"},
        {"docm", "tests/fixtures/format-sample.docm"}, {"dotx", "tests/fixtures/format-sample.dotx"},
        {"ott", "tests/fixtures/format-sample.ott"}, {"xlsm", "tests/fixtures/format-sample.xlsm"},
        {"xltx", "tests/fixtures/format-sample.xltx"}, {"ots", "tests/fixtures/format-sample.ots"},
        {"pptm", "tests/fixtures/format-sample.pptm"}, {"ppsx", "tests/fixtures/format-sample.ppsx"},
        {"otp", "tests/fixtures/format-sample.otp"}
    };
    QSet<QString> suffixes;
    int number = 0;
    for (const auto &format : fileFormats()) {
        for (const QString &suffix : format.extensions) {
            require(!suffixes.contains(suffix), QStringLiteral("Duplicate suffix %1").arg(suffix));
            suffixes.insert(suffix);
            const QString path = work.filePath(QStringLiteral("%1.%2").arg(++number, 3, 10, QChar('0')).arg(suffix.toUpper()));
            if (binaryFixtures.contains(format.id))
                write(path, read(root.filePath(binaryFixtures.value(format.id))));
            else if (format.id == "xlsb")
                write(path, binaryWorkbookFixture());
            else if (format.id == "fodt" || format.id == "fods" || format.id == "fodp")
                write(path, flatOfficeFixture(format.id));
            else if (format.id == "rtf")
                write(path, "{\\rtf1\\ansi Fixture}");
            else
                write(path, sampleText(format.id, suffix));

            require(formatForSuffix(suffix.toUpper()).id == format.id, path);
            QString error;
            require(detectFormat(path, &error).id == format.id, path + ": " + error);
            if (format.source()) {
                SourceFile source;
                const QByteArray original = read(path);
                QByteArray encoded;
                require(source.load(original) && source.bytes(&encoded) && encoded == original, path);
                source.analyse(format.id, path);
                require(source.issues.isEmpty(), path + QStringLiteral(": fixture has unexpected syntax errors."));
                source.text += '\n';
                require(source.bytes(&encoded) && encoded == original + '\n', path);
            } else if (format.delimited()) {
                DelimitedFile dialect;
                TableRows rows;
                const QChar separator = format.id == "tsv" ? '\t' : format.id == "psv" ? '|' : ',';
                QByteArray encoded;
                require(dialect.load(read(path), {}, separator, '.', &rows, &error) && rows.size() == 2, path);
                rows[1][1] = "2";
                require(dialect.encode(rows, &encoded) && encoded.contains(QByteArray(1, char(separator.unicode())) + "2"), path);
            }
            require(format.exports.contains("pdf"), path + QStringLiteral(": missing PDF capability."));
            if (format.create)
                require(!format.save.isEmpty() && !format.label.isEmpty(), path);
        }
    }

    const QString flat = work.filePath("mislabelled.fodt");
    QString flatError;
    write(flat, flatOfficeFixture("fods"));
    require(!detectFormat(flat, &flatError).valid() && flatError.contains("matching"),
            "A flat ODF suffix cannot stand in for the document family.");

    const QString binaryWorkbook = work.filePath("binary.xlsx");
    write(binaryWorkbook, binaryWorkbookFixture());
    require(detectFormat(binaryWorkbook, &flatError).id == "xlsb"
            && formatForSuffix("xlsb").requiresCopy(), "Detect binary workbooks and preserve the original.");

    const QString disguised = work.filePath("report.txt");
    write(disguised, read(root.filePath(binaryFixtures.value("docx"))));
    QString error;
    require(detectFormat(disguised, &error).id == "docx", "OOXML accepted under a misleading suffix.");
    write(disguised, QByteArrayLiteral("PK\x03\x04 broken"));
    require(!detectFormat(disguised, &error).valid(), "Broken archive rejected.");
    require(error.contains("damaged"), "A broken ZIP has a damage message.");
    const QByteArray emptyZip = QByteArrayLiteral("PK\x05\x06") + QByteArray(18, '\0');
    write(disguised, emptyZip);
    require(!detectFormat(disguised, &error).valid() && error.contains("not a supported"),
            "A valid ZIP without Office contents has an unsupported-format message.");
    for (const QString &format : {QStringLiteral("doc"), QStringLiteral("xls"), QStringLiteral("ppt")}) {
        const QString disguisedLegacy = work.filePath(format + ".xlsx");
        write(disguisedLegacy, read(root.filePath(binaryFixtures.value(format))));
        require(detectFormat(disguisedLegacy, &error).id == format, "A legacy Office class ID takes precedence over an XLSX suffix.");
    }
    write(disguised, QByteArray::fromHex("000001000002ff"));
    SourceFile plain;
    require(!plain.load(read(disguised)), "Binary text lookalike rejected.");
    const QString makefile = work.filePath("Makefile");
    write(makefile, "all:\n\t@true\n");
    require(detectFormat(makefile, &error).id == "txt", "An extensionless Makefile opens as source.");

    QHash<QString, QString> creationFamilies;
    for (const auto &option : creationFormats()) {
        const auto format = option.toMap();
        creationFamilies.insert(format.value("id").toString(), format.value("family").toString());
    }
    for (const QString &format : {QStringLiteral("docx"), QStringLiteral("md"), QStringLiteral("py"), QStringLiteral("custom")})
        require(creationFamilies.value(format) == "text", "Text formats appear under Text document.");
    for (const QString &format : {QStringLiteral("xlsx"), QStringLiteral("ods"), QStringLiteral("tsv"), QStringLiteral("psv")})
        require(creationFamilies.value(format) == "spreadsheet", "Grid formats appear under Spreadsheet.");

    const QByteArray encodedText = QByteArray::fromHex("fffe41000d000a00e900");
    QByteArray result;
    require(plain.load(encodedText) && plain.text == QString::fromUtf8("A\né"), "UTF-16 input");
    plain.text += "\nB";
    require(plain.bytes(&result) && result == QByteArray::fromHex("fffe41000d000a00e9000d000a004200"), "UTF-16 round trip");

    DelimitedFile dialect;
    TableRows rows;
    const QByteArray table = "Label|Number\r\n\"first|row\r\nwith \"\"quotes\"\"\"|1,25\r\n";
    require(dialect.load(table, {}, '|', ',', &rows, &error), error);
    require(rows.size() == 2 && rows.at(1).at(0) == "first|row\nwith \"quotes\"", "Multiline quoted table");
    require(dialect.engineCsv(rows).endsWith(",1.25\n"), "Decimal import");
    require(parseTable(QString::fromUtf8(dialect.engineCsv(rows)), ',', &rows, &error), error);
    require(dialect.encode(rows, &result) && result == table, "Delimiter, encoding and decimal round trip");
    require(!parseTable("\"missing", ',', &rows, &error), "Unterminated table quoted field");
    require(!parseTable("\"ok\"invalid", ',', &rows, &error), "Invalid characters after a quote");
    const QString tabular = work.filePath("table.psv");
    write(tabular, table);
    const auto preview = previewTable(tabular, QVariantMap{{"delimiter", QStringLiteral("|")}, {"decimal", QStringLiteral(",")}});
    require(preview.value("rows").toInt() == 2 && preview.value("columns").toInt() == 2
            && preview.value("delimiter").toString() == "|", "Correct preview for pipe-separated text");

    require(preview.value("preview").toList().value(1).toStringList().value(1) == "1.25", "Decimal conversion is visible in preview");
    const QByteArray longRecord = QByteArray("Label,Detail\r\nA,\"") + QByteArray(300000, 'x') + "\"\r\n";
    write(tabular, longRecord);
    const QVariantMap previewOptions{{"delimiter", QStringLiteral(",")}};
    const auto longPreview = previewTable(tabular, previewOptions);
    require(!longPreview.contains("error") && longPreview.value("rows").toInt() == 1
            && longPreview.value("sampled").toBool(), "Long quoted field remains importable from a bounded preview");
    require(dialect.load(longRecord, {}, ',', '.', &rows, &error) && rows.at(1).at(1).size() == 300000, "Full table is still validated");
    QByteArray utf16;
    TextEncoding bigEndian;
    bigEndian.name = "UTF-16BE";
    bigEndian.bom = QByteArray::fromHex("feff");
    require(bigEndian.encode(QString::fromUtf8(longRecord), &utf16), "Write UTF-16BE regression fixture");
    write(tabular, utf16);
    require(!previewTable(tabular, previewOptions).contains("error"), "Truncated UTF-16BE preview");
    write(tabular, "\"broken");
    require(previewTable(tabular, previewOptions).contains("error"), "Real unclosed quotes still fail import");
    const QString generic = work.filePath("data.unknown");
    write(generic, "<?xml version=\"1.0\"?><value/>");
    require(detectFormat(generic, &error).id == "xml", "XML source with an unknown suffix");
    require(legacyWorkbookProblem(root.filePath("tests/fixtures/p0-legacy-basic.xlsx")).isEmpty(),
            "Valid basic workbook passes the XLS compatibility check");
    require(legacyWorkbookProblem(root.filePath("tests/fixtures/p0-workbook.xlsx")).contains("modern"),
            "Charts must use a supported modern workbook format");
    require(legacyWorkbookProblem(root.filePath("tests/fixtures/p0-legacy-overflow.xlsx")).contains("65,536"),
            "XLS cell limit is checked before conversion");
    require(equivalentLegacyWorkbooks(root.filePath("tests/fixtures/p0-legacy-basic.xlsx"),
                                      root.filePath("tests/fixtures/p0-legacy-basic.xlsx")), "Workbook comparison");
    require(!equivalentLegacyWorkbooks(root.filePath("tests/fixtures/p0-legacy-basic.xlsx"),
                                       root.filePath("tests/fixtures/p0-workbook.xlsx")), "Different workbook comparison");
    require(!equivalentLegacyWorkbooks(root.filePath("tests/fixtures/legacy-date-formatted.xlsx"),
                                       root.filePath("tests/fixtures/legacy-date-as-number.xlsx")),
            "Losing a date format fails XLS fidelity even when the numeric cell value is unchanged.");

    SourceFile markdown;
    markdown.text = "# Example\n<script>alert(1)</script>\n\n![outside](https://example.org/a.png)\n";
    markdown.analyse("md", work.filePath("source.md"));
    require(!markdown.preview.contains("<script") && !markdown.preview.contains("example.org"), "Safe Markdown preview");
    SourceFile html;
    html.text = QStringLiteral("<!doctype html><head><TITLE>Hidden title</TITLE><style>@import url(remote);</style>"
        "<link href='remote.css'></head><h1 onclick='f()'>Caf\u00e9 &amp; &lt;text&gt;</h1>"
        "<!-- comment --><script>omitted()</SCRIPT><p style='background:url(file:///tmp/secret)'>Visible "
        "<b title='1 > 0'>content</b> <img src='file:///tmp/secret'><a href='remote'>link text</a></p>"
        "<table><tr><td colspan='100000'>Table cell</td></tr></table>");
    html.analyse("html");
    require(html.preview == QStringLiteral("<h1>Caf\u00e9 &amp; &lt;text&gt;</h1><p>Visible "
        "<b>content</b> [Image omitted]link text</p><table><tr><td>Table cell</td></tr></table>"),
        "Static HTML preview preserves basic markup and removes active or external content");
    html.text = "1 < 2 <p data-unclosed='> <img src=remote>";
    html.analyse("html");
    require(html.preview.startsWith("1 &lt; 2 ") && !html.preview.contains("<img"),
            "Malformed HTML is displayed as escaped text");

    QList<int> renderedSlides;
    const QString handout = work.filePath("handout.pdf");
    require(writeSlideHandout(handout, {0, 2, 3, 5, 7}, [&](int slide) {
        renderedSlides.append(slide);
        QImage image(160, 90, QImage::Format_RGB32);
        image.fill(Qt::blue);
        return image;
    }), "Export a five-slide handout");
    const QByteArray handoutPdf = read(handout);
    require(renderedSlides == QList<int>{0, 2, 3, 5, 7} && handoutPdf.startsWith("%PDF-")
            && handoutPdf.contains("/Count 2"), "Handout keeps slide order and starts a second sheet");
    require(!writeSlideHandout(handout, {0}, [](int) { return QImage(); }) && read(handout) == handoutPdf,
            "A render failure preserves the previous handout");

    const QStringList templateFormats = {"docx", "odt", "xlsx", "ods", "pptx", "odp"};
    for (const QString &format : templateFormats) {
        const QString original = work.filePath("template." + format);
        const QString copy = work.filePath("from-template." + format);
        const auto bytes = read(root.filePath("packaging/templates/blank." + format));
        write(original, bytes);
        require(QFile::setPermissions(original, QFileDevice::ReadOwner), "Use a read-only template");
        error.clear();
        require(createFromTemplate(original, copy, format, &error) && read(copy) == bytes
                && QFileInfo(copy).permission(QFileDevice::WriteOwner), "Make a writable copy of " + format);
        require(!createFromTemplate(original, copy, format, &error) && read(original) == bytes,
                "Refuse an existing copy destination for " + format);
    }
    error.clear();
    require(!createFromTemplate(work.filePath("template.docx"), work.filePath("fake.ods"), "ods", &error)
            && !QFile::exists(work.filePath("fake.ods")), "Refuse a template with a different format");

    FixedText pageText;
    pageText.text = QStringLiteral("Alpha alphabet\nALPHA");
    for (int index = 0; index < pageText.text.size(); ++index) {
        const QChar ch = pageText.text.at(index);
        pageText.boxes.append(ch.isSpace() ? QRectF() : QRectF(index < 15 ? index : index - 15, index < 15 ? 0 : 5, 1, 2));
    }
    require(pageText.matches("alpha", Qt::CaseInsensitive, true) == QVector<int>{0, 15}
            && pageText.matches("alpha", Qt::CaseInsensitive, false).size() == 3, "Search fixed-layout text by word");
    require(pageText.nearest(QPointF(1.5, 1)) == 1 && pageText.word(2) == qMakePair(0, 5),
            "Select a word by its page coordinates");
    require(pageText.quads(2, 0, pageText.text.size()).size() == 2, "Fixed-layout selection stays on its text lines");
    require(formatForSuffix("docm").requiresCopy() && formatForSuffix("ott").requiresCopy()
            && formatForSuffix("xltx").requiresCopy() && formatForSuffix("ppsx").requiresCopy(),
            "Macro, template and slideshow inputs retain their source files");
    SourceFile json;
    json.text = "{\"items\":[{\"label\":\"sample\"}]}";
    json.analyse("json");
    require(json.issues.isEmpty() && json.structure.size() == 3, "JSON structure");
    json.text = "null";
    json.analyse("json");
    require(json.issues.isEmpty(), "JSON scalar");
    const QList<QPair<QString, QString>> invalid = {
        {"js", "const value = ;"}, {"ts", "let value: = 3;"}, {"tsx", "const value = <div>{"},
        {"py", "def (:"}, {"yaml", "map: [1, 2"}, {"toml", "value = ["},
        {"jsonc", "{ /* unfinished"}, {"jsonc", "[,]"}, {"env", "MISSING_VALUE"}, {"ini", "[missing bracket"},
        {"ini", "bare_setting"}, {"xml", "<item>"}, {"xml", "<!DOCTYPE item>\n<item>"}
    };
    for (const auto &fixture : invalid) {
        SourceFile data;
        data.text = fixture.second;
        data.analyse("txt", "unknown.txt", fixture.first);
        require(!data.issues.isEmpty(), fixture.first + QStringLiteral(" diagnostics with manual grammar selection"));
    }
    const QString compact = QStringLiteral("{\"a\":9007199254740993,\"a\":2,\"b\":\"x y\"}");
    const QString formatted = indentJson(compact);
    require(formatted.count("\"a\"") == 2 && formatted.contains("9007199254740993")
            && formatted.contains("\"x y\"") && formatted.contains('\n'), "JSON indentation preserves literal values and repeated keys");
    qInfo("Checked %d extension routes, table dialects, text encodings and safe previews.", number);
}
