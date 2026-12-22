#include "documentworker.h"
#include "sourcefile.h"
#include "formats.h"
#include "delimited.h"
#include "workbookcheck.h"

#include "Document.h"

#include <QCryptographicHash>
#include <QDir>
#include <QDebug>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QPdfWriter>
#include <QPainter>
#include <QPageLayout>
#include <QPageSize>
#include <QProcess>
#include <QSaveFile>
#include <QSet>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QTextDocument>
#include <QTimer>

#include <algorithm>
#include <cerrno>
#include <cmath>
#include <limits>
#include <fcntl.h>
#include <sys/syscall.h>
#include <unistd.h>

namespace {
const QString EngineDir = QStringLiteral(OFFICEFISH_ENGINE_DIR);
const QSet<QString> CommonEdits = {
    "find", "replace", "endFind", "setFontName", "setFontSize", "setBold", "setItalic",
    "setUnderline", "setStrikeout", "setTextColor", "setAlign", "setRtl"
};
const QSet<QString> WordEdits = {
    "setBaseline", "setHighlight", "setStyle", "setLineSpacing", "setList", "setCaps", "setSmallCaps",
    "setParagraphSpacing", "setFirstLineIndent", "setParagraphShading", "setParagraphOption",
    "setLetterSpacing", "changeLetterCase", "setLeftIndent", "setRightIndent",
    "clearFormatting", "indent", "insertTable", "tableAction", "insertBreak", "setTrackChanges",
    "reviewAction", "setReviewMode", "gotoOutline", "setPageSetup",
    "addFootnote", "addEndnote", "endNoteEditing", "addTableOfContents", "updateTableOfContents"
};
const QSet<QString> SheetEdits = {
    "setCellFill", "setNumberFormatType", "setBorders", "setWrap", "changeDecimals", "clearCells",
    "insertCells", "deleteCells", "autoFitColumns", "freezePanes", "fillSelection",
    "addSheet", "renameSheet", "deleteSheet", "selectCells", "setVerticalAlign", "setTextAngle",
    "setColumnWidth", "setRowHeight", "hideRows", "hideColumns"
};
const QSet<QString> WordCommentEdits = {"addComment", "editComment", "replyComment", "resolveComment", "deleteComment", "gotoComment"};

bool supportsWordComments(const QString &format)
{
    return format == "docx" || format == "odt" || format == "doc";
}

QByteArray fingerprint(const QString &path)
{
    QFile file(path);
    if (!file.open(QIODevice::ReadOnly))
        return {};
    QCryptographicHash hash(QCryptographicHash::Sha256);
    return hash.addData(&file) ? hash.result() : QByteArray();
}

QString javascript(const QString &method, const QVariantList &arguments = {})
{
    const QByteArray json = QJsonDocument(QJsonArray::fromVariantList(arguments)).toJson(QJsonDocument::Compact);
    QString args = QString::fromUtf8(json.mid(1, json.size() - 2));
    args.replace(QChar(0x2028), QStringLiteral("\\u2028"));
    args.replace(QChar(0x2029), QStringLiteral("\\u2029"));
    return QStringLiteral("try { eoEngine.%1(%2); '' } catch (e) { String(e) }").arg(method, args);
}

QString run(eo::Document &document, const QString &method, const QVariantList &arguments = {})
{
    const std::string message = document.Execute(javascript(method, arguments).toStdWString());
    return QString::fromUtf8(message.data(), int(message.size()));
}

QJsonDocument engineJson(eo::Document &document, const wchar_t *expression)
{
    const std::string json = document.Execute(expression);
    return QJsonDocument::fromJson(QByteArray(json.data(), int(json.size())));
}

bool supportedOutput(const QString &file, const QString &format)
{
    QFile output(file);
    if (!output.open(QIODevice::ReadOnly))
        return false;
    const QByteArray header = output.read(8);
    if (format == "pdf")
        return header.startsWith("%PDF-");
    if (format == "png")
        return header == QByteArray::fromHex("89504e470d0a1a0a");
    if (format == "csv" || format == "tsv" || format == "psv" || format == "txt" || format == "html")
        return true;
    if (format == "rtf")
        return header.startsWith("{\\rtf");
    const bool compound = header == QByteArray::fromHex("d0cf11e0a1b11ae1");
    return format == "xls" ? compound
        : ((format == "docx" || format == "xlsx" || format == "pptx") && compound)
            || header.startsWith(QByteArrayLiteral("PK\x03\x04"));
}

QString engineOpenError(int status)
{
    // x2t returns the low byte of its documented file-conversion result.
    switch (status) {
    case 82: return QStringLiteral("This document's format is not supported.");
    case 84: return QStringLiteral("The document could not be read. Check access to the file.");
    case 85:
    case 90: return QStringLiteral("This document uses unsupported access restrictions.");
    case 86: return QStringLiteral("The document is damaged. Try another copy.");
    case 88:
    case 89: return QStringLiteral("The document parser needs different import settings or a valid file.");
    case 93:
    case 94:
    case 96: return QStringLiteral("The document exceeds the converter's capacity for this format.");
    case 1: return QStringLiteral("The converter could not recognise this document. It may be damaged.");
    default: return QStringLiteral("Euro-Office could not parse the document.");
    }
}

QString writeError(const QFileDevice &file)
{
    if (file.error() == QFileDevice::ResourceError)
        return QStringLiteral("There is insufficient storage to write this file.");
    if (file.error() == QFileDevice::PermissionsError)
        return QStringLiteral("OfficeFish does not have permission to write here.");
    return QStringLiteral("Could not write the file. %1").arg(file.errorString());
}

bool writeBytes(const QString &path, const QByteArray &bytes, QString *error)
{
    QFile file(path);
    if (file.open(QIODevice::WriteOnly | QIODevice::Truncate)
            && file.write(bytes) == bytes.size() && file.flush())
        return true;
    *error = writeError(file);
    return false;
}

bool readBytes(const QString &path, QByteArray *bytes, QString *error)
{
    QFile input(path);
    if (!input.open(QIODevice::ReadOnly)) {
        *error = QStringLiteral("Cannot read this file. %1").arg(input.errorString());
        return false;
    }
    if (input.size() >= std::numeric_limits<int>::max()) {
        *error = QStringLiteral("This file exceeds Qt 5's text buffer capacity.");
        return false;
    }
    *bytes = input.readAll();
    if (input.error() == QFile::NoError && input.atEnd())
        return true;
    *error = QStringLiteral("Could not read the entire file. %1").arg(input.errorString());
    return false;
}

bool replaceOriginal(const QString &source, const QString &target, QByteArray &original, QString *message)
{
    QFile file(source);
    QSaveFile output(target);
    output.setDirectWriteFallback(false);
    if (!file.open(QIODevice::ReadOnly) || !output.open(QIODevice::WriteOnly)) {
        *message = !file.isOpen() ? file.errorString() : writeError(output);
        return false;
    }
    QCryptographicHash saved(QCryptographicHash::Sha256);
    while (!file.atEnd()) {
        const QByteArray bytes = file.read(128 * 1024);
        if (bytes.isEmpty() || output.write(bytes) != bytes.size()) {
            *message = output.error() == QFileDevice::NoError ? file.errorString() : writeError(output);
            return false;
        }
        saved.addData(bytes);
    }
    if (fingerprint(target) != original) {
        *message = QStringLiteral("The original changed on disk. Use Save a copy.");
        return false;
    }
    if (!output.commit()) {
        *message = writeError(output);
        return false;
    }
    // Track the bytes we wrote even if another process replaces the file just after commit.
    original = saved.result();
    return true;
}

// Stage copies on the destination filesystem so a newly created file is never overwritten.
bool writeNewFile(const QString &source, const QString &target, QString *message)
{
    const QFileInfo file(target);
    QTemporaryDir staging(file.dir().filePath(QStringLiteral(".officefish-XXXXXX")));
    const QString staged = QDir(staging.path()).filePath(QStringLiteral("document"));
    if (!staging.isValid()) {
        *message = QStringLiteral("Could not prepare this destination. %1").arg(staging.errorString());
        return false;
    }
    QFile input(source);
    if (!input.copy(staged)) {
        *message = writeError(input);
        return false;
    }
    const QByteArray from = QFile::encodeName(staged);
    const QByteArray to = QFile::encodeName(target);
#ifdef SYS_renameat2
    constexpr unsigned int NoReplace = 1; // Linux RENAME_NOREPLACE
    if (::syscall(SYS_renameat2, AT_FDCWD, from.constData(), AT_FDCWD, to.constData(), NoReplace) == 0)
        return true;
    const int error = errno;
    if (error != ENOSYS && error != EINVAL && error != EOPNOTSUPP) {
        *message = error == EEXIST ? QStringLiteral("A file with that name already exists.")
                 : error == ENOSPC || error == EDQUOT ? QStringLiteral("There is insufficient storage to write this file.")
                 : error == EACCES || error == EROFS ? QStringLiteral("OfficeFish does not have permission to write here.")
                 : QStringLiteral("Could not move the copy into this folder.");
        return false;
    }
#endif
    if (::link(from.constData(), to.constData()) == 0)
        return true;
    *message = errno == EEXIST ? QStringLiteral("A file with that name already exists.")
                               : QStringLiteral("This folder could not safely create a new copy.");
    return false;
}

bool convertXls(const QString &xlsx, const QString &xls)
{
    QProcess converter;
    converter.setWorkingDirectory(EngineDir);
    converter.setStandardOutputFile(QProcess::nullDevice());
    converter.setStandardErrorFile(QProcess::nullDevice());
    converter.start(EngineDir + "/x2t", {xlsx, xls, EngineDir + "/bundled-fonts"});
    if (!converter.waitForStarted(5000))
        return false;
    if (!converter.waitForFinished(120000)) {
        converter.kill();
        converter.waitForFinished();
        return false;
    }
    return converter.exitStatus() == QProcess::NormalExit && converter.exitCode() == 0;
}

int cellIndex(const QVariantList &edges, double position)
{
    if (edges.size() < 2)
        return -1;
    const auto it = std::upper_bound(edges.cbegin(), edges.cend(), position,
                                    [](double pos, const QVariant &edge) { return pos < edge.toDouble(); });
    return qBound(0, int(it - edges.cbegin()) - 1, edges.size() - 2);
}

QString cellAddress(int column, int row)
{
    if (column < 0 || row < 0)
        return {};
    QString letters;
    for (int index = column + 1; index > 0; index = (index - 1) / 26)
        letters.prepend(QChar('A' + (index - 1) % 26));
    return letters + QString::number(row + 1);
}
}

