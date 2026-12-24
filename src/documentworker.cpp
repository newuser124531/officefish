#include "documentworker.h"
#include "openattempt.h"
#include "sourcefile.h"
#include "formats.h"
#include "delimited.h"
#include "workbookcheck.h"
#include "recovery.h"
#include "filepublish.h"
#include "slidehandout.h"
#include "documenttemplate.h"
#include "fixedtext.h"

#include "Document.h"
#include "DrawingDocument.h"

#include <QCoreApplication>
#include <QCryptographicHash>
#include <QDir>
#include <QDebug>
#include <QElapsedTimer>
#include <QFile>
#include <QFileInfo>
#include <QImageReader>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QPdfWriter>
#include <QPainter>
#include <QPageLayout>
#include <QPageSize>
#include <QRegularExpression>
#include <QSaveFile>
#include <QScopedValueRollback>
#include <QSet>
#include <QStandardPaths>
#include <QTemporaryDir>
#include <QTextDocument>
#include <QTimer>
#include <QUrl>
#include <QUuid>

#include <algorithm>
#include <cerrno>
#include <cmath>
#include <limits>
#include <fcntl.h>
#include <sys/syscall.h>
#include <unistd.h>

namespace {
const QString EngineDir = QStringLiteral(OFFICEFISH_ENGINE_DIR);
thread_local DocumentWorker *conversionWorker = nullptr;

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
    "addFootnote", "addEndnote", "endNoteEditing", "addTableOfContents", "updateTableOfContents",
    "setListPreset", "restartNumbering", "continueNumbering", "endHeaderFooter", "setHeaderFooterOption",
    "insertPageNumber", "insertPageCount", "convertNotes", "removeNotes", "gotoNote", "removeWordLink", "pasteFormatting", "setTableStyle"
};
const QSet<QString> SheetEdits = {
    "setCellFill", "setNumberFormatType", "setBorders", "setWrap", "changeDecimals", "clearCells",
    "insertCells", "deleteCells", "autoFitColumns", "autoFitRows", "freezePanes", "fillSelection",
    "addSheet", "renameSheet", "deleteSheet", "selectCells", "setVerticalAlign", "setTextAngle",
    "setColumnWidth", "setRowHeight", "hideRows", "hideColumns", "setCellStyle",
    "selectRows", "selectColumns", "selectSheet", "insertSheetSide", "fillByDrag"
};
const QSet<QString> DrawingEdits = {
    "setShapeFill", "setShapeOutline", "setShapeOpacity", "setShapeShadow", "setTextVert",
    "arrange", "group", "setChartStyle", "setChartLayout", "setChartAxis", "switchChartRowCol", "setChartPart"
};
const QSet<QString> CommentEdits = {"addComment", "editComment", "replyComment", "resolveComment", "deleteComment", "gotoComment"};
const QSet<QString> SlideEdits = {
    "addSlide", "duplicateSlide", "moveSlide", "hideSlide", "deleteSlide", "setLayout", "setNotes",
    "insertTextBox", "addSlideWithLayout", "setSlideSize", "setSlideBackground",
    "setFill", "setColorScheme", "setTheme", "setOfficeFishTransition", "insertTable"
};
const QSet<QString> TableEdits = {"insertTable", "tableAction", "setTableStyle"};
const QSet<QString> WorkbookDataEdits = {
    "officeFishSort", "officeFishAutoFilter", "officeFishFilterValue", "officeFishDataValidation",
    "officeFishDefineName", "officeFishRemoveName", "officeFishSelectName", "officeFishFormatTable",
    "officeFishRemoveDuplicates", "officeFishConditionalRule", "officeFishClearConditionalRules",
    "officeFishPivot", "officeFishRefreshPivot", "officeFishGroupAxis", "setGridlines", "setSheetPage"
};
const QSet<QString> SlideTextEdits = {"setBaseline", "setHighlight", "setLineSpacing", "setList",
    "setCaps", "setSmallCaps", "clearFormatting", "indent", "setParagraphSpacing"};

bool supportsComments(const QString &format)
{
    return format == "docx" || format == "odt" || format == "doc" || format == "xlsx" || format == "ods";
}

bool loadBridge(eo::Document &engine, const QString &fileName)
{
    QFile script(":/officefish/" + fileName);
    return script.open(QIODevice::ReadOnly)
        && engine.Execute((QString::fromUtf8(script.readAll()) + QStringLiteral("\n'OfficeFish ready';")).toStdWString()) == "OfficeFish ready";
}

bool passwordFormat(const QString &format)
{
    return format == "docx" || format == "xlsx" || format == "pptx";
}