struct DocumentWorker::Session {
    bool initialized = false;
    bool pendingWrite = false;
    std::unique_ptr<eo::Document> engine;
    std::unique_ptr<SourceFile> source;
    std::unique_ptr<DelimitedFile> delimited;
    std::unique_ptr<QTemporaryDir> workspace;
    QTimer *layoutTimer = nullptr;
    QString path;
    QString format;
    QString kind;
    QString formatId;
    QString saveFormat;
    QString sourceGrammarOverride;
    bool readOnly = false;
    bool protectedFile = false;
    bool mislabelled = false;
    QVariantList slides;
    QByteArray original;
    QVariantMap geometry;
    QVariantMap state;
    QVariantMap tools;
    QVariantList pageSizes;
    int page = 0;
};

DocumentWorker::DocumentWorker(QObject *parent) : QObject(parent), session_(new Session) {}
DocumentWorker::~DocumentWorker() = default;

void DocumentWorker::open(const QString &path, const QVariantMap &options, const QString &password)
{
    const QString canonical = QFileInfo(path).canonicalFilePath();
    if (!QFileInfo(canonical).isFile()) {
        fail(QStringLiteral("The selected file was moved, deleted or cannot be read."));
        return;
    }
    const QString suffix = QFileInfo(canonical).suffix().toLower();
    const auto named = formatForSuffix(suffix);
    const bool forceText = options.value("asText").toBool();
    QString error;
    auto detected = forceText ? (named.source() ? named : formatForSuffix("txt"))
                              : detectFormat(canonical, &error);
    if (!detected.valid()) {
        fail(error);
        return;
    }
    const QString format = detected.source() || detected.delimited() || (named.id == detected.id && !suffix.isEmpty())
        ? suffix : detected.id;
    const bool mislabelled = !forceText && !detected.source() && !detected.extensions.contains(suffix);
    const QString cache = QStandardPaths::writableLocation(QStandardPaths::CacheLocation);
    if (cache.isEmpty() || !QDir().mkpath(cache)) {
        fail(QStringLiteral("OfficeFish could not prepare its private workspace."));
        return;
    }
    auto workspace = std::make_unique<QTemporaryDir>(cache + "/document-XXXXXX");
    if (!workspace->isValid()) {
        fail(QStringLiteral("OfficeFish could not create a document workspace. %1").arg(workspace->errorString()));
        return;
    }

    auto source = detected.source() ? std::make_unique<SourceFile>() : nullptr;
    auto table = detected.delimited() ? std::make_unique<DelimitedFile>() : nullptr;
    QByteArray original;
    QString inputPath = canonical;
    eo::TextOptions textOptions;
    if (source || table) {
        QByteArray bytes;
        if (!readBytes(canonical, &bytes, &error)) {
            fail(error);
            return;
        }
        original = QCryptographicHash::hash(bytes, QCryptographicHash::Sha256);
        const QByteArray codec = options.value("encoding").toByteArray();
        if (source) {
            if (!source->load(bytes, codec)) {
                fail(QStringLiteral("Cannot decode this file as text. Choose its encoding in Open as text."));
                return;
            }
            source->analyse(detected.id, canonical);
        } else {
            TableRows rows;
            QChar delimiter = dialectCharacter(options, "delimiter");
            if (delimiter.isNull() && detected.id == "tsv")
                delimiter = '\t';
            if (delimiter.isNull() && detected.id == "psv")
                delimiter = '|';
            inputPath = QDir(workspace->path()).filePath("input.csv");
            if (!table->load(bytes, codec, delimiter, dialectCharacter(options, "decimal"), &rows, &error)
                    || !writeBytes(inputPath, table->engineCsv(rows), &error)) {
                fail(error);
                return;
            }
            textOptions.encoding = eo::TextFile::UTF8;
            textOptions.delimiter = eo::TextFile::COMMA;
        }
    } else {
        original = fingerprint(canonical);
        if (original.isEmpty()) {
            fail(QStringLiteral("OfficeFish could not read the complete document."));
            return;
        }
        if (mislabelled) {
            inputPath = QDir(workspace->path()).filePath("input." + detected.id);
            if (!QFile::copy(canonical, inputPath)) {
                fail(QStringLiteral("Could not prepare a copy of the mislabelled document."));
                return;
            }
        }
    }

    auto setSession = [&] {
        session_->workspace = std::move(workspace);
        session_->path = canonical;
        session_->format = format;
        session_->formatId = detected.id;
        session_->kind = detected.delimited() ? QStringLiteral("sheet") : detected.kind;
        session_->saveFormat = detected.source() || detected.delimited() ? suffix : detected.save;
        session_->readOnly = detected.kind == "slide" || (!password.isEmpty() && detected.kind == "pdf");
        session_->protectedFile = !password.isEmpty();
        session_->sourceGrammarOverride.clear();
        session_->mislabelled = mislabelled;
        session_->original = original;
        session_->page = 0;
        session_->pendingWrite = false;
        session_->geometry.clear();
        session_->tools.clear();
        session_->slides.clear();
        session_->pageSizes.clear();
    };

    if (source) {
        setSession();
        session_->source = std::move(source);
        refresh(true);
        emit operationFinished({}, false);
        return;
    }
    if (!session_->layoutTimer) {
        session_->layoutTimer = new QTimer(this);
        session_->layoutTimer->setSingleShot(true);
        session_->layoutTimer->setInterval(25);
        connect(session_->layoutTimer, &QTimer::timeout, this, [this] {
            if (session_->engine) {
                run(*session_->engine, QStringLiteral("tick"), {20});
                if (!refresh())
                    emit backgroundError(QStringLiteral("Euro-Office could not finish laying out the document."));
            }
        });
    }
    if (!session_->initialized) {
        if (!QFileInfo(EngineDir + "/fonts/font_selection.bin").isFile()
                || !eo::Document::Initialize(EngineDir.toStdWString())) {
            fail(QStringLiteral("The Euro-Office runtime could not start."));
            return;
        }
        session_->initialized = true;
    }

    session_->layoutTimer->stop();
    session_->engine.reset();
    session_->source.reset();
    session_->delimited.reset();
    session_->workspace.reset();
    auto engine = std::make_unique<eo::Document>();
    const int status = engine->Open(inputPath.toStdWString(), workspace->path().toStdWString(),
                                    password.toStdWString(), textOptions, L"en-GB");
    if (status != 0) {
        if (status == eo::Document::ERROR_PASSWORD) {
            emit operationFinished({}, true);
            emit passwordNeeded(path, !password.isEmpty());
        } else {
            qWarning("OfficeFish open failed for %s with engine result %d", qPrintable(detected.id), status);
            fail(QStringLiteral("%1 (engine code %2)").arg(engineOpenError(status)).arg(status));
        }
        return;
    }
    if (detected.kind == "pdf" && engine->Execute(L"eoEngine.kind") == "pdf") {
        QFile bridge(QStringLiteral(":/officefish/pdf-notes.js"));
        if (!bridge.open(QIODevice::ReadOnly)
                || engine->Execute((QString::fromUtf8(bridge.readAll())
                                     + QStringLiteral("\n'OfficeFish PDF tools ready';")).toStdWString())
                       != "OfficeFish PDF tools ready") {
            emit stateChanged({}, true);
            fail(QStringLiteral("OfficeFish could not load its PDF annotation tools."));
            return;
        }
        run(*engine, "setCommentUser", {"officefish", "OfficeFish"});
    }
    setSession();
    session_->engine = std::move(engine);
    session_->delimited = std::move(table);
    if (session_->kind == "slide")
        session_->slides = engineJson(*session_->engine, L"eoEngine.getSlides()").array().toVariantList();
    if (session_->kind == "pdf" && session_->engine->Execute(L"eoEngine.kind") != "pdf")
        session_->kind = "word"; // The engine exposes its editable PDF forms as word documents.
    if (!refresh(true)) {
        session_->engine.reset();
        session_->workspace.reset();
        fail(QStringLiteral("The document opened but its layout could not be read."));
        return;
    }
    QString message;
    if (mislabelled)
        message = QStringLiteral("Opened as %1. Use Export or Save a copy to keep the correct extension.").arg(detected.id.toUpper());
    else if (detected.id == "rtf")
        message = QStringLiteral("RTF keeps basic formatting. Export to DOCX or ODT for richer editing.");
    else if (session_->readOnly && detected.kind == "pdf")
        message = QStringLiteral("This protected PDF is open for reading.");
    emit operationFinished(message, false);
}