bool encryptedOfficeFile(const QString &path)
{
    QFile file(path);
    return file.open(QIODevice::ReadOnly) && file.read(8) == QByteArray::fromHex("d0cf11e0a1b11ae1");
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

QString insertPicture(eo::Document &engine, const QImage &image, const QString &workspace,
                      const QVariantList &pdfPlacement = {}, const QSizeF &wordDrawing = {})
{
    const QString folder = QDir::cleanPath(QString::fromStdString(engine.Execute(L"eoEngine.getImagesDirectory()")));
    const QString root = QFileInfo(workspace).canonicalFilePath();
    if (root.isEmpty() || !folder.startsWith(root + '/') || !QDir().mkpath(folder))
        return QStringLiteral("The editor could not prepare a private image folder.");
    const QString canonical = QFileInfo(folder).canonicalFilePath();
    if (canonical != folder)
        return QStringLiteral("The editor could not prepare a private image folder.");
    const QString name = QStringLiteral("officefish-") + RecoveryStore::newId() + ".png";
    QSaveFile file(QDir(canonical).filePath(name));
    if (!file.open(QIODevice::WriteOnly) || !image.save(&file, "PNG") || !file.commit())
        return QStringLiteral("The picture could not be written to the document workspace.");
    if (!wordDrawing.isEmpty())
        return run(engine, "insertWordDrawing", {name, image.width(), image.height(),
                                                   wordDrawing.width(), wordDrawing.height()});
    return pdfPlacement.isEmpty()
        ? run(engine, "insertImage", {name, image.width(), image.height()})
        : run(engine, "placeImage", QVariantList{name, image.width(), image.height()} + pdfPlacement);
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
    if (format == "pdf" || format == "handout")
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

FixedText pageText(eo::DrawingDocument &document, int page)
{
    const auto content = document.GetPageText(page);
    FixedText result;
    result.text = QString::fromUtf16(reinterpret_cast<const ushort *>(content.text.data()), int(content.text.size()));
    result.boxes.reserve(result.text.size());
    for (int index = 0; index < result.text.size(); ++index) {
        const auto offset = size_t(index) * 4;
        QRectF box;
        if (offset + 3 < content.boxes.size()) {
            const auto *values = content.boxes.data() + offset;
            if (std::all_of(values, values + 4, [](float value) { return std::isfinite(value); }))
                box = QRectF(QPointF(values[0], values[1]), QPointF(values[2], values[3]));
        }
        result.boxes.append(box);
    }
    return result;
}
}

struct DocumentWorker::Session {
    bool initialized = false;
    bool pendingWrite = false;
    std::unique_ptr<eo::Document> engine;
    std::unique_ptr<eo::DrawingDocument> drawing;
    std::unique_ptr<SourceFile> source;
    std::unique_ptr<DelimitedFile> delimited;
    std::unique_ptr<QTemporaryDir> workspace;
    QTimer *layoutTimer = nullptr;
    QTimer *recoveryTimer = nullptr;
    QString recoveryId;
    QVariantMap recoveryOptions;
    bool recoveryPending = false;
    bool recoveryFailed = false;
    bool recoveryStored = false;
    bool recovered = false;
    QString path;
    QString worksheetClipboard;
    QString worksheetClipboardToken;
    QString selectionClipboard;
    QString selectionClipboardToken;
    QString format;
    QString kind;
    QString formatId;
    QString saveFormat;
    QString sourceGrammarOverride;
    bool readOnly = false;
    bool pdfCanEdit = false;
    QString pdfReaderPath;
    bool protectedFile = false;
    bool example = false;
    qint64 openMilliseconds = 0;
    bool mislabelled = false;
    QVariantList slides;
    QByteArray original;
    QVariantMap geometry;
    QVariantMap state;
    QVariantMap tools;
    QVariantList pageSizes;
    QVariantList drawingSelection;
    QString selectedDrawingText;
    QVariantList drawingQuery;
    QVector<QPair<int, int>> drawingMatches;
    int drawingMatch = -1;
    QVariantMap drawingSearch;
    int page = 0;
};

DocumentWorker::DocumentWorker(QObject *parent) : QObject(parent), session_(new Session) {}
DocumentWorker::~DocumentWorker() = default;

int DocumentWorker::convert(const QStringList &arguments, int timeout)
{
    return converter_.run(EngineDir + "/x2t", arguments, EngineDir, [this](unsigned int id) {
        if (announceConversion_)
            emit conversionChanged(id);
    }, timeout);
}

int DocumentWorker::convertTask(const wchar_t *path)
{
    return conversionWorker ? conversionWorker->convert({QString::fromWCharArray(path)}) : -1;
}

void DocumentWorker::open(const QString &path, const QVariantMap &options, const QString &password)
{
    const QScopedValueRollback<bool> foreground(announceConversion_, true);
    converter_.begin();
    QElapsedTimer opening;
    opening.start();
    const QString recoveryId = options.value("recoveryId").toString();
    const auto draft = RecoveryStore(RecoveryStore::directory()).entry(recoveryId);
    if (!recoveryId.isEmpty() && !draft.valid()) {
        fail(QStringLiteral("The recovery draft is missing or incomplete."));
        return;
    }
    const QString actual = draft.valid() ? draft.snapshot : QFileInfo(path).canonicalFilePath();
    const QString canonical = draft.valid() ? draft.original : actual;
    if (!QFileInfo(actual).isFile()) {
        fail(QStringLiteral("The selected file was moved, deleted or cannot be read."));
        return;
    }
    OpenAttempt attempt(QFileInfo(canonical).fileName());
    const auto importOptions = draft.valid() ? draft.options : options;
    const QString suffix = QFileInfo(canonical).suffix().toLower();
    const auto named = formatForSuffix(suffix);
    const bool forceText = importOptions.value("asText").toBool();
    QString error;
    auto detected = forceText ? (named.source() ? named : formatForSuffix("txt"))
                              : detectFormat(actual, &error);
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

    attempt.record(workspace->path());
    auto source = detected.source() ? std::make_unique<SourceFile>() : nullptr;
    auto table = detected.delimited() ? std::make_unique<DelimitedFile>() : nullptr;
    QByteArray original;
    QString inputPath = actual;
    eo::TextOptions textOptions;
    if (source || table) {
        QByteArray bytes;
        if (!readBytes(actual, &bytes, &error)) {
            fail(error);
            return;
        }
        original = QCryptographicHash::hash(bytes, QCryptographicHash::Sha256);
        const QByteArray codec = importOptions.value("encoding").toByteArray();
        if (source) {
            if (!source->load(bytes, codec)) {
                fail(QStringLiteral("Cannot decode this file as text. Choose its encoding in Open as text."));
                return;
            }
            source->analyse(detected.id, canonical, importOptions.value("sourceGrammar").toString());
        } else {
            TableRows rows;
            QChar delimiter = dialectCharacter(importOptions, "delimiter");
            if (delimiter.isNull() && detected.id == "tsv")
                delimiter = '\t';
            if (delimiter.isNull() && detected.id == "psv")
                delimiter = '|';
            inputPath = QDir(workspace->path()).filePath("input.csv");
            if (!table->load(bytes, codec, delimiter, dialectCharacter(importOptions, "decimal"), &rows, &error)
                    || !writeBytes(inputPath, table->engineCsv(rows), &error)) {
                fail(error);
                return;
            }
            textOptions.encoding = eo::TextFile::UTF8;
            textOptions.delimiter = eo::TextFile::COMMA;
        }
    } else {
        original = fingerprint(actual);
        if (original.isEmpty()) {
            fail(QStringLiteral("OfficeFish could not read the complete document."));
            return;
        }
        if (mislabelled && !draft.valid()) {
            inputPath = QDir(workspace->path()).filePath("input." + detected.id);
            if (!QFile::copy(canonical, inputPath)) {
                fail(QStringLiteral("Could not prepare a copy of the mislabelled document."));
                return;
            }
        }
    }

    const bool pdfViewer = detected.kind == "pdf" && !draft.valid();
    auto setSession = [&] {
        session_->workspace = std::move(workspace);
        session_->path = canonical;
        session_->format = format;
        session_->formatId = detected.id;
        session_->kind = detected.delimited() ? QStringLiteral("sheet")
            : detected.drawing() ? QStringLiteral("pdf") : detected.kind;
        session_->saveFormat = detected.source() || detected.delimited() || detected.drawing() ? suffix : detected.save;
        session_->pdfReaderPath.clear();
        session_->pdfCanEdit = pdfViewer && password.isEmpty() && !importOptions.value("readOnly").toBool();
        session_->readOnly = detected.drawing() || pdfViewer || importOptions.value("readOnly").toBool()
            || (!password.isEmpty() && detected.kind == "pdf");
        session_->protectedFile = !password.isEmpty();
        session_->example = importOptions.value("example").toBool();
        session_->openMilliseconds = opening.elapsed();
        session_->sourceGrammarOverride = importOptions.value("sourceGrammar").toString();
        session_->mislabelled = mislabelled || importOptions.value("recoveryEncodingChanged").toBool();
        session_->original = draft.valid() ? draft.originalDigest : original;
        session_->recoveryId = draft.valid() ? recoveryId : RecoveryStore::newId();
        session_->recoveryOptions = importOptions;
        session_->recoveryPending = false;
        session_->recoveryFailed = false;
        session_->recoveryStored = draft.valid();
        session_->recovered = draft.valid();
        session_->page = 0;
        session_->pendingWrite = draft.valid();
        session_->geometry.clear();
        session_->worksheetClipboard.clear();
        session_->worksheetClipboardToken.clear();
        session_->selectionClipboard.clear();
        session_->selectionClipboardToken.clear();
        session_->tools.clear();
        session_->slides.clear();
        session_->pageSizes.clear();
        session_->drawingSelection.clear();
        session_->selectedDrawingText.clear();
        session_->drawingQuery.clear();
        session_->drawingMatches.clear();
        session_->drawingMatch = -1;
        session_->drawingSearch.clear();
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
        conversionWorker = this;
        eo::Document::SetExternalConverter(convertTask);
        session_->initialized = true;
    }

    session_->layoutTimer->stop();
    session_->engine.reset();
    session_->drawing.reset();
    session_->source.reset();
    session_->delimited.reset();
    session_->workspace.reset();
    if (detected.drawing() || pdfViewer) {
        if (pdfViewer && inputPath == actual) {
            inputPath = QDir(workspace->path()).filePath("view.pdf");
            if (!QFile::copy(actual, inputPath) || fingerprint(inputPath) != original) {
                fail(QStringLiteral("The PDF changed while OfficeFish was opening it."));
                return;
            }
        }
        auto drawing = std::make_unique<eo::DrawingDocument>();
        const auto result = drawing->Open(inputPath.toStdWString(), password.toStdWString(), workspace->path().toStdWString());
        if (result == eo::DrawingDocument::NeedsPassword) {
            emit operationFinished({}, true);
            emit passwordNeeded(path, !password.isEmpty());
            return;
        }
        if (result != eo::DrawingDocument::Opened || drawing->GetPageCount() < 1) {
            fail(QStringLiteral("OfficeFish could not read this fixed-layout document."));
            return;
        }
        QVariantList sizes;
        const int count = drawing->GetPageCount();
        sizes.reserve(count);
        for (int index = 0; index < count; ++index) {
            const auto size = drawing->GetPageSize(index);
            if (!std::isfinite(size.widthMm) || !std::isfinite(size.heightMm) || size.widthMm <= 0 || size.heightMm <= 0) {
                fail(QStringLiteral("This document has an invalid page size."));
                return;
            }
            sizes.append(QSizeF(size.widthMm, size.heightMm));
        }
        setSession();
        session_->drawing = std::move(drawing);
        if (pdfViewer)
            session_->pdfReaderPath = inputPath;
        session_->pageSizes = std::move(sizes);
        refresh(true);
        emit operationFinished({}, false);
        return;
    }
    auto engine = std::make_unique<eo::Document>();
    const int status = engine->Open(inputPath.toStdWString(), workspace->path().toStdWString(),
                                    password.toStdWString(), textOptions, L"en-GB");
    if (converter_.cancelled()) {
        fail(QCoreApplication::translate("OfficeFish", "Conversion cancelled."));
        return;
    }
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
        if (!loadBridge(*engine, QStringLiteral("pdf-notes.js"))) {
            emit stateChanged({}, true);
            fail(QStringLiteral("OfficeFish could not load its PDF annotation tools."));
            return;
        }
        run(*engine, "setCommentUser", {"officefish", "OfficeFish"});
    } else if (detected.kind == "word" && !loadBridge(*engine, QStringLiteral("word-tools.js"))) {
        fail(QStringLiteral("OfficeFish could not load its text editing tools."));
        return;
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
    if (detected.requiresCopy())
        message = QStringLiteral("Save edits to a %1 copy. The source file will be preserved.").arg(detected.save.toUpper());
    else if (mislabelled)
        message = QStringLiteral("Opened as %1. Use Export or Save a copy to keep the correct extension.").arg(detected.id.toUpper());
    else if (detected.id == "rtf")
        message = QStringLiteral("RTF keeps basic formatting. Export to DOCX or ODT for richer editing.");
    else if (session_->readOnly && detected.kind == "pdf")
        message = QStringLiteral("This protected PDF is open for reading.");
    emit operationFinished(message, false);
}

void DocumentWorker::close(bool discard)
{
    if (session_->layoutTimer)
        session_->layoutTimer->stop();
    if (session_->recoveryTimer)
        session_->recoveryTimer->stop();
    if (discard || !session_->state.value("modified").toBool())
        clearRecovery();
    else
        checkpointRecovery();
    session_->recoveryId.clear();
    session_->recoveryPending = false;
    session_->engine.reset();
    session_->drawing.reset();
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
    close(false);
    if (session_->initialized) {
        eo::Document::SetExternalConverter(nullptr);
        conversionWorker = nullptr;
        eo::Document::Dispose();
        session_->initialized = false;
    }
}

void DocumentWorker::copyRecovery(const QString &id, const QString &target)
{
    const auto draft = RecoveryStore(RecoveryStore::directory()).entry(id);
    QString error;
    if (!draft.valid() || QFileInfo(target).suffix().toLower() != draft.format) {
        fail(QStringLiteral("The recovery draft or destination format is unavailable."));
        return;
    }
    if (!writeNewFile(draft.snapshot, target, &error)) {
        fail(error);
        return;
    }
    emit operationFinished(QStringLiteral("Saved a copy of the recovery draft."), false);
    emit fileSaved(target);
}

void DocumentWorker::fail(const QString &message)
{
    emit operationFinished(message, true);
}

void DocumentWorker::scheduleRecovery()
{
    if (!session_->workspace || session_->readOnly || session_->recoveryId.isEmpty())
        return;
    if (!session_->state.value("modified").toBool()) {
        if (session_->recoveryStored)
            clearRecovery();
        return;
    }
    session_->recoveryPending = true;
    if (!session_->recoveryTimer) {
        session_->recoveryTimer = new QTimer(this);
        session_->recoveryTimer->setSingleShot(true);
        session_->recoveryTimer->setInterval(1600);
        connect(session_->recoveryTimer, &QTimer::timeout, this, &DocumentWorker::checkpointRecovery);
    }
    if (!session_->recoveryTimer->isActive())
        session_->recoveryTimer->start();
}

void DocumentWorker::checkpointRecovery()
{
    if (!session_->recoveryPending || !session_->workspace || !session_->state.value("modified").toBool())
        return;
    QString format = session_->source ? session_->formatId : session_->delimited ? session_->formatId : session_->saveFormat;
    // Keep an editable copy even if the current workbook exceeds legacy XLS limits.
    if (format == "xls")
        format = "xlsx";
    const bool encryptedOutput = passwordFormat(format);
    if (session_->protectedFile && !encryptedOutput) {
        if (!session_->recoveryFailed)
            emit backgroundError(QStringLiteral("Recovery cannot keep this document's protection. Save your changes explicitly."));
        session_->recoveryFailed = true;
        return;
    }
    QTemporaryDir staging(QDir(session_->workspace->path()).filePath("recovery-XXXXXX"));
    if (!staging.isValid()) {
        if (!session_->recoveryFailed)
            emit backgroundError(QStringLiteral("Could not prepare an unsaved recovery draft."));
        session_->recoveryFailed = true;
        return;
    }

    const QString output = QDir(staging.path()).filePath(QStringLiteral("draft.") + format);
    QVariantMap options = session_->recoveryOptions;
    options.insert("sourceGrammar", session_->sourceGrammarOverride);
    QString error;
    bool written = false;
    if (session_->source) {
        QByteArray bytes;
        options.insert("asText", true);
        if (session_->source->bytes(&bytes)) {
            options.insert("encoding", QString::fromLatin1(session_->source->encoding.name));
        } else {
            bytes = session_->source->text.toUtf8();
            options.insert("encoding", QStringLiteral("UTF-8"));
            options.insert("recoveryEncodingChanged", true);
        }
        written = writeBytes(output, bytes, &error);
    } else if (session_->engine) {
        // The engine normally marks exports saved. A checkpoint leaves its undo and
        // dirty markers attached to the last explicit save instead.
        const auto hooked = session_->engine->Execute(L"eoEngine.officeFishAfterSave = eoEngine.afterSave; "
            L"eoEngine.afterSave = function () { eoEngine.officeFishAfterSave(false); }; 'ready';");
        if (hooked == "ready") {
            const bool wasPending = session_->pendingWrite;
            written = buildOutput(output, format, -1, -1, &error, bool(session_->delimited));
            session_->pendingWrite = wasPending;
            session_->engine->Execute(L"eoEngine.afterSave = eoEngine.officeFishAfterSave; delete eoEngine.officeFishAfterSave;");
        }
        if (written && session_->protectedFile) {
            QFile encrypted(output);
            written = encrypted.open(QIODevice::ReadOnly)
                && encrypted.read(8) == QByteArray::fromHex("d0cf11e0a1b11ae1");
        }
    }
    const RecoveryEntry draft{session_->recoveryId, session_->path, format, {}, session_->original, options, {}};
    if (!written || !RecoveryStore(RecoveryStore::directory()).save(draft, output)) {
        if (!session_->recoveryFailed)
            emit backgroundError(QStringLiteral("Could not update the recovery draft. Save your changes explicitly."));
        session_->recoveryFailed = true;
        return;
    }
    session_->recoveryPending = false;
    session_->recoveryFailed = false;
    session_->recoveryStored = true;
    emit recoveryChanged();
}

void DocumentWorker::clearRecovery()
{
    if (session_->recoveryTimer)
        session_->recoveryTimer->stop();
    session_->recoveryPending = false;
    if (session_->recoveryStored) {
        if (!RecoveryStore(RecoveryStore::directory()).discard(session_->recoveryId)) {
            emit backgroundError(QStringLiteral("Could not remove the saved recovery draft."));
            return;
        }
        session_->recoveryStored = false;
        emit recoveryChanged();
    }
}

bool DocumentWorker::refresh(bool redraw, bool followSelection)
{
    if (session_->drawing) {
        session_->state = {
            {"name", QFileInfo(session_->path).fileName()}, {"path", session_->path},
            {"sessionId", session_->workspace->path()}, {"kind", "pdf"}, {"fixedReader", true},
            {"format", session_->format}, {"formatId", session_->formatId}, {"readOnly", true}, {"example", session_->example},
            {"pdfCanEdit", session_->pdfCanEdit}, {"protectedFile", session_->protectedFile},
            {"copyRequired", session_->mislabelled},
            {"saveFormat", session_->saveFormat}, {"suggestedCopyName", QFileInfo(session_->path).completeBaseName()
                + "-copy." + session_->saveFormat},
            {"mimeType", formatForSuffix(session_->formatId).mimeTypes.value(0)},
            {"openMilliseconds", session_->openMilliseconds},
            {"page", session_->page}, {"pageCount", session_->pageSizes.size()}, {"pageSizes", session_->pageSizes},
            {"selection", session_->drawingSelection}, {"pdfTextSelected", !session_->drawingSelection.isEmpty()},
            {"search", session_->drawingSearch}, {"details", session_->tools}
        };
        emit stateChanged(session_->state, redraw);
        return true;
    }
    if (session_->source) {
        const QFileInfo file(session_->path);
        const auto &source = *session_->source;
        session_->state = {
            {"name", file.fileName()}, {"path", session_->path},
            {"sessionId", session_->workspace->path()},
            {"kind", "source"}, {"format", session_->format}, {"formatId", session_->formatId},
            {"saveFormat", session_->saveFormat}, {"encoding", QString::fromLatin1(source.encoding.name)},
            {"recovered", session_->recovered}, {"example", session_->example}, {"readOnly", session_->readOnly},
            {"openMilliseconds", session_->openMilliseconds},
            {"mimeType", formatForSuffix(session_->formatId).mimeTypes.value(0)},
            {"suggestedCopyName", file.completeBaseName() + "-edited" +
                (session_->saveFormat.isEmpty() ? QString() : "." + session_->saveFormat)},
            {"sourceText", source.text}, {"sourcePreview", source.preview}, {"sourceIssues", source.issues},
            {"sourceStructure", source.structure}, {"sourceGrammarOverride", session_->sourceGrammarOverride},
            {"sourceGrammar", session_->sourceGrammarOverride.isEmpty()
                ? sourceGrammar(session_->formatId, session_->path, source.text) : session_->sourceGrammarOverride},
            {"modified", source.modified() || session_->pendingWrite}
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
    QVariantMap inputContext;
    // Only expose a single collapsed caret. A selection may cross paragraphs.
    if (session_->kind == "word" && !session_->readOnly && state.value("selection").toList().isEmpty()
            && !state.value("cursor").toMap().isEmpty()) {
        inputContext = engineJson(engine, L"eoEngine.getTextContext()").object().toVariantMap();
        const int caret = inputContext.value("start").toInt();
        const QString paragraph = inputContext.value("text").toString();
        if (caret >= 0 && caret <= paragraph.size() && caret == inputContext.value("end").toInt()
                && !inputContext.value("id").toString().isEmpty()) {
            int origin = qMax(0, caret - 128);
            int end = qMin(paragraph.size(), caret + 128);
            if (origin > 0 && paragraph.at(origin).isLowSurrogate())
                --origin;
            if (end < paragraph.size() && paragraph.at(end).isLowSurrogate())
                ++end;
            inputContext.insert("origin", origin);
            inputContext.insert("text", paragraph.mid(origin, end - origin));
        } else {
            inputContext.clear();
        }
    }
    const QVariantMap sheet = state.value("sheet").toMap();
    if (sheet.contains("geometry"))
        session_->geometry = sheet.value("geometry").toMap();
    const QVariantList cols = session_->geometry.value("cols").toList();
    const QVariantList rows = session_->geometry.value("rows").toList();
    const int col = sheet.value("col", -1).toInt(), row = sheet.value("row", -1).toInt();
    const int firstCol = sheet.value("c1", col).toInt(), firstRow = sheet.value("r1", row).toInt();
    const int lastCol = sheet.value("c2", col).toInt(), lastRow = sheet.value("r2", row).toInt();
    QVariantMap selectedCell;
    if (firstCol >= 0 && firstCol <= lastCol && firstCol < cols.size() - 1
            && firstRow >= 0 && firstRow <= lastRow && firstRow < rows.size() - 1) {
        selectedCell = {
            {"x", cols.at(firstCol)}, {"y", rows.at(firstRow)},
            {"width", cols.at(qMin(lastCol + 1, cols.size() - 1)).toDouble() - cols.at(firstCol).toDouble()},
            {"height", rows.at(qMin(lastRow + 1, rows.size() - 1)).toDouble() - rows.at(firstRow).toDouble()}
        };
    }

    const QFileInfo file(session_->path);
    const QString saveFormat = session_->saveFormat;
    const QVariantMap buttons = state.value("interface").toMap();
    const QVariantMap pdf = state.value("pdf").toMap();
    if (session_->kind == "pdf" && !session_->readOnly && !session_->tools.contains("pdfFields")) {
        session_->tools.insert("pdfFields", engineJson(engine, L"eoEngine.pdfFields()").array().toVariantList());
    }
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
        {"readOnly", session_->readOnly}, {"protectedFile", session_->protectedFile}, {"example", session_->example},
        {"openMilliseconds", session_->openMilliseconds},
        {"passwordAvailable", !session_->readOnly && passwordFormat(session_->formatId)},
        {"recovered", session_->recovered},
        {"copyRequired", session_->mislabelled || formatForSuffix(session_->formatId).requiresCopy()},
        {"slides", session_->slides}, {"delimited", bool(session_->delimited)},
        {"suggestedCopyName", file.completeBaseName() + "-edited." + saveFormat},
        {"saveFormat", saveFormat}, {"mimeType", formatForSuffix(session_->formatId).mimeTypes.value(0)}, {"modified", session_->pendingWrite || state.value("modified").toBool()},
        {"page", session_->page}, {"pageCount", count}, {"pageSizes", session_->pageSizes},
        {"mobileView", state.value("mobileView").toBool()}, {"inputContext", inputContext},
        {"widthMm", size.width()}, {"heightMm", size.height()}, {"cursor", state.value("cursor")},
        {"selection", state.value("selection")}, {"selectedCell", selectedCell},
        {"column", col}, {"row", row}, {"columnEdges", cols}, {"rowEdges", rows},
        {"frozenColumn", sheet.value("frozenCol").toInt()}, {"frozenRow", sheet.value("frozenRow").toInt()},
        {"sheetName", sheetName}, {"cellText", sheet.value("text")},
        {"sheetRange", QVariantList{firstCol, firstRow, lastCol, lastRow}}, {"sheetWarning", sheet.value("warning")},
        {"cellAddress", sheet.contains("col") && sheet.contains("row") ? cellAddress(col, row) : QString()},
        {"sheets", sheets}, {"activeSheet", activeSheet},
        {"drawings", state.value("drawings")}, {"sheetObjects", sheet.value("objects")}, {"chart", state.value("chart")},
        {"pdfTextBox", pdf.value("textBox").toBool()},
        {"pdfTyping", pdf.value("typing").toBool()}, {"pdfLayoutField", pdf.value("layoutField").toBool()},
        {"pdfField", pdf.value("activeField")}, {"pdfChoice", pdf.value("field")},
        {"pdfDrawing", pdf.value("drawing")}, {"pdfObjectSelected", pdf.value("objectSelected").toBool()}, {"pdfAnnotation", pdf.value("annotation")},
        {"pdfTextSelected", pdf.value("textSelected").toBool()},
        {"pdfNoteId", pdf.value("annotation").toMap().value("id").toString()},
        {"notes", session_->kind == "pdf"
                      ? QVariant(engineJson(engine, L"eoEngine.getComments()").array().toVariantList())
                      : session_->tools.value("comments")},
        {"commentsAvailable", supportsComments(session_->formatId)},
        {"formatting", formatting}, {"details", session_->tools},
        {"structure", state.value("structure")}, {"search", state.value("search")}, {"link", state.value("link")},
        {"dirtyPreviewPages", QStringList(state.value("dirtyPages").toMap().keys())},
        {"canUndo", buttons.value("CanUndo").toBool()}, {"canRedo", buttons.value("CanRedo").toBool()}
    };
    redraw = redraw || state.value("layoutChanged").toBool()
        || !state.value("dirtyPages").toMap().isEmpty();
    emit stateChanged(session_->state, redraw);
    if (session_->kind == "pdf" || session_->kind == "word") {
        const auto place = state.value("navigate").toMap();
        const int index = place.value("page", -1).toInt();
        if (index >= 0 && index < count)
            emit viewNavigation(index, place.value("x").toDouble(), place.value("y").toDouble(), place.value("link").toBool());
    }
    const QString link = state.value("openUrl").toString();
    if (!link.isEmpty())
        emit externalLink(link);
    if (state.value("layoutPending").toBool() && !session_->layoutTimer->isActive())
        session_->layoutTimer->start();
    return state.value("error").toString().isEmpty();
}

void DocumentWorker::enablePdfEditing()
{
    if (!session_->drawing || !session_->pdfCanEdit) {
        fail(QStringLiteral("This PDF is open for reading."));
        return;
    }
    if (fingerprint(session_->path) != session_->original) {
        fail(QStringLiteral("The PDF changed on disk. Reopen it before editing."));
        return;
    }
    const QDir workspace(session_->workspace->path());
    const QString editorPath = workspace.filePath("editor");
    if (!workspace.mkpath(editorPath)) {
        fail(QStringLiteral("Could not prepare the PDF editor."));
        return;
    }
    const QScopedValueRollback<bool> foreground(announceConversion_, true);
    converter_.begin();
    // Both backends use the same core. Close the reader before opening the editor.
    session_->drawing.reset();
    auto editor = std::make_unique<eo::Document>();
    const int status = editor->Open(session_->pdfReaderPath.toStdWString(),
                                    editorPath.toStdWString(), L"", {}, L"en-GB");
    const bool pdf = status == 0 && editor->Execute(L"eoEngine.kind") == "pdf";
    const bool ready = status == 0 && !converter_.cancelled()
        && loadBridge(*editor, pdf ? QStringLiteral("pdf-notes.js") : QStringLiteral("word-tools.js"));
    if (!ready) {
        editor.reset();
        auto reader = std::make_unique<eo::DrawingDocument>();
        if (reader->Open(session_->pdfReaderPath.toStdWString(), L"", workspace.path().toStdWString())
                == eo::DrawingDocument::Opened) {
            session_->drawing = std::move(reader);
            refresh(true);
        } else {
            session_->workspace.reset();
            emit stateChanged({}, true);
        }
        fail(status == eo::Document::ERROR_PASSWORD
            ? QStringLiteral("This PDF is open for reading because the editor requires a password.")
            : QStringLiteral("OfficeFish could not start editing this PDF."));
        return;
    }
    if (pdf)
        run(*editor, "setCommentUser", {"officefish", "OfficeFish"});
    session_->engine = std::move(editor);
    session_->kind = pdf ? QStringLiteral("pdf") : QStringLiteral("word");
    session_->pdfCanEdit = false;
    session_->readOnly = false;
    session_->tools.clear();
    session_->pageSizes.clear();
    if (refresh(true))
        emit operationFinished({}, false);
    else
        fail(QStringLiteral("OfficeFish could not read the PDF editing layout."));
}

void DocumentWorker::edit(const QString &command, const QVariantList &args)
{
    if (command == "openPdfEditor") {
        enablePdfEditing();
        return;
    }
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
            scheduleRecovery();
        }
        emit operationFinished({}, false);
        return;
    }
    if (session_->drawing) {
        editDrawing(command, args);
        return;
    }
    if (!session_->engine) {
        fail(QStringLiteral("Open a document first."));
        return;
    }
    eo::Document &engine = *session_->engine;
    int page = session_->page;
    const bool readCommand = command == "point" || command == "select" || command == "copyText"
        || command == "find" || command == "outline" || command == "statistics" || command == "followLink" || command == "wordLinkAt"
        || command == "pdfFind" || command == "pdfOutline" || command == "pdfLinkAt" || command == "pdfFields"
        || command == "pdfSelectView" || command == "pdfAnnotations" || command == "endFind";
    if (session_->readOnly && !readCommand) {
        fail(QStringLiteral("This document is open for viewing."));
        return;
    }
    QString error;
    bool redraw = false;
    QVariantMap wordLinkTarget;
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
    } else if (command == "pasteDocumentText" && session_->kind == "word" && args.size() == 1) {
        QString text = args.first().toString();
        if (text.contains(QChar(0))) {
            fail(QStringLiteral("The clipboard contains characters that cannot be pasted as text."));
            return;
        }
        text.replace(QStringLiteral("\r\n"), QStringLiteral("\n"));
        text.replace(QLatin1Char('\r'), QLatin1Char('\n'));
        if (!text.isEmpty())
            error = run(engine, "pasteDocumentText", {text});
        redraw = true;
    } else if (command == "replaceWordInput" && session_->kind == "word" && args.size() == 4) {
        const QVariantMap previous = args.first().toMap();
        const auto current = engineJson(engine, L"eoEngine.getTextContext()").object().toVariantMap();
        const int origin = previous.value("origin").toInt();
        const int caret = previous.value("start", -1).toInt();
        const int start = args.at(1).toInt(), end = args.at(2).toInt();
        const QString context = previous.value("text").toString();
        const QString text = current.value("text").toString();
        if (current.isEmpty() || previous.value("id") != current.value("id")
                || caret != current.value("start").toInt() || caret != current.value("end").toInt()
                || origin < 0 || origin > text.size() || text.mid(origin, context.size()) != context
                || start < origin || end <= start || end - origin > context.size()
                || (start < text.size() && text.at(start).isLowSurrogate())
                || (end < text.size() && text.at(end).isLowSurrogate())) {
            fail(QStringLiteral("The typing position changed. Type the correction again."));
            return;
        }
        error = run(engine, "replaceText", {start, end, args.last()});
        redraw = true;
    } else if (command == "typeText" && args.size() == 1
               && (session_->kind == "word" || session_->kind == "slide" || session_->state.value("pdfTextBox").toBool()
                   || session_->state.value("pdfField").toMap().value("text").toBool())) {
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
               && (session_->kind == "word" || session_->kind == "slide" || session_->state.value("pdfTextBox").toBool()
                   || session_->state.value("pdfField").toMap().value("text").toBool())) {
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
    } else if (command == "resizeAxis" && args.size() == 3 && session_->kind == "sheet" && !session_->delimited) {
        const bool columns = args.first().toBool();
        const int index = args.at(1).toInt();
        const double millimetres = args.at(2).toDouble();
        if (index >= 0 && index < (columns ? 16384 : 1048576) && std::isfinite(millimetres) && millimetres > 0) {
            error = run(engine, command, args);
            redraw = true;
        } else {
            fail(QStringLiteral("Choose a valid size on the worksheet ruler."));
            return;
        }
    } else if (command == "sheet" && args.size() == 1 && session_->kind == "sheet") {
        error = run(engine, "setActiveSheet", args);
        redraw = true;
    } else if (command == "restoreSheet" && args.size() == 2 && session_->kind == "sheet") {
        const auto sheets = session_->state.value("sheets").toList();
        const int index = args.first().toInt();
        if (index >= 0 && index < sheets.size() && !sheets.at(index).toMap().value("hidden").toBool()) {
            if (index != session_->state.value("activeSheet").toInt())
                error = run(engine, "setActiveSheet", {index});
            const auto selection = args.last().toList();
            if (error.isEmpty() && selection.size() == 4) {
                const int c1 = selection.at(0).toInt(), r1 = selection.at(1).toInt();
                const int c2 = selection.at(2).toInt(), r2 = selection.at(3).toInt();
                if (c1 >= 0 && c1 <= c2 && c2 < 16384 && r1 >= 0 && r1 <= r2 && r2 < 1048576)
                    error = run(engine, "selectCells", {c1, r1, c2, r2});
            }
        }
        redraw = true;
    } else if ((command == "moveSheet" || command == "hideSheet" || command == "showSheet")
               && session_->kind == "sheet" && !session_->delimited) {
        const auto sheets = session_->state.value("sheets").toList();
        const int active = session_->state.value("activeSheet", -1).toInt();
        const int index = args.value(0, -1).toInt();
        const auto visible = std::count_if(sheets.cbegin(), sheets.cend(),
            [](const QVariant &sheet) { return !sheet.toMap().value("hidden").toBool(); });
        if (active < 0 || (command == "hideSheet" && visible < 2)
                || (command == "moveSheet" && (index < 0 || index > sheets.size() || index == active))
                || (command == "showSheet" && (index < 0 || index >= sheets.size()
                    || !sheets.at(index).toMap().value("hidden").toBool()))) {
            fail(QStringLiteral("Choose an available sheet action. At least one sheet must remain visible."));
            return;
        }
        error = run(engine, command, command == "hideSheet" ? QVariantList{} : QVariantList{index});
        redraw = true;
    } else if (command == "duplicateSheet" && session_->kind == "sheet" && !session_->delimited && args.size() == 1) {
        const QString name = args.first().toString().trimmed();
        const auto sheets = session_->state.value("sheets").toList();
        const bool duplicate = std::any_of(sheets.cbegin(), sheets.cend(), [&name](const QVariant &entry) {
            return entry.toMap().value("name").toString().compare(name, Qt::CaseInsensitive) == 0;
        });
        if (name.isEmpty() || name.size() > 31 || duplicate || name.contains(QRegularExpression(R"([\\/?*:\[\]])"))
                || name.startsWith('\'') || name.endsWith('\'')) {
            fail(QStringLiteral("Choose a valid and unused worksheet name."));
            return;
        }
        error = run(engine, command, {name});
        redraw = true;
    } else if (command == "setSheetTabColour" && session_->kind == "sheet" && !session_->delimited && args.size() == 1) {
        const QString colour = args.first().toString();
        if (colour.isEmpty() || (colour.size() == 6 && QColor('#' + colour).isValid()))
            error = run(engine, command, args);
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
    } else if (supportsComments(session_->formatId) && (command == "comments" || CommentEdits.contains(command))) {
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
    } else if (command == "pdfPageAction" && session_->kind == "pdf" && args.size() >= 2) {
        const int index = args.at(1).toInt();
        const QString action = args.first().toString();
        const int count = engine.GetPageCount();
        static const QSet<QString> pageActions = {"insert", "delete", "left", "right", "earlier", "later", "move"};
        if (!pageActions.contains(action) || args.size() != (action == "move" ? 3 : 2)
                || index < 0 || index >= count || (action == "delete" && count <= 1)) {
            fail(QStringLiteral("Choose a valid page and keep at least one page in the PDF."));
            return;
        }
        session_->page = index;
        if (action == "insert") {
            error = run(engine, "insertPage", {index + 1});
            if (error.isEmpty() && engine.GetPageCount() == count + 1)
                session_->page = index + 1;
            else if (error.isEmpty())
                error = QStringLiteral("The editor could not add a page here.");
        } else if (action == "delete") {
            error = run(engine, "deletePage", {index});
            if (error.isEmpty() && engine.GetPageCount() != count - 1)
                error = QStringLiteral("The editor could not delete this page.");
        } else if (action == "left" || action == "right") {
            error = run(engine, "rotatePage", {index, action == "left" ? 270 : 90});
        } else if (action == "earlier" || action == "later" || action == "move") {
            const int target = action == "move" ? args.at(2).toInt() : index + (action == "earlier" ? -1 : 1);
            if (target < 0 || target >= count || target == index) {
                fail(QStringLiteral("Choose a different position in the PDF."));
                return;
            }
            error = run(engine, "moveOfficeFishPdfPage", {index, target});
            if (error.isEmpty())
                session_->page = target;
        }
        session_->pageSizes.clear();
        if (error.isEmpty()) {
            session_->page = qBound(0, session_->page, qMax(0, engine.GetPageCount() - 1));
            session_->tools.insert("previewRevision", QUuid::createUuid().toString());
            session_->tools.remove("pdfAnnotations");
            error = run(engine, "setCurrentPage", {session_->page});
        }
        redraw = true;
    } else if (command == "pdfShape" && session_->kind == "pdf" && args.size() == 2) {
        static const QSet<QString> shapes = {"rect", "ellipse", "line", "rightArrow", "triangle"};
        const int index = args.last().toInt();
        if (!shapes.contains(args.first().toString()) || index < 0 || index >= engine.GetPageCount()) {
            fail(QStringLiteral("Choose a shape and an available PDF page."));
            return;
        }
        error = run(engine, "setCurrentPage", {index});
        if (error.isEmpty())
            error = run(engine, "insertShape", {args.first()});
        redraw = true;
    } else if (command == "highlight" && session_->kind == "pdf") {
        error = run(engine, "markup", {"highlight", "FFEB3B"});
        redraw = true;
    } else if (command == "selectOfficeFishObject" && (session_->kind == "word" || session_->kind == "slide")
               && args.size() == 3) {
        const int index = args.first().toInt();
        const QRectF bounds(QPointF(), session_->pageSizes.value(index).toSizeF());
        if (!bounds.contains(QPointF(args.at(1).toDouble(), args.at(2).toDouble()))) {
            fail(QStringLiteral("Choose a point inside the page."));
            return;
        }
        session_->page = index;
        error = run(engine, command, args);
        redraw = true;
    } else if ((command == "objectDrag" && args.size() == 8) || (command == "selectSheetObject" && args.size() == 5)) {
        const bool move = command == "objectDrag";
        const int index = args.first().toInt();
        const int destination = move ? args.at(5).toInt() : index;
        const auto from = QPointF(args.at(1).toDouble(), args.at(2).toDouble());
        const auto to = QPointF(args.at(3).toDouble(), args.at(4).toDouble());
        const auto handle = move ? args.at(6).toString() : QString();
        const bool sheet = session_->kind == "sheet";
        const bool slide = session_->kind == "slide";
        const bool word = session_->kind == "word";
        const bool keepRatio = move && args.at(7).toBool();
        const auto inBounds = [&](int pageIndex, const QPointF &point) {
            return QRectF(QPointF(0, 0), session_->pageSizes.value(pageIndex).toSizeF()).contains(point);
        };
        if (!inBounds(index, from) || !inBounds(destination, to) || (!move && !sheet)
                || (move && session_->state.value("drawings").toList().isEmpty())
                || (move && handle != "move" && handle != "resize" && handle != "rotate")
                || (index != destination && (!word || handle != "move"))) {
            fail(QStringLiteral("Select an object and drag it to an available position."));
            return;
        }
        if (move && handle != "rotate" && slide) {
            error = run(engine, "transformOfficeFishSlideObject", {index, from.x(), from.y(), to.x(), to.y(), handle, keepRatio});
        } else if (move && handle != "rotate" && word) {
            error = run(engine, "transformOfficeFishWordObject", {index, from.x(), from.y(), to.x(), to.y(), destination, handle, keepRatio});
        } else if (move && handle != "rotate" && sheet) {
            error = run(engine, "transformOfficeFishSheetObject", {from.x(), from.y(), to.x(), to.y(), handle, keepRatio});
        } else {
            auto sendMouse = [&](int type, int pageIndex, const QPointF &point) {
                const bool constrain = type != 0 && keepRatio;
                return sheet ? run(engine, "mouseDrawing", {type, point.x(), point.y(), 1, false, constrain})
                             : run(engine, "mouse", {type, pageIndex, point.x(), point.y(), 1, false, constrain});
            };
            error = sendMouse(0, index, from);
            if (error.isEmpty()) {
                const QString movement = move ? sendMouse(1, destination, to) : QString();
                const QString release = sendMouse(2, destination, to);
                error = movement.isEmpty() ? release : movement;
            }
        }
        if (error.isEmpty())
            session_->page = destination;
        redraw = true;
    } else if (command == "drawConnector" && (args.size() == 5 || args.size() == 6) && !session_->delimited) {
        const QString preset = args.value(5, "bentConnector3").toString();
        if (preset != "bentConnector3" && preset != "line") {
            fail(QStringLiteral("Choose a supported line style."));
            return;
        }
        const int index = args.first().toInt();
        const QRectF bounds(QPointF(), session_->pageSizes.value(index).toSizeF());
        const QPointF first(args.at(1).toDouble(), args.at(2).toDouble());
        const QPointF last(args.at(3).toDouble(), args.at(4).toDouble());
        if (!bounds.contains(first) || !bounds.contains(last) || first == last) {
            fail(QStringLiteral("Choose two different points inside the same page or sheet."));
            return;
        }
        if (session_->kind == "slide")
            error = run(engine, "gotoSlide", {index});
        if (error.isEmpty())
            error = run(engine, command, args);
        redraw = true;
    } else if (DrawingEdits.contains(command) && !session_->delimited) {
        const auto selected = session_->kind == "pdf" ? session_->state.value("pdfDrawing").toBool()
            : !session_->state.value("drawings").toList().isEmpty();
        if (!selected) {
            fail(QStringLiteral("Select a drawing object first."));
            return;
        }
        if (session_->kind == "pdf" && (command == "group" || command.startsWith("setChart") || command == "switchChartRowCol")) {
            fail(QStringLiteral("This object command is unavailable for PDFs."));
            return;
        }
        error = run(engine, command, args);
        redraw = true;
    } else if (command == "smartArtLayouts" && session_->kind != "pdf" && !session_->delimited) {
        QFile layouts(EngineDir + "/smartart-layouts.json");
        if (!layouts.open(QIODevice::ReadOnly)) {
            fail(QStringLiteral("The installed SmartArt catalogue is unavailable."));
            return;
        }
        session_->tools.insert("smartArt", QJsonDocument::fromJson(layouts.readAll()).array().toVariantList());
    } else if (command == "insertOfficeFishSmartArt" && session_->kind != "pdf" && !session_->delimited && args.size() == 1) {
        const auto layouts = session_->tools.value("smartArt").toList();
        const int index = args.first().toInt();
        if (index < 0 || index >= layouts.size()) {
            fail(QStringLiteral("Choose an installed SmartArt layout."));
            return;
        }
        const auto item = layouts.at(index).toMap();
        const QString type = item.value("type").toString();
        static const QRegularExpression enumName(QStringLiteral("^[A-Za-z0-9_]+$"));
        if (!enumName.match(type).hasMatch()) {
            fail(QStringLiteral("The SmartArt layout has an invalid type."));
            return;
        }
        bool valid = false;
        const int shape = QString::fromStdString(engine.Execute(
            (QStringLiteral("String(Asc.c_oAscSmartArtTypes.") + type + ")").toStdWString())).toInt(&valid);
        if (!valid) {
            fail(QStringLiteral("The editor does not support this SmartArt layout."));
            return;
        }
        error = run(engine, "insertSmartArt", {shape, item.value("name")});
        redraw = true;
    } else if ((command == "insertOfficeFishChart" || command == "changeOfficeFishChart")
               && session_->kind != "pdf" && !session_->delimited && args.size() == 1) {
        const QString type = args.first().toString();
        static const QRegularExpression enumName(QStringLiteral("^[A-Za-z0-9_]+$"));
        if (enumName.match(type).hasMatch() && type != "unknown" && type != "comboCustom") {
            bool valid = false;
            const int chart = QString::fromStdString(engine.Execute(
                (QStringLiteral("String(Asc.c_oAscChartTypeSettings.") + type + ")").toStdWString())).toInt(&valid);
            if (valid)
                error = run(engine, command == "changeOfficeFishChart" ? "setChartType" : "insertChart", {chart});
            else
                error = QStringLiteral("This chart type is unavailable.");
        } else {
            error = QStringLiteral("Choose a supported chart type.");
        }
        redraw = true;
    } else if ((command == "insertShape" || command == "insertChartByName" || command == "changeChartByName"
                || command == "setChartTitles" || command == "setChartRange")
               && session_->kind != "pdf" && !session_->delimited) {
        if (session_->kind == "slide" && (command == "insertShape" || command == "insertChartByName")) {
            const int index = args.value(1, page).toInt();
            if (index >= 0 && index < engine.GetPageCount())
                error = run(engine, "gotoSlide", {index});
        }
        if (error.isEmpty())
            error = run(engine, command == "setChartRange" ? "setChartRangeChecked" : command, args);
        redraw = true;
    } else if (session_->kind == "pdf" && (command == "pdfSelectObject" || command == "pdfTransformObject")) {
        const bool transform = command == "pdfTransformObject";
        const int index = args.value(0, -1).toInt();
        const QRectF bounds(QPointF(), session_->pageSizes.value(index).toSizeF());
        const QPointF start(args.value(1).toDouble(), args.value(2).toDouble());
        if (args.size() != (transform ? 7 : 3) || bounds.isEmpty() || !bounds.contains(start)) {
            fail(QStringLiteral("Choose a point inside the PDF page."));
            return;
        }
        if (transform) {
            const QPointF end(args.at(3).toDouble(), args.at(4).toDouble());
            const QString handle = args.at(5).toString();
            if (!bounds.contains(end) || (handle != "move" && handle != "resize")) {
                fail(QStringLiteral("Drag the object's handle within its page."));
                return;
            }
        }
        error = run(engine, command, args);
        if (transform)
            session_->tools.remove("pdfFields");
        redraw = true;
    } else if (session_->kind == "pdf" && (command == "rotatePdfField" || command == "rotatePdfObject")
               && args.size() == 1 && (args.first() == 90 || args.first() == -90)) {
        error = run(engine, command, args);
        session_->tools.remove("pdfFields");
        redraw = true;
    } else if (command == "clearPdfObject" && session_->kind == "pdf" && args.isEmpty()) {
        error = run(engine, command);
        redraw = true;
    } else if (command == "placeSignature"
               && ((session_->kind == "pdf" && args.size() == 4) || (session_->kind == "word" && args.size() == 2))) {
        const int index = args.first().toInt();
        const auto size = session_->pageSizes.value(index).toSizeF();
        const bool pdf = session_->kind == "pdf";
        const double x = pdf ? args.at(1).toDouble() : 0, y = pdf ? args.at(2).toDouble() : 0;
        const QByteArray uri = args.last().toByteArray();
        const QByteArray prefix("data:image/png;base64,");
        QImage signature;
        if (uri.size() <= 2 * 1024 * 1024 && uri.startsWith(prefix))
            signature.loadFromData(QByteArray::fromBase64(uri.mid(prefix.size())), "PNG");
        if (signature.isNull() || size.isEmpty() || !(x >= 0 && x < size.width() && y >= 0 && y < size.height())) {
            fail(QStringLiteral("Draw a signature and choose a point inside the page."));
            return;
        }
        signature = signature.convertToFormat(QImage::Format_ARGB32);
        if (signature.isNull()) {
            fail(QStringLiteral("The signature image could not be prepared."));
            return;
        }
        int left = signature.width(), top = signature.height(), right = -1, bottom = -1;
        for (int row = 0; row < signature.height(); ++row) {
            const auto *pixels = reinterpret_cast<const QRgb *>(signature.constScanLine(row));
            for (int column = 0; column < signature.width(); ++column) {
                if (qAlpha(pixels[column])) {
                    left = qMin(left, column);
                    right = qMax(right, column);
                    top = qMin(top, row);
                    bottom = row;
                }
            }
        }
        if (right < left) {
            fail(QStringLiteral("Draw a signature before placing it."));
            return;
        }
        signature = signature.copy(QRect(QPoint(left, top), QPoint(right, bottom)));
        if (signature.isNull()) {
            fail(QStringLiteral("The signature image could not be prepared."));
            return;
        }
        const double aspect = double(signature.height()) / signature.width();
        const double width = std::min({55.0, size.width(), size.height() / aspect});
        const double height = width * aspect;
        if (pdf) {
            error = insertPicture(engine, signature, session_->workspace->path(),
                {index, std::min(x, size.width() - width), std::min(y, size.height() - height), width, height});
        } else {
            error = insertPicture(engine, signature, session_->workspace->path(), {}, QSizeF(width, height));
        }
        redraw = true;
    } else if (command == "insertPicture" && args.size() == 2
               && (session_->kind == "word" || session_->kind == "slide" || session_->kind == "pdf"
                   || (session_->kind == "sheet" && !session_->delimited))) {
        const QFileInfo file(args.first().toString());
        QImageReader reader(file.canonicalFilePath());
        reader.setAutoTransform(true);
        const QSize pixels = reader.size();
        if (!file.isFile() || !pixels.isValid() || qint64(pixels.width()) * pixels.height() > 64000000) {
            fail(QStringLiteral("Choose a supported local picture of up to 64 megapixels."));
            return;
        }
        const QImage picture = reader.read();
        if (picture.isNull()) {
            fail(QStringLiteral("The selected picture could not be decoded."));
            return;
        }
        const int index = args.last().toInt();
        if (session_->kind == "slide" && index >= 0 && index < engine.GetPageCount())
            error = run(engine, "gotoSlide", {index});
        QVariantList placement;
        if (session_->kind == "pdf") {
            const auto size = session_->pageSizes.value(index).toSizeF();
            if (size.isEmpty()) {
                fail(QStringLiteral("Choose an available PDF page."));
                return;
            }
            const double aspect = double(picture.height()) / picture.width();
            const double width = std::min({90.0, size.width() * 0.8, size.height() * 0.8 / aspect});
            const double height = width * aspect;
            placement = {index, (size.width() - width) / 2, (size.height() - height) / 2, width, height};
        }
        if (error.isEmpty())
            error = insertPicture(engine, picture, session_->workspace->path(), placement);
        redraw = true;
    } else if ((command == "copyText" || command == "cutText") && args.isEmpty()) {
        const auto text = engineJson(engine, L"eoEngine.copy()").object().value("text").toString();
        if (!text.isEmpty()) {
            emit clipboardText(text);
            if (command == "cutText" && !session_->state.value("selection").toList().isEmpty()) {
                error = run(engine, "keyDown", {46, false, false});
                redraw = true;
            }
        }
    } else if ((command == "deleteEditorSelection" || command == "copyEditorSelection"
                || command == "cutEditorSelection" || command == "copyWorksheet") && args.isEmpty()) {
        const bool pdf = session_->kind == "pdf";
        const bool pdfObject = pdf && session_->state.value("pdfObjectSelected").toBool();
        const bool selectedObject = pdfObject || (!pdf && !session_->state.value("drawings").toList().isEmpty());
        const bool cells = session_->kind == "sheet" && !selectedObject;
        const bool selectedText = !session_->state.value("selection").toList().isEmpty()
                               || (pdf && session_->state.value("pdfTextSelected").toBool());
        const bool editText = selectedText && (!pdf || session_->state.value("pdfTyping").toBool()
                        || session_->state.value("pdfField").toMap().value("text").toBool());
        const bool deleting = command == "deleteEditorSelection", cutting = command == "cutEditorSelection";
        if ((!selectedObject && !selectedText && !cells)
                || ((deleting || cutting) && !selectedObject && !editText && !cells)) {
            fail(QStringLiteral("Select text, cells or an editable object first."));
            return;
        }
        if (!deleting) {
            const auto copied = engineJson(engine, L"eoEngine.copy()").object();
            const QString text = copied.value("text").toString(), payload = copied.value("internal").toString();
            if (text.isEmpty() && payload.isEmpty()) {
                fail(QStringLiteral("The editor could not copy this selection."));
                return;
            }
            if (cells) {
                session_->worksheetClipboard = payload;
                session_->worksheetClipboardToken = payload.isEmpty() ? QString() : QUuid::createUuid().toString();
                emit worksheetCopied(text, session_->worksheetClipboardToken);
            } else {
                session_->selectionClipboard = payload;
                session_->selectionClipboardToken = payload.isEmpty() ? QString() : QUuid::createUuid().toString();
                emit selectionCopied(text, session_->selectionClipboardToken);
            }
        }
        if (deleting || cutting) {
            if (pdfObject) {
                error = run(engine, "deleteSelection");
                session_->tools.remove("pdfFields");
                session_->tools.remove("pdfAnnotations");
            } else if (cells) {
                error = run(engine, "clearCells");
            } else {
                error = run(engine, "keyDown", {46, false, false});
            }
            redraw = true;
        }
    } else if (command == "pasteEditorSelection" && args.size() == 2) {
        const QString token = args.at(1).toString();
        if (token.isEmpty() || token != session_->selectionClipboardToken || session_->selectionClipboard.isEmpty()) {
            fail(QStringLiteral("This object or formatted selection is from another editing session."));
            return;
        }
        error = run(engine, "paste", {args.first(), session_->selectionClipboard});
        redraw = true;
    } else if (command == "pasteWorksheet" && session_->kind == "sheet" && args.size() == 3) {
        const QString mode = args.at(0).toString();
        const QString token = args.at(2).toString();
        const bool internal = !token.isEmpty() && token == session_->worksheetClipboardToken && !session_->worksheetClipboard.isEmpty();
        QString text = args.at(1).toString();
        if ((mode == "transpose" || mode == "values") && !internal) {
            TableRows rows;
            if (!parseTable(text, '\t', &rows, &error)) {
                fail(QStringLiteral("The copied text could not be read as a tab-separated range."));
                return;
            }
            if (mode == "transpose") {
                int columns = 0;
                for (const auto &row : rows)
                    columns = qMax(columns, row.size());
                TableRows transposed(columns);
                for (const auto &row : rows)
                    for (int col = 0; col < columns; ++col)
                        transposed[col].append(row.value(col));
                rows = std::move(transposed);
            } else {
                for (auto &row : rows)
                    for (auto &cell : row)
                        if (cell.trimmed().startsWith('='))
                            cell.prepend('\'');
            }
            text = tableText(rows, '\t');
        }
        error = run(engine, command, {mode, text, internal ? session_->worksheetClipboard : QString()});
        redraw = true;
    } else if (command == "pdfLinkAt" && session_->kind == "pdf" && args.size() == 3) {
        const int index = args.first().toInt();
        if (index >= 0 && index < engine.GetPageCount())
            error = run(engine, command, args);
    } else if (command == "pdfSelectView" && session_->kind == "pdf" && args.size() == 7) {
        const int from = args.at(0).toInt(), to = args.at(3).toInt(), count = engine.GetPageCount();
        if (from >= 0 && from < count && to >= 0 && to < count)
            error = run(engine, command, args);
    } else if (command == "endFind" && session_->kind == "pdf") {
        error = run(engine, command);
    } else if (command == "pdfFind" && session_->kind == "pdf" && args.size() == 5) {
        const int index = args.first().toInt();
        if (index >= 0 && index < engine.GetPageCount()) {
            if (session_->tools.value("searchPage").toInt() != index || !session_->tools.contains("searchPage"))
                error = run(engine, "setCurrentPage", {index});
            session_->tools.insert("searchPage", index);
            if (error.isEmpty())
                error = run(engine, "find", args.mid(1));
            redraw = true;
        }
    } else if (command == "pdfOutline" && session_->kind == "pdf") {
        session_->tools.insert("pdfOutline", engineJson(engine, L"eoEngine.getFileOutline()").array().toVariantList());
    } else if (command == "pdfFields" && session_->kind == "pdf") {
        session_->tools.insert("pdfFields", engineJson(engine, L"eoEngine.pdfFields()").array().toVariantList());
    } else if (command == "pdfAnnotations" && session_->kind == "pdf") {
        session_->tools.insert("pdfAnnotations", engineJson(engine, L"eoEngine.pdfAnnotations()").array().toVariantList());
    } else if (command == "pdfAnnotationAction" && session_->kind == "pdf" && args.size() == 2
               && (args.last() == "select" || args.last() == "delete")) {
        error = run(engine, command, args);
        session_->tools.insert("pdfAnnotations", engineJson(engine, L"eoEngine.pdfAnnotations()").array().toVariantList());
        redraw = true;
    } else if (command == "pdfFreeText" && session_->kind == "pdf" && args.size() == 3) {
        const int index = args.first().toInt();
        const auto size = session_->pageSizes.value(index).toSizeF();
        const double x = args.at(1).toDouble(), y = args.at(2).toDouble();
        if (size.isEmpty() || !(x >= 0 && x < size.width() && y >= 0 && y < size.height())) {
            fail(QStringLiteral("Choose a point inside a PDF page."));
            return;
        }
        error = run(engine, "addFreeText", args);
        redraw = true;
    } else if (command == "pdfDeleteSelection" && session_->kind == "pdf") {
        error = run(engine, "deleteSelection");
        session_->tools.remove("pdfFields");
        session_->tools.remove("pdfAnnotations");
        redraw = true;
    } else if (command == "pdfFocusField" && session_->kind == "pdf" && args.size() == 1) {
        const QString direction = args.first().toString();
        if (direction == "next" || direction == "previous" || direction == "clear")
            error = run(engine, command, {direction});
        redraw = true;
    } else if (command == "pdfFieldOption" && session_->kind == "pdf" && args.size() == 2) {
        const auto choice = session_->state.value("pdfChoice").toMap();
        const int index = args.at(1).toInt();
        if (choice.value("id").toString() == args.first().toString() && index >= 0 && index < choice.value("options").toList().size())
            error = run(engine, "selectFieldOption", {index});
        redraw = true;
    } else if (command == "pdfMarkup" && session_->kind == "pdf" && args.size() == 2) {
        static const QSet<QString> kinds = {"highlight", "underline", "strikeout"};
        const QString kind = args.first().toString(), hex = args.last().toString();
        if (kinds.contains(kind) && hex.size() == 6 && QColor('#' + hex).isValid())
            error = run(engine, "markup", args);
        redraw = true;
    } else if (command == "pdfStroke" && session_->kind == "pdf" && args.size() == 5) {
        const int index = args.at(0).toInt();
        const auto points = args.at(1).toList();
        const auto size = session_->pageSizes.value(index).toSizeF();
        const QString hex = args.at(2).toString();
        const double width = args.at(3).toDouble();
        if (points.isEmpty() || points.size() > 4096 || size.isEmpty() || hex.size() != 6 || !QColor('#' + hex).isValid()
                || !std::isfinite(width) || width < 0.1 || width > 10) {
            fail(QStringLiteral("The stroke is outside the page or uses an invalid pen."));
            return;
        }
        if (args.at(4).toBool())
            error = run(engine, "startInkEraser");
        else
            error = run(engine, "startInk", {hex, width, 1});
        for (int i = 0; i <= points.size() && error.isEmpty(); ++i) {
            const auto point = points.at(qMin(i, points.size() - 1)).toMap();
            const double x = qBound(0.0, point.value("x").toDouble(), qMax(0.0, size.width() - 0.01));
            const double y = qBound(0.0, point.value("y").toDouble(), qMax(0.0, size.height() - 0.01));
            error = run(engine, "mouse", {i == 0 ? 0 : i == points.size() ? 2 : 1, index, x, y, 1, false, false});
        }
        const QString stop = run(engine, "stopInk");
        if (error.isEmpty())
            error = stop;
        redraw = true;
    } else if (command == "backspace"
               && (session_->kind == "word" || session_->state.value("pdfTextBox").toBool())) {
        error = run(engine, "keyDown", {8, false, false});
        redraw = true;
    } else if (command == "pdfTextStyle" && session_->kind == "pdf" && args.size() == 2
               && session_->state.value("pdfTextBox").toBool()) {
        static const QSet<QString> styles = {"setFontName", "setFontSize", "setBold", "setItalic", "setUnderline", "setTextColor"};
        const QString style = args.first().toString();
        if (!styles.contains(style)) {
            fail(QStringLiteral("Choose an available annotation style."));
            return;
        }
        error = run(engine, style, {args.last()});
        redraw = true;
    } else if (command == "reviewChanges" && session_->kind == "word") {
        session_->tools.insert("reviewChanges", engineJson(engine, L"eoEngine.reviewChanges()").array().toVariantList());
    } else if (command == "gotoReviewChange" && session_->kind == "word" && args.size() == 1) {
        error = run(engine, command, args);
        redraw = true;
    } else if (command == "formatDetails") {
        if (!session_->tools.contains("fonts"))
            session_->tools.insert("fonts", engineJson(engine, L"eoEngine.getFonts()").array().toVariantList());
        if (session_->kind == "word") {
            session_->tools.insert("styles", engineJson(engine, L"eoEngine.getStyles()").array().toVariantList());
            session_->tools.insert("documentFonts", engineJson(engine, L"eoEngine.getDocumentFonts()").array().toVariantList());
        }
        if (session_->kind == "word" || session_->kind == "slide" || session_->kind == "sheet") {
            const auto colours = engineJson(engine, L"eoEngine.getThemeColors()").object();
            session_->tools.insert("themeColours", colours.value("theme").toArray().toVariantList());
        }
    } else if (command == "outline" && session_->kind == "word") {
        session_->tools.insert("outline", engineJson(engine, L"eoEngine.getOutline()").array().toVariantList());
    } else if (command == "statistics" && session_->kind == "word") {
        session_->tools.insert("statistics", engineJson(engine, L"eoEngine.getStatistics()").object().toVariantMap());
    } else if (command == "wordWatermark" && session_->kind == "word") {
        session_->tools.insert("watermark", engineJson(engine, L"eoEngine.wordWatermark()").object().toVariantMap());
    } else if (command == "setWordWatermark" && session_->kind == "word" && args.size() == 1) {
        const QString text = args.first().toString().trimmed();
        if (text.contains(QChar(0)) || text.contains('\n') || text.contains('\r')) {
            fail(QStringLiteral("Enter a single line of watermark text."));
            return;
        }
        error = run(engine, command, {text});
        if (error.isEmpty())
            session_->tools.insert("watermark", engineJson(engine, L"eoEngine.wordWatermark()").object().toVariantMap());
        redraw = true;
    } else if (command == "setPictureWrap" && session_->kind == "word" && args.size() == 1) {
        static const QSet<int> wraps = {0, 1, 2, 4, 5, 6};
        if (!wraps.contains(args.first().toInt())) {
            fail(QStringLiteral("Choose a supported picture wrapping mode."));
            return;
        }
        error = run(engine, "setPictureWrap", args);
        redraw = true;
    } else if (command == "restorePictureSize" && session_->kind == "word") {
        error = run(engine, command);
        redraw = true;
    } else if (command == "setDocumentPassword" && passwordFormat(session_->formatId) && args.size() == 1) {
        const QString password = args.first().toString();
        if (password.isEmpty() || std::any_of(password.cbegin(), password.cend(),
            [](QChar c) { return c.category() == QChar::Other_Control; })) {
            fail(QStringLiteral("Enter a non-empty password without control characters."));
            return;
        }
        if (!session_->protectedFile && session_->recoveryStored) {
            clearRecovery();
            if (session_->recoveryStored) {
                fail(QStringLiteral("Could not remove the previous unprotected recovery draft."));
                return;
            }
        }
        engine.SetPassword(password.toStdWString());
        session_->protectedFile = true;
    } else if (command == "pageSetupDetails" && session_->kind == "word") {
        session_->tools.insert("pageSetup", engineJson(engine, L"eoEngine.getPageSetup()").object().toVariantMap());
    } else if (command == "setBulletMarker" && session_->kind == "word" && args.size() == 1) {
        const QString marker = args.first().toString().trimmed();
        if (marker.isEmpty() || marker.size() > 8 || marker.contains('\n') || marker.contains('\r')) {
            fail(QStringLiteral("Enter a short, single-line bullet marker."));
            return;
        }
        error = run(engine, command, {marker});
        redraw = true;
    } else if (command == "setHeaderFooterLayout" && session_->kind == "word" && args.size() == 3) {
        const double header = args.at(0).toDouble(), footer = args.at(1).toDouble();
        const int start = args.at(2).toInt();
        const auto pageSize = engine.GetPageSize(session_->page);
        if (!(header >= 0 && footer >= 0 && header + footer < pageSize.heightMm) || start < -1 || start > 32767) {
            fail(QStringLiteral("Choose distances within the page and a valid page number."));
            return;
        }
        error = run(engine, command, args);
        redraw = true;
    } else if (command == "copyFormatting" && session_->kind == "word") {
        error = run(engine, command);
        session_->tools.insert("hasCopiedFormatting", error.isEmpty());
    } else if (command == "chartTable" && (session_->kind == "word" || session_->kind == "slide")) {
        const auto chart = engineJson(engine, L"eoEngine.getChartData()").object();
        const auto names = chart.value("series").toArray(), categories = chart.value("categories").toArray();
        const auto values = chart.value("values").toArray();
        TableRows table;
        QStringList header{QStringLiteral("Category")};
        for (const auto &name : names)
            header.append(name.toString());
        table.append(header);
        for (int row = 0; row < categories.size(); ++row) {
            QStringList record{categories.at(row).toString()};
            for (const auto &series : values) {
                const auto number = series.toArray().at(row);
                record.append(number.isDouble() ? QString::number(number.toDouble(), 'g', 17) : QString());
            }
            table.append(record);
        }
        session_->tools.insert("chartTable", tableText(table, '\t'));
    } else if (command == "setChartTable" && args.size() == 1 && (session_->kind == "word" || session_->kind == "slide")) {
        TableRows table;
        if (!parseTable(args.first().toString(), '\t', &table, &error) || table.size() < 2 || table.first().size() < 2) {
            fail(error.isEmpty() ? QStringLiteral("Enter category and series columns with at least one data row.") : error);
            return;
        }
        QStringList categories;
        const QStringList names(table.first().mid(1));
        QVector<QVariantList> columns(names.size());
        for (int row = 1; row < table.size(); ++row) {
            const auto &record = table.at(row);
            if (record.size() != names.size() + 1) {
                fail(QStringLiteral("Chart data row %1 has a different number of columns.").arg(row + 1));
                return;
            }
            categories.append(record.first());
            for (int column = 0; column < names.size(); ++column) {
                const QString text = record.at(column + 1).trimmed();
                bool ok = false;
                const double number = text.toDouble(&ok);
                if (!text.isEmpty() && (!ok || !std::isfinite(number))) {
                    fail(QStringLiteral("Chart data row %1, column %2 needs a number or an empty cell.").arg(row + 1).arg(column + 2));
                    return;
                }
                columns[column].append(text.isEmpty() ? QVariant() : QVariant(number));
            }
        }
        QVariantList values;
        for (const auto &column : columns)
            values.append(QVariant(column));
        error = run(engine, "setChartData", {QVariantMap{{"categories", categories}, {"series", names}, {"values", values}}});
        redraw = true;
    } else if (command == "setWordLink" && session_->kind == "word" && args.size() == 2) {
        const QString address = args.first().toString().trimmed();
        const QUrl url(address, QUrl::StrictMode);
        const bool web = (url.scheme() == "https" || url.scheme() == "http") && !url.host().isEmpty() && url.userInfo().isEmpty();
        const bool mail = url.scheme() == "mailto" && url.path().contains('@');
        const bool internal = address.startsWith('#') && address.size() > 1 && url.isValid();
        if (!url.isValid() || !(web || mail || internal)) {
            fail(QStringLiteral("Enter an HTTPS, HTTP, email or bookmark address."));
            return;
        }
        error = run(engine, command, {address, args.last()});
        redraw = true;
    } else if ((command == "followLink" || command == "wordLinkAt") && session_->kind == "word") {
        if (command == "wordLinkAt") {
            if (args.size() != 3 || args.first().toInt() < 0 || args.first().toInt() >= pageCount()) {
                fail(QStringLiteral("Choose a point inside the document."));
                return;
            }
            const int index = args.first().toInt();
            error = run(engine, "mouse", {0, index, args.at(1), args.at(2), 1, false, false});
            if (error.isEmpty())
                error = run(engine, "mouse", {2, index, args.at(1), args.at(2), 1, false, false});
        }
        if (error.isEmpty()) {
            if (session_->formatId == "pdf")
                error = run(engine, "followLink");
            else
                wordLinkTarget = engineJson(engine, L"eoEngine.openWordLink()").object().toVariantMap();
        }
        redraw = wordLinkTarget.contains("page") || session_->formatId == "pdf";
    } else if (command == "setMobileView" && session_->kind == "word" && args.size() == 6) {
        const double width = args.at(1).toDouble(), height = args.at(2).toDouble();
        if (!(width > 0 && height > 0 && std::isfinite(width) && std::isfinite(height))) {
            fail(QStringLiteral("Could not measure the reading area."));
            return;
        }
        error = run(engine, command, {args.first(), width, height, 1, args.at(3), args.at(4), args.at(5)});
        redraw = true;
    } else if (command == "stylePreviews" && session_->kind != "pdf" && !session_->delimited) {
        const QString fallback = session_->kind == "sheet" ? "cellStyles" : "tableStyles";
        const QString kind = args.value(0, fallback).toString();
        if (kind == "themes" && session_->kind == "slide") {
            if (!session_->tools.contains("slideDesignNames")) {
                QFile catalogue(EngineDir + "/slide-designs.json");
                if (!catalogue.open(QIODevice::ReadOnly)) {
                    fail(QStringLiteral("The slide design catalogue is unavailable."));
                    return;
                }
                const auto designs = QJsonDocument::fromJson(catalogue.readAll()).array().toVariantList();
                if (designs.isEmpty()) {
                    fail(QStringLiteral("The slide design catalogue is empty."));
                    return;
                }
                error = run(engine, "setThemes", {QVariant(designs)});
                if (!error.isEmpty()) {
                    fail(error);
                    return;
                }
                session_->tools.insert("slideDesignNames", designs);
            }
        }
        if ((kind == "cellStyles" && session_->kind == "sheet")
                || (kind == "tableStyles" && session_->kind != "sheet")
                || ((kind == "layouts" || kind == "themes") && session_->kind == "slide") || kind == "chartStyles") {
            const auto query = QStringLiteral("eoEngine.previews('%1')").arg(kind);
            session_->tools.insert("stylePreviews", engineJson(engine, query.toStdWString().c_str()).array().toVariantList());
            session_->tools.insert("previewKind", kind);
            session_->tools.insert("previewRevision", QUuid::createUuid().toString());
        } else {
            error = QStringLiteral("This preview is unavailable in the current editor.");
        }
    } else if (command == "slideDesign" && session_->kind == "slide") {
        session_->tools.insert("colourSchemes", engineJson(engine, L"eoEngine.getColorSchemes()").array().toVariantList());
        session_->tools.insert("slideFill", engineJson(engine, L"eoEngine.getFill('slide')").object().toVariantMap());
        session_->tools.insert("slideSize", engineJson(engine, L"eoEngine.getSlideSize()").object().toVariantMap());
    } else if (command == "fillDetails" && session_->kind != "pdf" && !session_->delimited) {
        session_->tools.insert("fillResources", engineJson(engine, L"eoEngine.getFillResources()").object().toVariantMap());
    } else if (command == "setFill" && session_->kind != "pdf" && !session_->delimited
               && args.size() == 2 && args.first() == "shape" && !session_->state.value("drawings").toList().isEmpty()) {
        error = run(engine, command, args);
        redraw = true;
    } else if (command == "workbookData" && session_->kind == "sheet" && !session_->delimited) {
        session_->tools.insert("workbookData", engineJson(engine, L"eoEngine.officeFishWorkbookData()").object().toVariantMap());
    } else if (WorkbookDataEdits.contains(command) && session_->kind == "sheet" && !session_->delimited) {
        error = run(engine, command, args);
        session_->tools.insert("workbookData", engineJson(engine, L"eoEngine.officeFishWorkbookData()").object().toVariantMap());
        if (command == "officeFishSelectName")
            session_->geometry.clear();
        redraw = true;
    } else if (command == "editHeaderFooter" && session_->kind == "word" && args.size() == 2) {
        const int index = args.first().toInt();
        if (index >= 0 && index < engine.GetPageCount()) {
            session_->page = index;
            error = run(engine, command, args);
            redraw = true;
        }
    } else if (command == "noteSettings" && session_->kind == "word" && args.size() == 1) {
        const bool endnote = args.first().toBool();
        session_->tools.insert(endnote ? "endnoteSettings" : "footnoteSettings",
            engineJson(engine, endnote ? L"eoEngine.getNoteSettings(true)" : L"eoEngine.getNoteSettings(false)").object().toVariantMap());
    } else if (command == "setNoteSettings" && session_->kind == "word" && args.size() == 2) {
        const bool endnote = args.first().toBool();
        error = run(engine, command, args);
        if (error.isEmpty())
            session_->tools.insert(endnote ? "endnoteSettings" : "footnoteSettings",
                engineJson(engine, endnote ? L"eoEngine.getNoteSettings(true)" : L"eoEngine.getNoteSettings(false)").object().toVariantMap());
        redraw = true;
    } else if (command == "slideAction" && session_->kind == "slide" && args.size() >= 2) {
        const int target = args.at(0).toInt();
        const QString action = args.at(1).toString();
        const int pages = engine.GetPageCount();
        const int destination = args.value(2, -1).toInt();
        if (target < 0 || target >= pages || (action == "deleteSlide" && pages <= 1)
                || (action == "moveSlide" && (args.size() != 3 || destination < 0 || destination >= pages || destination == target))
                || (action != "layouts" && !SlideEdits.contains(action))) {
            fail(QStringLiteral("Choose a slide and an available slide action."));
            return;
        }
        error = run(engine, "gotoSlide", {target});
        if (error.isEmpty()) {
            if (action == "layouts") {
                session_->tools.insert("layouts", engineJson(engine, L"eoEngine.getLayouts()").array().toVariantList());
            } else {
                auto parameters = args.mid(2);
                if (action == "insertTextBox") {
                    const auto size = engine.GetPageSize(target);
                    parameters = {target, size.widthMm / 2, size.heightMm / 2};
                }
                error = run(engine, action, parameters);
                if (action == "setSlideSize" || action == "setTheme")
                    session_->pageSizes.clear();
                if (error.isEmpty() && action == "moveSlide")
                    session_->tools.insert("previewRevision", QUuid::createUuid().toString());
                session_->slides = engineJson(engine, L"eoEngine.getSlides()").array().toVariantList();
            }
        }
        bool ok = false;
        const int current = QString::fromStdString(engine.Execute(L"String(eoEngine.getCurrentSlide())")).toInt(&ok);
        if (ok)
            session_->page = current;
        redraw = true;
    } else if (command == "functions" && session_->kind == "sheet") {
        if (!session_->tools.contains("functions")) {
            session_->tools.insert("functions", engineJson(engine, L"eoEngine.getFunctions()").array().toVariantList());
            session_->tools.insert("formulaCatalogue", engineJson(engine, L"eoEngine.getFormulaCatalogue()").array().toVariantList());
        }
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
               || ((SlideTextEdits.contains(command) || TableEdits.contains(command)) && session_->kind == "slide")
               || (SheetEdits.contains(command) && session_->kind == "sheet")) {
        if (session_->delimited && (command == "addSheet" || command == "deleteSheet" || command == "renameSheet")) {
            fail(QStringLiteral("Delimited files contain one table. Export to XLSX or ODS to manage sheets."));
            return;
        }
        error = run(engine, command, args);
        redraw = true;
    } else if (command == "undo" || command == "redo") {
        error = run(engine, command);
        if (session_->kind == "slide") {
            session_->slides = engineJson(engine, L"eoEngine.getSlides()").array().toVariantList();
            bool ok = false;
            const int current = QString::fromStdString(engine.Execute(L"String(eoEngine.getCurrentSlide())")).toInt(&ok);
            if (ok)
                session_->page = current;
        }
        redraw = true;
    } else {
        fail(QStringLiteral("This operation is unavailable for the open file."));
        return;
    }
    const bool wasModified = session_->state.value("modified").toBool();
    if (session_->kind == "pdf") {
        static const QSet<QString> fieldEdits = {"point", "typeText", "inputKey", "pdfFieldOption",
            "pdfFocusField", "pdfPageAction", "undo", "redo"};
        if (fieldEdits.contains(command))
            session_->tools.remove("pdfFields");
    }
    const bool noteNavigation = command == "gotoNote" || command == "endNoteEditing" || command == "gotoReviewChange";
    const bool stateOk = refresh(redraw, command == "find" || command == "pdfFind" || command == "replace" || command == "gotoOutline" || command == "gotoComment"
                                 || command == "followLink" || noteNavigation
                                 || command == "pasteDocumentText" || command == "typeText" || command == "replaceWordInput" || command == "inputKey");
    if (stateOk && error.isEmpty() && command == "pdfPageAction"
            && args.first() != "left" && args.first() != "right")
        emit viewNavigation(session_->page, 0, 0, false);
    if (stateOk && error.isEmpty() && !wordLinkTarget.isEmpty()) {
        const QString address = wordLinkTarget.value("url").toString();
        const int destination = wordLinkTarget.value("page", -1).toInt();
        if (!address.isEmpty())
            emit externalLink(address);
        else if (destination >= 0 && destination < pageCount())
            emit viewNavigation(destination, wordLinkTarget.value("x").toDouble(), wordLinkTarget.value("y").toDouble(), true);
    } else if (stateOk && error.isEmpty() && (noteNavigation || (command == "followLink" && session_->formatId == "pdf"))) {
        const auto cursor = session_->state.value("cursor").toMap();
        if (cursor.contains("page"))
            emit viewNavigation(cursor.value("page").toInt(), cursor.value("x", cursor.value("x1")).toDouble(),
                                cursor.value("y", cursor.value("y1")).toDouble(),
                                command == "followLink");
    }
    if (stateOk && (redraw || wasModified != session_->state.value("modified").toBool()))
        scheduleRecovery();
    if (command == "pasteWorksheet" && error.isEmpty() && !session_->state.value("sheetWarning").isNull())
        error = QStringLiteral("The worksheet refused the paste. Check the destination range, merges and cell protection.");
    if (error.isEmpty() && stateOk)
        emit operationFinished({}, false);
    else
        fail(error.isEmpty() ? QStringLiteral("Euro-Office could not complete the edit.") : error);
}

void DocumentWorker::editDrawing(const QString &command, const QVariantList &args)
{
    auto &reader = *session_->drawing;
    const int count = reader.GetPageCount();
    const auto valid = [count](int index) { return index >= 0 && index < count; };
    if (command == "pdfOutline") {
        QVariantList outline;
        for (const auto &entry : reader.GetOutline())
            if (valid(entry.page))
                outline.append(QVariantMap{{"title", QString::fromStdString(entry.title)}, {"level", entry.level},
                                           {"page", entry.page}, {"y", entry.y}});
        session_->tools.insert("pdfOutline", outline);
    } else if (command == "pdfLinkAt" && args.size() == 3 && valid(args.first().toInt())) {
        session_->drawingSelection.clear();
        session_->selectedDrawingText.clear();
        const int page = args.first().toInt();
        const QPointF point(args.at(1).toDouble(), args.at(2).toDouble());
        for (const auto &link : reader.GetLinks(page)) {
            if (!QRectF(link.x, link.y, link.width, link.height).contains(point))
                continue;
            if (valid(link.destPage))
                emit viewNavigation(link.destPage, 0, link.destY, true);
            else if (!link.url.empty())
                emit externalLink(QString::fromStdString(link.url));
            break;
        }
    } else if (command == "pdfSelectView" && args.size() == 7
               && valid(args.first().toInt()) && valid(args.at(3).toInt())) {
        int fromPage = args.first().toInt(), toPage = args.at(3).toInt();
        auto from = pageText(reader, fromPage);
        int first = from.nearest(QPointF(args.at(1).toDouble(), args.at(2).toDouble()));
        int last;
        if (fromPage == toPage) {
            last = from.nearest(QPointF(args.at(4).toDouble(), args.at(5).toDouble()));
        } else {
            const auto end = pageText(reader, toPage);
            last = end.nearest(QPointF(args.at(4).toDouble(), args.at(5).toDouble()));
        }
        session_->drawingSelection.clear();
        session_->selectedDrawingText.clear();
        if (first >= 0 && last >= 0) {
            if (fromPage > toPage || (fromPage == toPage && first > last)) {
                std::swap(fromPage, toPage);
                std::swap(first, last);
                from = pageText(reader, fromPage);
            }
            ++last;
            if (args.last().toBool() && fromPage == toPage) {
                const auto word = from.word(first);
                first = word.first;
                last = word.second;
            }
            QStringList text;
            for (int index = fromPage; index <= toPage; ++index) {
                const auto part = index == fromPage ? from : pageText(reader, index);
                const int start = index == fromPage ? first : 0;
                const int end = index == toPage ? last : part.text.size();
                session_->drawingSelection += part.quads(index, start, end);
                text.append(part.text.mid(start, end - start));
            }
            session_->selectedDrawingText = text.join('\n');
        }
    } else if (command == "pdfFind" && args.size() == 5) {
        const auto query = args.mid(1, 3);
        const QString term = query.first().toString();
        const bool forward = args.last().toBool();
        if (session_->drawingQuery != query) {
            session_->drawingQuery = query;
            session_->drawingMatches.clear();
            for (int page = 0; page < count && !term.trimmed().isEmpty(); ++page) {
                const auto text = pageText(reader, page);
                for (int index : text.matches(term, query.at(1).toBool() ? Qt::CaseSensitive : Qt::CaseInsensitive,
                                               query.at(2).toBool()))
                    session_->drawingMatches.append({page, index});
            }
            const int start = qBound(0, args.first().toInt(), count - 1);
            const auto &matches = session_->drawingMatches;
            session_->drawingMatch = forward
                ? int(std::lower_bound(matches.cbegin(), matches.cend(), qMakePair(start, 0)) - matches.cbegin()) - 1
                : int(std::upper_bound(matches.cbegin(), matches.cend(), qMakePair(start, std::numeric_limits<int>::max()))
                      - matches.cbegin());
        }
        const int total = session_->drawingMatches.size();
        session_->drawingSelection.clear();
        session_->selectedDrawingText.clear();
        if (total > 0) {
            const int next = session_->drawingMatch + (forward ? 1 : -1);
            session_->drawingMatch = next < 0 ? total - 1 : next >= total ? 0 : next;
            const auto match = session_->drawingMatches.at(session_->drawingMatch);
            const auto text = pageText(reader, match.first);
            session_->page = match.first;
            session_->drawingSelection = text.quads(match.first, match.second, match.second + term.size());
            session_->selectedDrawingText = text.text.mid(match.second, term.size());
        }
        session_->drawingSearch = {{"count", total}, {"current", total > 0 ? session_->drawingMatch + 1 : 0}};
    } else if (command == "copyText") {
        if (!session_->selectedDrawingText.isEmpty())
            emit clipboardText(session_->selectedDrawingText);
    } else if (command == "endFind") {
        session_->drawingSearch.clear();
        session_->drawingQuery.clear();
        session_->drawingMatches.clear();
        session_->drawingSelection.clear();
        session_->selectedDrawingText.clear();
    } else {
        fail(QStringLiteral("This document is open for viewing."));
        return;
    }
    refresh();
    emit operationFinished({}, false);
}