void DocumentWorker::close()
{
    if (session_->layoutTimer)
        session_->layoutTimer->stop();
    session_->engine.reset();
    session_->source.reset();
    session_->delimited.reset();
    session_->workspace.reset();
    session_->state.clear();
    session_->geometry.clear();
    session_->tools.clear();
    session_->slides.clear();
    session_->pageSizes.clear();
    session_->pendingWrite = false;
    emit stateChanged({}, true);
    emit operationFinished({}, false);
}

void DocumentWorker::shutdown()
{
    close();
    if (session_->initialized) {
        eo::Document::Dispose();
        session_->initialized = false;
    }
}

void DocumentWorker::fail(const QString &message)
{
    emit operationFinished(message, true);
}

bool DocumentWorker::refresh(bool redraw, bool followSelection)
{
    if (session_->source) {
        const QFileInfo file(session_->path);
        const auto &source = *session_->source;
        session_->state = {
            {"name", file.fileName()}, {"path", session_->path},
            {"sessionId", session_->workspace->path()},
            {"kind", "source"}, {"format", session_->format}, {"formatId", session_->formatId},
            {"saveFormat", session_->saveFormat}, {"encoding", QString::fromLatin1(source.encoding.name)},
            {"mimeType", formatForSuffix(session_->formatId).mimeTypes.value(0)},
            {"suggestedCopyName", file.completeBaseName() + "-edited" +
                (session_->saveFormat.isEmpty() ? QString() : "." + session_->saveFormat)},
            {"sourceText", source.text}, {"sourcePreview", source.preview}, {"sourceIssues", source.issues},
            {"sourceStructure", source.structure}, {"sourceGrammarOverride", session_->sourceGrammarOverride},
            {"sourceGrammar", session_->sourceGrammarOverride.isEmpty()
                ? sourceGrammar(session_->formatId, session_->path) : session_->sourceGrammarOverride},
            {"modified", source.modified()}
        };
        emit stateChanged(session_->state, redraw);
        return true;
    }
    eo::Document &engine = *session_->engine;
    const QVariantMap state = engineJson(engine, L"eoEngine.getState()").object().toVariantMap();
    if (state.isEmpty())
        return false;
    if (followSelection) {
        const QVariantList selection = state.value("selection").toList();
        const QVariantMap cursor = state.value("cursor").toMap();
        const QVariantMap target = selection.isEmpty() ? cursor : selection.first().toMap();
        session_->page = target.value("page", session_->page).toInt();
    }
    const int count = qMax(0, engine.GetPageCount());
    session_->page = qBound(0, session_->page, qMax(0, count - 1));
    if (session_->pageSizes.size() != count || state.value("layoutChanged").toBool()) {
        const auto metrics = engineJson(engine, LR"JS((function () {
            var result = [], count = eoEngine.getPageCount();
            for (var page = 0; page < count; ++page)
                result.push([eoEngine.getPageWidth(page), eoEngine.getPageHeight(page)]);
            return JSON.stringify(result);
        })())JS").array();
        QVariantList sizes;
        sizes.reserve(count);
        for (int index = 0; index < count; ++index) {
            const QJsonArray metric = metrics.at(index).toArray();
            if (metric.size() == 2) {
                sizes.append(QSizeF(metric.at(0).toDouble(), metric.at(1).toDouble()));
            } else {
                const eo::PageSize size = engine.GetPageSize(index);
                sizes.append(QSizeF(size.widthMm, size.heightMm));
            }
        }
        session_->pageSizes = sizes;
    }
    const QSizeF size = session_->pageSizes.value(session_->page).toSizeF();
    const QVariantMap sheet = state.value("sheet").toMap();
    if (sheet.contains("geometry"))
        session_->geometry = sheet.value("geometry").toMap();
    const QVariantList cols = session_->geometry.value("cols").toList();
    const QVariantList rows = session_->geometry.value("rows").toList();
    const int col = sheet.value("col", -1).toInt(), row = sheet.value("row", -1).toInt();
    const int firstCol = sheet.value("c1", col).toInt(), firstRow = sheet.value("r1", row).toInt();
    const int lastCol = sheet.value("c2", col).toInt(), lastRow = sheet.value("r2", row).toInt();
    QVariantMap selectedCell;
    if (firstCol >= 0 && firstCol <= lastCol && lastCol < cols.size() - 1
            && firstRow >= 0 && firstRow <= lastRow && lastRow < rows.size() - 1) {
        selectedCell = {
            {"x", cols.at(firstCol)}, {"y", rows.at(firstRow)},
            {"width", cols.at(lastCol + 1).toDouble() - cols.at(firstCol).toDouble()},
            {"height", rows.at(lastRow + 1).toDouble() - rows.at(firstRow).toDouble()}
        };
    }

    const QFileInfo file(session_->path);
    const QString saveFormat = session_->saveFormat;
    const QVariantMap buttons = state.value("interface").toMap();
    const QVariantMap pdf = state.value("pdf").toMap();
    const QVariantMap cellFormat = sheet.value("cellFormat").toMap();
    const QVariantList sheets = sheet.value("sheets").toList();
    const int activeSheet = sheet.value("active", -1).toInt();
    const QString sheetName = sheets.value(activeSheet).toMap().value("name").toString();
    QVariantMap formatting = state.value("format").toMap();
    if (session_->kind == "sheet") {
        formatting = {
            {"FontName", cellFormat.value("fontName")}, {"FontSize", cellFormat.value("fontSize")},
            {"Strikeout", cellFormat.value("strikeout")}, {"Color", cellFormat.value("color")},
            {"Highlight", cellFormat.value("fill")}, {"Wrap", cellFormat.value("wrap")}
        };
    }
    for (const QString &style : {QStringLiteral("Bold"), QStringLiteral("Italic"), QStringLiteral("Underline")})
        formatting.insert(style, buttons.value(style).toBool());
    session_->state = {
        {"name", file.fileName()}, {"path", session_->path},
        {"sessionId", session_->workspace->path()},
        {"kind", session_->kind}, {"format", session_->format}, {"formatId", session_->formatId},
        {"readOnly", session_->readOnly}, {"protectedFile", session_->protectedFile},
        {"copyRequired", session_->mislabelled || session_->formatId == "doc"},
        {"slides", session_->slides}, {"delimited", bool(session_->delimited)},
        {"suggestedCopyName", file.completeBaseName() + "-edited." + saveFormat},
        {"saveFormat", saveFormat}, {"mimeType", formatForSuffix(session_->formatId).mimeTypes.value(0)}, {"modified", session_->pendingWrite || state.value("modified").toBool()},
        {"page", session_->page}, {"pageCount", count}, {"pageSizes", session_->pageSizes},
        {"widthMm", size.width()}, {"heightMm", size.height()}, {"cursor", state.value("cursor")},
        {"selection", state.value("selection")}, {"selectedCell", selectedCell},
        {"column", col}, {"row", row}, {"columnEdges", cols}, {"rowEdges", rows},
        {"frozenColumn", sheet.value("frozenCol").toInt()}, {"frozenRow", sheet.value("frozenRow").toInt()},
        {"sheetName", sheetName}, {"cellText", sheet.value("text")},
        {"cellAddress", sheet.contains("col") && sheet.contains("row") ? cellAddress(col, row) : QString()},
        {"sheets", sheets}, {"activeSheet", activeSheet},
        {"pdfTextBox", pdf.value("textBox").toBool()},
        {"pdfTextSelected", pdf.value("textSelected").toBool()},
        {"pdfNoteId", pdf.value("annotation").toMap().value("id").toString()},
        {"notes", session_->kind == "pdf"
                      ? QVariant(engineJson(engine, L"eoEngine.getComments()").array().toVariantList())
                      : session_->tools.value("comments")},
        {"wordComments", supportsWordComments(session_->formatId)},
        {"formatting", formatting}, {"details", session_->tools},
        {"structure", state.value("structure")}, {"search", state.value("search")},
        {"canUndo", buttons.value("CanUndo").toBool()}, {"canRedo", buttons.value("CanRedo").toBool()}
    };
    redraw = redraw || state.value("layoutChanged").toBool()
        || !state.value("dirtyPages").toMap().isEmpty();
    emit stateChanged(session_->state, redraw);
    if (state.value("layoutPending").toBool() && !session_->layoutTimer->isActive())
        session_->layoutTimer->start();
    return state.value("error").toString().isEmpty();
}