int DocumentWorker::pageCount() const
{
    return session_->drawing ? session_->drawing->GetPageCount()
        : session_->engine ? session_->engine->GetPageCount() : 0;
}

bool DocumentWorker::drawTile(int page, QSize size, QRect area, unsigned char *pixels)
{
    if (session_->drawing)
        return session_->drawing->RenderTile(page, size.width(), size.height(), area.x(), area.y(),
                                             area.width(), area.height(), pixels, true);
    return session_->engine && session_->engine->RenderTile(page, size.width(), size.height(), area.x(), area.y(),
                                                            area.width(), area.height(), pixels, true);
}

void DocumentWorker::selectPage(int page)
{
    if (page < 0 || page >= pageCount()) {
        fail(QStringLiteral("Open a document first."));
        return;
    }
    session_->page = page;
    if (session_->drawing) {
        refresh();
        emit operationFinished({}, false);
        return;
    }
    if (session_->kind == "pdf")
        run(*session_->engine, "setCurrentPage", {page});
    else if (session_->kind == "slide")
        run(*session_->engine, "gotoSlide", {page});
    if (refresh(true))
        emit operationFinished({}, false);
    else
        fail(QStringLiteral("Euro-Office could not open this page."));
}

void DocumentWorker::thumbnail(const QString &session, int page)
{
    QImage image;
    const bool style = page < 0 && -1 - page < session_->tools.value("stylePreviews").toList().size();
    const bool pagePreview = page >= 0 && (session_->kind == "slide" || session_->kind == "pdf");
    if ((style || pagePreview) && (session_->engine || session_->drawing) && session_->workspace
            && session_->workspace->path() == session && page < pageCount()) {
        const auto fixed = session_->pageSizes.value(page).toSizeF();
        const auto size = session_->drawing ? eo::PageSize{fixed.width(), fixed.height()} : session_->engine->GetPageSize(page);
        const double longest = qMax(size.widthMm, size.heightMm);
        if (std::isfinite(longest) && longest > 0) {
            const double factor = qMin(256.0 / longest, 288.0 / 25.4);
            const QSize pixels(qMax(1, qRound(size.widthMm * factor)), qMax(1, qRound(size.heightMm * factor)));
            image = QImage(pixels, QImage::Format_RGBA8888);
            if (!image.isNull()) {
                image.fill(Qt::white);
                if (!drawTile(page, pixels, QRect(QPoint(), pixels), image.bits()))
                    image = {};
            }
        }
    }
    emit thumbnailRendered(session, page, image);
}