void DocumentWorker::edit(const QString &command, const QVariantList &args)
{
    if (command == "synchronizeInput") {
        emit operationFinished({}, false);
        return;
    }
    if (session_->source && command == "sourceGrammar" && args.size() == 1) {
        const QString grammar = args.first().toString();
        if (!validSourceGrammar(grammar)) {
            fail(QStringLiteral("Choose an available syntax."));
            return;
        }
        session_->sourceGrammarOverride = grammar;
        session_->source->analyse(session_->formatId, session_->path, grammar);
        refresh();
        emit operationFinished({}, false);
        return;
    }
    if (session_->source && command == "sourceText" && args.size() == 1) {
        const QString text = args.first().toString();
        if (text.contains(QChar(0))) {
            fail(QStringLiteral("Source text cannot contain NUL characters."));
            return;
        }
        if (session_->source->text != text) {
            session_->source->text = text;
            session_->source->analyse(session_->formatId, session_->path, session_->sourceGrammarOverride);
            refresh();
        }
        emit operationFinished({}, false);
        return;
    }
    if (!session_->engine) {
        fail(QStringLiteral("Open a document first."));
        return;
    }
    eo::Document &engine = *session_->engine;
    int page = session_->page;
    if (session_->readOnly && command != "point" && command != "select") {
        fail(QStringLiteral("This document is open for viewing."));
        return;
    }
    QString error;
    bool redraw = false;
    if ((command == "point" || command == "select") && args.size() >= 3) {
        const double x = args.at(0).toDouble(), y = args.at(1).toDouble();
        if (session_->kind == "sheet") {
            const int col = cellIndex(session_->geometry.value("cols").toList(), x);
            const int row = cellIndex(session_->geometry.value("rows").toList(), y);
            if (col >= 0 && row >= 0)
                error = run(engine, "selectCells", {col, row, col, row});
        } else if (command == "select" && args.size() >= 4) {
            const int from = args.value(4, page).toInt();
            const int to = args.value(5, page).toInt();
            if (from >= 0 && to >= 0 && from < engine.GetPageCount() && to < engine.GetPageCount()) {
                session_->page = to;
                error = run(engine, "select", {from, x, y, to, args.at(2), args.at(3)});
            }
        } else {
            page = args.value(3, page).toInt();
            if (page < 0 || page >= engine.GetPageCount()) {
                emit operationFinished({}, false);
                return;
            }
            session_->page = page;
            const int count = args.at(2).toInt();
            error = run(engine, "mouse", {0, page, x, y, count, false, false});
            if (error.isEmpty())
                error = run(engine, "mouse", {2, page, x, y, count, false, false});
        }
    } else if (command == "typeText" && args.size() == 1
               && (session_->kind == "word" || session_->state.value("pdfTextBox").toBool())) {
        const QString textCommand = session_->kind == "pdf" ? "commitText" : "enterText";
        QString text = args.first().toString();
        text.replace(QStringLiteral("\r\n"), QStringLiteral("\n"));
        text.replace(QLatin1Char('\r'), QLatin1Char('\n'));
        const QStringList lines = text.split('\n');
        for (int i = 0; i < lines.size() && error.isEmpty(); ++i) {
            if (i > 0)
                error = run(engine, "keyDown", {13, false, false});
            if (error.isEmpty() && !lines.at(i).isEmpty())
                error = run(engine, textCommand, {lines.at(i)});
        }
        redraw = true;
    } else if (command == "inputKey" && args.size() == 3
               && (session_->kind == "word" || session_->state.value("pdfTextBox").toBool())) {
        error = run(engine, "keyDown", args);
        redraw = true;
    } else if (command == "cell" && args.size() == 4 && session_->kind == "sheet") {
        const int col = args.at(1).toInt(), row = args.at(2).toInt();
        const int shown = session_->state.value("activeSheet", -1).toInt();
        const int owner = args.at(3).toInt();
        if (owner >= 0 && owner != shown)
            error = run(engine, "setActiveSheet", {owner});
        if (error.isEmpty())
            error = run(engine, "selectCells", {col, row, col, row});
        if (error.isEmpty())
            error = run(engine, "setCellText", {args.first()});
        if (owner >= 0 && shown >= 0 && shown != owner) {
            const QString restore = run(engine, "setActiveSheet", {shown});
            if (error.isEmpty() && !restore.isEmpty())
                emit backgroundError(QStringLiteral("The value was entered but the previous sheet could not be restored."));
        }
        redraw = true;
    } else if (command == "sheet" && args.size() == 1 && session_->kind == "sheet") {
        error = run(engine, "setActiveSheet", args);
        redraw = true;
    } else if (command == "noteSelection" && args.size() == 1 && session_->kind == "pdf") {
        error = run(engine, "officeFishAddNote", args);
        redraw = true;
    } else if (command == "notePoint" && args.size() == 4 && session_->kind == "pdf") {
        error = run(engine, "officeFishAddNote", {args.at(0), args.at(3), args.at(1), args.at(2)});
        redraw = true;
    } else if (command == "editNote" && args.size() == 2 && session_->kind == "pdf") {
        error = run(engine, "officeFishEditNote", args);
        redraw = true;
    } else if (command == "deleteNote" && args.size() == 1 && session_->kind == "pdf") {
        error = run(engine, "officeFishDeleteNote", args);
        redraw = true;
    } else if (supportsWordComments(session_->formatId) && (command == "comments" || WordCommentEdits.contains(command))) {
        if (command != "comments") {
            run(engine, "setCommentUser", {"officefish", "OfficeFish"});
            error = run(engine, command, args);
            redraw = true;
        }
        session_->tools.insert("comments", engineJson(engine, L"eoEngine.getComments()").array().toVariantList());
    } else if (command == "pdfPage" && session_->kind == "pdf") {
        page = args.value(0, page).toInt();
        if (page < 0 || page >= engine.GetPageCount()) {
            fail(QStringLiteral("This PDF page is unavailable."));
            return;
        }
        const auto canEdit = L"String(eoEngine.canEditPage(" + std::to_wstring(page) + L"))";
        if (engine.Execute(canEdit) != "true") {
            fail(QStringLiteral("This PDF page cannot be converted for editing."));
            return;
        }
        session_->page = page;
        run(engine, "setCurrentPage", {page});
        error = run(engine, "editPage", {page});
        redraw = true;
    } else if (command == "highlight" && session_->kind == "pdf") {
        error = run(engine, "markup", {"highlight", "FFEB3B"});
        redraw = true;
    } else if (command == "backspace"
               && (session_->kind == "word" || session_->state.value("pdfTextBox").toBool())) {
        error = run(engine, "keyDown", {8, false, false});
        redraw = true;
    } else if (command == "formatDetails" && session_->kind != "pdf") {
        if (!session_->tools.contains("fonts"))
            session_->tools.insert("fonts", engineJson(engine, L"eoEngine.getFonts()").array().toVariantList());
        if (session_->kind == "word")
            session_->tools.insert("styles", engineJson(engine, L"eoEngine.getStyles()").array().toVariantList());
    } else if (command == "outline" && session_->kind == "word") {
        session_->tools.insert("outline", engineJson(engine, L"eoEngine.getOutline()").array().toVariantList());
    } else if (command == "statistics" && session_->kind == "word") {
        session_->tools.insert("statistics", engineJson(engine, L"eoEngine.getStatistics()").object().toVariantMap());
    } else if (command == "pageSetupDetails" && session_->kind == "word") {
        session_->tools.insert("pageSetup", engineJson(engine, L"eoEngine.getPageSetup()").object().toVariantMap());
    } else if (command == "functions" && session_->kind == "sheet") {
        if (!session_->tools.contains("functions"))
            session_->tools.insert("functions", engineJson(engine, L"eoEngine.getFunctions()").array().toVariantList());
    } else if (command == "mergeCheck" && session_->kind == "sheet" && !session_->delimited) {
        session_->tools.insert("mergeCheck", engineJson(engine, L"eoEngine.mergeCheck()").object().toVariantMap());
    } else if (command == "setMerge" && session_->kind == "sheet" && !session_->delimited && args.size() == 2) {
        const bool merge = args.at(0).toBool();
        if (merge) {
            const auto checked = engineJson(engine, L"eoEngine.mergeCheck()").object();
            if (!checked.value("valid").toBool()) {
                fail(QStringLiteral("Select one rectangular range of at least two cells."));
                return;
            }
            if (checked.value("losesData").toBool() && !args.at(1).toBool()) {
                fail(QStringLiteral("Merging this selection requires confirmation because it can remove data."));
                return;
            }
        }
        error = run(engine, "setMerge", {merge});
        redraw = true;
    } else if ((CommonEdits.contains(command) && session_->kind != "pdf")
               || (WordEdits.contains(command) && session_->kind == "word")
               || (SheetEdits.contains(command) && session_->kind == "sheet")) {
        if (session_->delimited && (command == "addSheet" || command == "deleteSheet" || command == "renameSheet")) {
            fail(QStringLiteral("Delimited files contain one table. Export to XLSX or ODS to manage sheets."));
            return;
        }
        error = run(engine, command, args);
        redraw = true;
    } else if (command == "undo" || command == "redo") {
        error = run(engine, command);
        redraw = true;
    } else {
        fail(QStringLiteral("This operation is unavailable for the open file."));
        return;
    }
    const bool stateOk = refresh(redraw, command == "find" || command == "replace" || command == "gotoOutline" || command == "gotoComment"
                                 || command == "typeText" || command == "inputKey");
    if (error.isEmpty() && stateOk)
        emit operationFinished({}, false);
    else
        fail(error.isEmpty() ? QStringLiteral("Euro-Office could not complete the edit.") : error);
}

void DocumentWorker::selectPage(int page)
{
    if (!session_->engine) {
        fail(QStringLiteral("Open a document first."));
        return;
    }
    session_->page = page;
    if (session_->kind == "pdf")
        run(*session_->engine, "setCurrentPage", {page});
    if (refresh(true))
        emit operationFinished({}, false);
    else
        fail(QStringLiteral("Euro-Office could not open this page."));
}

void DocumentWorker::thumbnail(const QString &session, int page)
{
    QImage image;
    if (session_->kind == "slide" && session_->engine && session_->workspace
            && session_->workspace->path() == session && page >= 0 && page < session_->engine->GetPageCount()) {
        const auto size = session_->engine->GetPageSize(page);
        const double longest = qMax(size.widthMm, size.heightMm);
        if (std::isfinite(longest) && longest > 0) {
            const double resolution = qBound(1.0, 256.0 * 25.4 / longest, 288.0);
            image = renderPage(page, int(resolution));
        }
    }
    emit thumbnailRendered(session, page, image);
}

void DocumentWorker::render(int token, int page, QSize size, QRect area)
{
    QImage image;
    if (session_->engine && page >= 0 && page < session_->engine->GetPageCount()
            && size.isValid() && area.isValid() && area.width() <= 2048 && area.height() <= 2048
            && QRect(QPoint(), size).contains(area)) {
        image = QImage(area.size(), QImage::Format_RGBA8888);
        if (!image.isNull()) {
            image.fill(Qt::white);
            if (!session_->engine->RenderTile(page, size.width(), size.height(), area.x(), area.y(),
                                               area.width(), area.height(), image.bits(), true))
                image = QImage();
        }
    }
    emit rendered(token, area, image);
}