void DocumentWorker::render(int token, int page, QSize size, QRect area)
{
    QImage image;
    if (page >= 0 && page < pageCount()
            && size.isValid() && area.isValid() && area.width() <= 2048 && area.height() <= 2048
            && QRect(QPoint(), size).contains(area)) {
        image = QImage(area.size(), QImage::Format_RGBA8888);
        if (!image.isNull()) {
            image.fill(Qt::white);
            if (!drawTile(page, size, area, image.bits()))
                image = QImage();
        }
    }
    emit rendered(token, area, image);
}

void DocumentWorker::create(const QString &path, const QString &format, bool replace, const QString &templatePath)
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
    if (!templatePath.isEmpty()) {
        QString error;
        if (!createFromTemplate(templatePath, path, format, &error)) {
            fail(error);
            return;
        }
        emit operationFinished(QStringLiteral("Created %1").arg(target.fileName()), false);
        emit fileCreated(path);
        return;
    }
    const bool replacing = target.exists() && replace;
    QByteArray previous = replacing ? fingerprint(path) : QByteArray();
    QByteArray bytes;
    if (format == "rtf") {
        bytes = "{\\rtf1\\ansi\\deff0{\\fonttbl{\\f0 Liberation Serif;}}\\paperw11907\\paperh16840\\pard\\fs24\\par}";
    } else if (type.kind == "slide" || format == "docx" || format == "odt" || format == "xlsx" || format == "ods") {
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
    if (replacing ? (previous.isEmpty() || !replaceOriginal(staged, path, previous, &error))
                  : !writeNewFile(staged, path, &error)) {
        fail(error.isEmpty() ? QStringLiteral("Cannot read the file selected for replacement.") : error);
        return;
    }
    emit operationFinished(QStringLiteral("Created %1").arg(target.fileName()), false);
    emit fileCreated(path);
}