void DocumentWorker::create(const QString &path, const QString &format, bool replace)
{
    const auto type = formatForSuffix(format);
    if (!type.create && format != "custom") {
        fail(QStringLiteral("This type cannot be created."));
        return;
    }
    const QFileInfo target(path);
    if (!target.isAbsolute() || !target.dir().exists() || target.isDir() || target.isSymLink()) {
        fail(QStringLiteral("Choose a writable folder and a regular filename."));
        return;
    }
    QByteArray bytes;
    if (format == "rtf") {
        bytes = "{\\rtf1\\ansi\\deff0{\\fonttbl{\\f0 Liberation Serif;}}\\paperw11907\\paperh16840\\pard\\fs24\\par}";
    } else if (format == "docx" || format == "odt" || format == "xlsx" || format == "ods") {
        QFile blank(":/officefish/templates/blank." + format);
        if (!blank.open(QIODevice::ReadOnly)) {
            fail(QStringLiteral("The template for this format is missing."));
            return;
        }
        bytes = blank.readAll();
    }
    QTemporaryDir staging;
    QString error;
    if (!staging.isValid()) {
        fail(QStringLiteral("Could not prepare the new file."));
        return;
    }
    const QString staged = QDir(staging.path()).filePath("blank");
    if (!writeBytes(staged, bytes, &error)) {
        fail(error);
        return;
    }
    const bool replacing = target.exists() && replace;
    QByteArray previous = replacing ? fingerprint(path) : QByteArray();
    if (replacing ? (previous.isEmpty() || !replaceOriginal(staged, path, previous, &error))
                  : !writeNewFile(staged, path, &error)) {
        fail(error.isEmpty() ? QStringLiteral("Cannot read the file selected for replacement.") : error);
        return;
    }
    emit operationFinished(QStringLiteral("Created %1").arg(target.fileName()), false);
    emit fileSaved(path);
}

QImage DocumentWorker::renderPage(int page, int dpi)
{
    if (!session_->engine || page < 0 || page >= session_->engine->GetPageCount())
        return {};
    const auto size = session_->engine->GetPageSize(page);
    const double factor = dpi / 25.4;
    if (!std::isfinite(size.widthMm) || !std::isfinite(size.heightMm) || size.widthMm <= 0 || size.heightMm <= 0
            || size.widthMm * factor > 4096 || size.heightMm * factor > 4096)
        return {};
    QImage image(qMax(1, qRound(size.widthMm * factor)), qMax(1, qRound(size.heightMm * factor)), QImage::Format_RGBA8888);
    if (image.isNull())
        return {};
    image.fill(Qt::white);
    if (!session_->engine->RenderTile(page, image.width(), image.height(), 0, 0,
                                    image.width(), image.height(), image.bits(), true))
        return {};
    return image;
}

bool DocumentWorker::buildOutput(const QString &path, const QString &format, int first, int last, QString *error, bool originalDialect)
{
    const QString unavailable = QStringLiteral("OfficeFish could not produce the requested %1 output.").arg(format.toUpper());
    bool ready = false;
    if (session_->source) {
        const auto &source = *session_->source;
        if (format == "pdf") {
            QTextDocument text;
            if (session_->formatId == "md")
                text.setHtml(source.preview);
            else {
                text.setDefaultFont(QFont(QStringLiteral("monospace"), 10));
                text.setPlainText(source.text);
            }
            QPdfWriter writer(path);
            writer.setPageSize(QPageSize(QPageSize::A4));
            text.print(&writer);
            ready = true;
        } else if ((format == "html" && session_->formatId == "md") || format == "txt") {
            const QString text = format == "html" ? QStringLiteral(
                "<!doctype html><html lang=\"en-GB\"><meta charset=\"utf-8\"><title>Markdown document</title><body>%1</body></html>")
                .arg(source.preview) : source.text;
            ready = writeBytes(path, text.toUtf8(), error);
        }
    } else if (session_->engine) {
        const bool changed = session_->state.value("modified").toBool();
        if (format == "png") {
            ready = renderPage(first, 144).save(path, "PNG");
        } else if (format == "pdf" && first >= 0) {
            // Selected pages are visual copies. Each page keeps its paper dimensions.
            QPdfWriter writer(path);
            writer.setResolution(144);
            QPainter painter;
            ready = true;
            for (int page = first; page <= last && ready; ++page) {
                const QImage image = renderPage(page, 144);
                const auto size = session_->engine->GetPageSize(page);
                ready = !image.isNull() && writer.setPageSize(QPageSize(QSizeF(size.widthMm, size.heightMm),
                    QPageSize::Millimeter, QString(), QPageSize::ExactMatch));
                if (!ready)
                    break;
                writer.setPageMargins(QMarginsF(), QPageLayout::Millimeter);
                ready = page == first ? painter.begin(&writer) : writer.newPage();
                if (ready)
                    painter.drawImage(painter.viewport(), image);
            }
            if (painter.isActive())
                ready = painter.end() && ready;
        } else if (format == "pdf" && session_->formatId == "pdf" && !changed) {
            ready = QFile::copy(session_->path, path);
        } else {
            const bool csv = format == "csv" || format == "tsv" || format == "psv";
            const QString intermediate = path + (format == "xls" ? ".xlsx" : ".csv");
            const QString enginePath = format == "xls" || csv ? intermediate : path;
            const QString engineFormat = format == "xls" ? "xlsx" : csv ? "csv" : format;
            const int result = session_->engine->Save(enginePath.toStdWString(), engineFormat.toStdWString());
            session_->pendingWrite = changed;
            ready = result == 0;
            if (!ready)
                *error = QStringLiteral("Euro-Office could not write %1 output (engine error %2).").arg(format.toUpper()).arg(result);
            if (ready && format == "xls") {
                const QString detail = legacyWorkbookProblem(intermediate);
                if (!detail.isEmpty()) {
                    *error = QStringLiteral("%1 Export as XLSX or ODS.").arg(detail);
                    return false;
                }
                const QString restored = path + ".reopened.xlsx";
                ready = convertXls(intermediate, path) && convertXls(path, restored)
                    && equivalentLegacyWorkbooks(intermediate, restored);
                if (!ready)
                    *error = QStringLiteral("The XLS copy could not preserve the checked cell data or number formats. Export as XLSX or ODS.");
            }
            if (ready && csv) {
                QByteArray bytes;
                QString text;
                TextEncoding encoding;
                TableRows rows;
                ready = readBytes(intermediate, &bytes, error) && encoding.decode(bytes, {}, &text)
                     && parseTable(text, ',', &rows, error);
                if (ready) {
                    const QChar delimiter = format == "tsv" ? '\t' : format == "psv" ? '|' : ',';
                    if (originalDialect) {
                        ready = session_->delimited->encode(rows, &bytes);
                        if (!ready)
                            *error = QStringLiteral("The selected text encoding cannot represent the edited cells. Export as UTF-8.");
                    } else {
                        bytes = tableText(rows, delimiter).toUtf8();
                    }
                    if (ready)
                        ready = writeBytes(path, bytes, error);
                }
            }
        }
    }
    if (!ready || !supportedOutput(path, format)) {
        if (error->isEmpty())
            *error = unavailable;
        return false;
    }
    return true;
}