QImage DocumentWorker::renderPage(int page, int dpi)
{
    if (page < 0 || page >= pageCount())
        return {};
    const auto fixed = session_->pageSizes.value(page).toSizeF();
    const auto size = session_->drawing ? eo::PageSize{fixed.width(), fixed.height()} : session_->engine->GetPageSize(page);
    const double factor = dpi / 25.4;
    if (!std::isfinite(size.widthMm) || !std::isfinite(size.heightMm) || size.widthMm <= 0 || size.heightMm <= 0
            || size.widthMm * factor > 4096 || size.heightMm * factor > 4096)
        return {};
    QImage image(qMax(1, qRound(size.widthMm * factor)), qMax(1, qRound(size.heightMm * factor)), QImage::Format_RGBA8888);
    if (image.isNull())
        return {};
    image.fill(Qt::white);
    if (!drawTile(page, image.size(), image.rect(), image.bits()))
        return {};
    return image;
}

bool DocumentWorker::buildOutput(const QString &path, const QString &format, int first, int last, QString *error, bool originalDialect)
{
    converter_.begin();
    if (session_->formatId == "pdf" && session_->protectedFile && (format != "pdf" || first >= 0)) {
        *error = QStringLiteral("A protected PDF can be exported as a complete PDF.");
        return false;
    }
    if (session_->protectedFile && session_->kind == "word" && (format == "rtf" || format == "txt")) {
        *error = QStringLiteral("This document needs an export format that retains its protection.");
        return false;
    }
    const QString unavailable = QStringLiteral("OfficeFish could not produce the requested %1 output.").arg(format.toUpper());
    bool ready = false;
    if (session_->source) {
        const auto &source = *session_->source;
        if (format == "pdf") {
            QTextDocument text;
            if (session_->formatId == "md" || session_->formatId == "html")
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
    } else if (session_->engine || session_->drawing) {
        const bool changed = session_->state.value("modified").toBool();
        if (session_->kind == "slide" && format == "txt") {
            const auto slides = engineJson(*session_->engine, L"eoEngine.getSlides()").array();
            QStringList notes;
            for (int i = 0; i < slides.size(); ++i)
                notes.append(QStringLiteral("Slide %1\n%2").arg(i + 1).arg(slides.at(i).toObject().value("notes").toString()));
            ready = !notes.isEmpty() && writeBytes(path, (notes.join(QStringLiteral("\n\n")) + '\n').toUtf8(), error);
        } else if (format == "handout" && session_->kind == "slide") {
            QList<int> slides;
            const int end = last < 0 ? session_->engine->GetPageCount() - 1 : last;
            for (int page = qMax(0, first); page <= end; ++page)
                if (!session_->slides.value(page).toMap().value("hidden").toBool())
                    slides.append(page);
            if (slides.isEmpty()) {
                *error = QStringLiteral("Choose a range with at least one visible slide.");
                return false;
            }
            ready = writeSlideHandout(path, slides, [this](int page) { return renderPage(page, 144); });
        } else if (format == "png") {
            ready = renderPage(first, 144).save(path, "PNG");
        } else if (format == "pdf" && (first >= 0 || (session_->drawing && session_->formatId != "pdf"))) {
            // Selected pages are visual copies. Each page keeps its paper dimensions.
            QPdfWriter writer(path);
            writer.setResolution(144);
            QPainter painter;
            ready = true;
            const int start = qMax(0, first);
            const int end = last < 0 ? pageCount() - 1 : last;
            for (int page = start; page <= end && ready; ++page) {
                const QImage image = renderPage(page, 144);
                QSizeF size = session_->pageSizes.value(page).toSizeF();
                if (session_->engine) {
                    const auto original = session_->engine->GetPageSize(page);
                    size = QSizeF(original.widthMm, original.heightMm);
                }
                ready = !image.isNull() && writer.setPageSize(QPageSize(size,
                    QPageSize::Millimeter, QString(), QPageSize::ExactMatch));
                if (!ready)
                    break;
                writer.setPageMargins(QMarginsF(), QPageLayout::Millimeter);
                ready = page == start ? painter.begin(&writer) : writer.newPage();
                if (ready)
                    painter.drawImage(painter.viewport(), image);
            }
            if (painter.isActive())
                ready = painter.end() && ready;
        } else if (format == "pdf" && session_->formatId == "pdf" && !changed) {
            ready = QFile::copy(session_->path, path) && fingerprint(path) == session_->original;
            if (!ready)
                *error = QStringLiteral("Could not copy the original PDF. Reopen it if it has changed.");
        } else if (session_->engine) {
            const bool csv = format == "csv" || format == "tsv" || format == "psv";
            const QString intermediate = path + (format == "xls" ? ".xlsx" : ".csv");
            const QString enginePath = format == "xls" || csv ? intermediate : path;
            const QString engineFormat = format == "xls" ? "xlsx" : csv ? "csv" : format;
            const int result = session_->engine->Save(enginePath.toStdWString(), engineFormat.toStdWString());
            session_->pendingWrite = changed;
            ready = result == 0;
            if (!ready)
                *error = QStringLiteral("Euro-Office could not write %1 output (engine error %2).").arg(format.toUpper()).arg(result);
            if (ready && session_->protectedFile && passwordFormat(engineFormat) && !encryptedOfficeFile(enginePath)) {
                *error = QStringLiteral("The engine did not protect the output. No file was written.");
                return false;
            }
            if (ready && format == "xls") {
                const QString detail = legacyWorkbookProblem(intermediate);
                if (!detail.isEmpty()) {
                    *error = QStringLiteral("%1 Export as XLSX or ODS.").arg(detail);
                    return false;
                }
                const QString restored = path + ".reopened.xlsx";
                const QString fonts = EngineDir + "/bundled-fonts";
                ready = convert({intermediate, path, fonts}, 120000) == 0
                    && convert({path, restored, fonts}, 120000) == 0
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
    if (converter_.cancelled()) {
        *error = QCoreApplication::translate("OfficeFish", "Conversion cancelled.");
        return false;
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
    const QScopedValueRollback<bool> foreground(announceConversion_, true);
    if (copy && session_->readOnly && session_->workspace) {
        QTemporaryDir staging;
        const QString snapshot = QDir(staging.path()).filePath("copy");
        QString error;
        if (!staging.isValid() || !QFile::copy(session_->path, snapshot) || fingerprint(snapshot) != session_->original) {
            fail(QStringLiteral("The document changed while the copy was being prepared."));
            return;
        }
        if (!QFile::setPermissions(snapshot, QFileDevice::ReadOwner | QFileDevice::WriteOwner)
                || !writeNewFile(snapshot, destination, &error)) {
            fail(error.isEmpty() ? QStringLiteral("Could not prepare a writable copy.") : error);
            return;
        }
        emit operationFinished(QStringLiteral("Saved %1").arg(QFileInfo(destination).fileName()), false);
        emit fileSaved(destination);
        return;
    }
    if ((!session_->engine && !session_->source) || session_->readOnly
            || (!session_->source && session_->saveFormat.isEmpty())) {
        fail(QStringLiteral("Saving is unavailable for this document. Use Export to make a copy."));
        return;
    }
    const bool copyRequired = session_->mislabelled || formatForSuffix(session_->formatId).requiresCopy();
    if (!copy && copyRequired) {
        fail(QStringLiteral("Save a copy with the correct file extension."));
        return;
    }
    const QString target = copy ? destination : session_->path;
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
    const QString output = QDir(staging.path()).filePath(session_->source
        ? QStringLiteral("output.txt") : QStringLiteral("output.") + session_->saveFormat);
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
            session_->source->load(sourceBytes, session_->source->encoding.name);
        }
    }

    // Engine export marks its buffer saved before the destination is committed.
    session_->pendingWrite = wasModified && (copy || !error.isEmpty());
    if (error.isEmpty() && !copy) {
        session_->recovered = false;
        clearRecovery();
    }
    refresh();
    if (!error.isEmpty()) {
        fail(error);
    } else {
        QString notice = copy ? QStringLiteral("Saved %1").arg(QFileInfo(destination).fileName()) : QStringLiteral("Saved");
        if (session_->kind == "pdf") {
            const auto fields = engineJson(*session_->engine, L"eoEngine.pdfFields()").array();
            QSet<QString> missing;
            for (const auto &entry : fields) {
                const auto field = entry.toObject();
                if (field.value("editable").toBool() && field.value("required").toBool()
                        && field.value("empty").toBool()) {
                    const QString name = field.value("name").toString();
                    missing.insert(name.isEmpty() ? field.value("id").toString() : name);
                }
            }
            if (!missing.isEmpty())
                notice += QCoreApplication::translate("OfficeFish", ". Unfilled required fields: %n", nullptr, missing.size());
        }
        emit operationFinished(notice, false);
        emit fileSaved(target);
    }
}

void DocumentWorker::exportFile(const QString &path, const QString &format, int first, int last)
{
    const QScopedValueRollback<bool> foreground(announceConversion_, true);
    if (!session_->workspace) {
        fail(QStringLiteral("Open a document before exporting."));
        return;
    }
    if ((format == "png" || first != -1 || last != -1)
            && (first < 0 || last < first || last >= pageCount())) {
        fail(QStringLiteral("Choose an available page or slide."));
        return;
    }
    QTemporaryDir staging(QDir(session_->workspace->path()).filePath("export-XXXXXX"));
    if (!staging.isValid()) {
        fail(QStringLiteral("Could not prepare the export. %1").arg(staging.errorString()));
        return;
    }
    const QString output = QDir(staging.path()).filePath(format == "handout" ? "handout.pdf" : "output." + format);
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
    if (session_->recoveryStored) {
        scheduleRecovery();
        checkpointRecovery();
    }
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
    const QScopedValueRollback<bool> foreground(announceConversion_, true);
    if (session_->formatId == "pdf" && !session_->state.value("modified").toBool()) {
        if (fingerprint(session_->path) != session_->original) {
            fail(QStringLiteral("The PDF changed on disk. Reopen it before printing."));
            return;
        }
        emit operationFinished({}, false);
        emit printReady(session_->path);
        return;
    }

    const QString downloads = QStandardPaths::writableLocation(QStandardPaths::DownloadLocation);
    const QString directory = QDir(downloads).filePath(QStringLiteral("OfficeFish Print"));
    if (downloads.isEmpty() || !QDir().mkpath(directory) || QFileInfo(directory).isSymLink()) {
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