void DocumentWorker::save(const QString &destination, bool copy)
{
    if ((!session_->engine && !session_->source) || session_->readOnly || session_->saveFormat.isEmpty()) {
        fail(QStringLiteral("Saving is unavailable for this document. Use Export to make a copy."));
        return;
    }
    const bool copyRequired = session_->mislabelled || session_->formatId == "doc";
    if (!copy && copyRequired) {
        fail(QStringLiteral("Save a copy with the correct file extension."));
        return;
    }
    const QString target = copy ? QFileInfo(session_->path).dir().filePath(destination) : session_->path;
    if ((copy && QFileInfo::exists(target)) || (!copy && fingerprint(target) != session_->original)) {
        fail(copy ? QStringLiteral("A file with that name already exists.")
                  : QStringLiteral("The original changed on disk. Use Save a copy."));
        return;
    }
    QTemporaryDir staging(QDir(session_->workspace->path()).filePath("save-XXXXXX"));
    if (!staging.isValid()) {
        fail(QStringLiteral("Could not prepare the save. %1").arg(staging.errorString()));
        return;
    }
    const QString output = QDir(staging.path()).filePath("output." + session_->saveFormat);
    const bool wasModified = session_->state.value("modified").toBool();
    QString error;
    QByteArray sourceBytes;
    if (session_->source) {
        if (!session_->source->bytes(&sourceBytes))
            error = QStringLiteral("The original encoding cannot represent this text. Export as UTF-8 TXT.");
        else
            writeBytes(output, sourceBytes, &error);
    } else if (session_->delimited && !wasModified) {
        if (!QFile::copy(session_->path, output))
            error = QStringLiteral("Could not copy the original table.");
    } else {
        const QString format = session_->delimited ? session_->formatId : session_->saveFormat;
        buildOutput(output, format, -1, -1, &error, bool(session_->delimited));
    }

    if (error.isEmpty()) {
        if (copy)
            writeNewFile(output, target, &error);
        else if (replaceOriginal(output, target, session_->original, &error) && session_->source) {
            session_->source->originalBytes = std::move(sourceBytes);
            session_->source->savedText = session_->source->text;
        }
    }

    // Engine export marks its buffer saved before the destination is committed.
    session_->pendingWrite = wasModified && (copy || !error.isEmpty());
    refresh();
    if (!error.isEmpty()) {
        fail(error);
    } else {
        emit operationFinished(copy ? QStringLiteral("Saved %1").arg(destination) : QStringLiteral("Saved"), false);
        emit fileSaved(target);
    }
}

void DocumentWorker::exportFile(const QString &path, const QString &format, int first, int last)
{
    if (!session_->workspace) {
        fail(QStringLiteral("Open a document before exporting."));
        return;
    }
    if ((format == "png" || first >= 0) && (!session_->engine || first < 0 || last < first
                                           || last >= session_->engine->GetPageCount())) {
        fail(QStringLiteral("Choose an available page or slide."));
        return;
    }
    QTemporaryDir staging(QDir(session_->workspace->path()).filePath("export-XXXXXX"));
    if (!staging.isValid()) {
        fail(QStringLiteral("Could not prepare the export. %1").arg(staging.errorString()));
        return;
    }
    const QString output = QDir(staging.path()).filePath("output." + format);
    QString error;
    buildOutput(output, format, first, last, &error);
    refresh();
    if (error.isEmpty())
        writeNewFile(output, path, &error);
    if (!error.isEmpty()) {
        fail(error);
        return;
    }
    emit operationFinished(QStringLiteral("Exported %1").arg(QFileInfo(path).fileName()), false);
    emit fileExported(path);
}

void DocumentWorker::renameDocument(const QString &name)
{
    const QString oldPath = session_->path;
    const QString target = QFileInfo(oldPath).dir().filePath(name);
    if (target == oldPath) {
        emit operationFinished({}, false);
        return;
    }
    if (fingerprint(oldPath) != session_->original) {
        fail(QStringLiteral("The original changed on disk. Use Save a copy."));
        return;
    }

    bool renamed = false;
#ifdef SYS_renameat2
    constexpr unsigned int NoReplace = 1;
    const QByteArray from = QFile::encodeName(oldPath);
    const QByteArray to = QFile::encodeName(target);
    renamed = ::syscall(SYS_renameat2, AT_FDCWD, from.constData(), AT_FDCWD, to.constData(), NoReplace) == 0;
    if (!renamed && (errno == ENOSYS || errno == EINVAL || errno == EOPNOTSUPP))
        renamed = QFile::rename(oldPath, target);
#else
    renamed = QFile::rename(oldPath, target);
#endif
    if (!renamed) {
        fail(QFileInfo::exists(target) ? QStringLiteral("A file with that name already exists.")
                                       : QStringLiteral("Could not rename the file in this folder."));
        return;
    }

    session_->path = target;
    emit fileRenamed(oldPath);
    session_->state.insert(QStringLiteral("name"), name);
    session_->state.insert(QStringLiteral("path"), target);
    session_->state.insert(QStringLiteral("suggestedCopyName"), QFileInfo(name).completeBaseName()
        + QStringLiteral("-edited.") + session_->state.value(QStringLiteral("saveFormat")).toString());
    emit stateChanged(session_->state, false);
    emit operationFinished(QStringLiteral("Renamed to %1").arg(name), false);
}

void DocumentWorker::preparePrint()
{
    if (session_->formatId == "pdf" && !session_->state.value("modified").toBool()) {
        emit operationFinished({}, false);
        emit printReady(session_->path);
        return;
    }

    const QString downloads = QStandardPaths::writableLocation(QStandardPaths::DownloadLocation);
    const QString directory = QDir(downloads).filePath(QStringLiteral("OfficeFish Print"));
    if (downloads.isEmpty() || !QDir().mkpath(directory)) {
        fail(QStringLiteral("Could not prepare a printable file in Downloads."));
        return;
    }
    QTemporaryDir job(QDir(directory).filePath(QStringLiteral("job-XXXXXX")));
    if (!job.isValid()) {
        fail(QStringLiteral("Could not prepare a print job."));
        return;
    }
    const QString output = QDir(job.path()).filePath(QFileInfo(session_->path).completeBaseName() + ".pdf");
    QString error;
    if (!buildOutput(output, "pdf", -1, -1, &error)) {
        refresh();
        fail(error);
        return;
    }
    refresh();
    job.setAutoRemove(false);
    emit operationFinished({}, false);
    emit printReady(output);
}
