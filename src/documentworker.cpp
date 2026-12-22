#include "documentworker.h"
#include "sourcefile.h"

#include "Document.h"

#include <QCryptographicHash>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QPdfWriter>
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
const QSet<QString> SourceFormats = {"py", "tex", "md", "markdown"};
const QSet<QString> Formats = {"docx", "xlsx", "odt", "ods", "pdf", "xls", "doc", "txt", "rtf", "csv"};
const QSet<QString> SheetFormats = {"xlsx", "ods", "xls", "csv"};
const QSet<QString> CommonEdits = {
    "find", "replace", "endFind", "setFontName", "setFontSize", "setBold", "setItalic",
    "setUnderline", "setStrikeout", "setTextColor"
};
const QSet<QString> WordEdits = {
    "setBaseline", "setHighlight", "setStyle", "setAlign", "setLineSpacing", "setList",
    "clearFormatting", "indent", "insertTable", "tableAction", "insertBreak", "setTrackChanges",
    "reviewAction", "gotoOutline"
};
const QSet<QString> SheetEdits = {
    "setCellFill", "setNumberFormatType", "setBorders", "setWrap", "changeDecimals", "clearCells",
    "insertCells", "deleteCells", "autoFitColumns", "freezePanes", "fillSelection",
    "addSheet", "renameSheet", "deleteSheet", "selectCells"
};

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
    if (format == QStringLiteral("pdf"))
        return header.startsWith("%PDF-");
    if (format == QStringLiteral("xls"))
        return header == QByteArray::fromHex("d0cf11e0a1b11ae1");
    if (format == "txt" || format == "csv")
        return true;
    if (format == "rtf")
        return header.startsWith("{\\rtf");
    return header.startsWith(QByteArray("PK\x03\x04", 4));
}

bool replaceOriginal(const QString &source, const QString &target, QByteArray &original, QString *message)
{
    QFile file(source);
    QSaveFile output(target);
    output.setDirectWriteFallback(false);
    if (!file.open(QIODevice::ReadOnly) || !output.open(QIODevice::WriteOnly)) {
        *message = QStringLiteral("Cannot write in this folder.");
        return false;
    }
    QCryptographicHash saved(QCryptographicHash::Sha256);
    while (!file.atEnd()) {
        const QByteArray bytes = file.read(128 * 1024);
        if (bytes.isEmpty() || output.write(bytes) != bytes.size()) {
            *message = QStringLiteral("Could not write the complete file.");
            return false;
        }
        saved.addData(bytes);
    }
    if (fingerprint(target) != original) {
        *message = QStringLiteral("The original changed on disk. Use Save a copy.");
        return false;
    }
    if (!output.commit()) {
        *message = QStringLiteral("Could not replace the original. %1").arg(output.errorString());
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
    if (!staging.isValid() || !QFile::copy(source, staged)) {
        *message = QStringLiteral("Could not create a copy in this folder.");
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
    std::unique_ptr<QTemporaryDir> workspace;
    QTimer *layoutTimer = nullptr;
    QString path;
    QString format;
    QString kind;
    QByteArray original;
    QVariantMap geometry;
    QVariantMap state;
    QVariantMap tools;
    QVariantList pageSizes;
    int page = 0;
};

DocumentWorker::DocumentWorker(QObject *parent) : QObject(parent), session_(new Session) {}
DocumentWorker::~DocumentWorker() = default;

void DocumentWorker::open(const QString &path)
{
    const QString format = QFileInfo(path).suffix().toLower();
    const bool nativeSource = SourceFormats.contains(format);
    if (!nativeSource && !Formats.contains(format)) {
        fail(QStringLiteral("Choose a supported local document."));
        return;
    }
    const QString canonical = QFileInfo(path).canonicalFilePath();
    if (!QFileInfo(canonical).isFile()) {
        fail(QStringLiteral("The selected file cannot be read."));
        return;
    }
    const QString cache = QStandardPaths::writableLocation(QStandardPaths::CacheLocation);
    if (cache.isEmpty() || !QDir().mkpath(cache)) {
        fail(QStringLiteral("OfficeFish could not prepare its private workspace."));
        return;
    }
    auto workspace = std::make_unique<QTemporaryDir>(cache + "/document-XXXXXX");
    if (!workspace->isValid()) {
        fail(QStringLiteral("OfficeFish could not create a document workspace."));
        return;
    }
    if (nativeSource) {
        QFile input(canonical);
        if (!input.open(QIODevice::ReadOnly)) {
            fail(QStringLiteral("The selected source file cannot be read."));
            return;
        }
        // Qt 5 uses int lengths for byte arrays and text decoding.
        if (input.size() >= std::numeric_limits<int>::max()) {
            fail(QStringLiteral("This source file exceeds Qt 5's text buffer capacity."));
            return;
        }
        const QByteArray bytes = input.readAll();
        if (input.error() != QFile::NoError || !input.atEnd()) {
            fail(QStringLiteral("Could not read the entire source file."));
            return;
        }
        auto source = std::make_unique<SourceFile>();
        if (!source->load(bytes)) {
            fail(QStringLiteral("Choose a valid UTF-8 source file without NUL characters."));
            return;
        }
        source->analyse(format);
        session_->source = std::move(source);
        session_->workspace = std::move(workspace);
        session_->path = canonical;
        session_->format = format;
        session_->kind = "source";
        session_->original = QCryptographicHash::hash(bytes, QCryptographicHash::Sha256);
        refresh(true);
        emit operationFinished({}, false);
        return;
    }
    const QByteArray original = fingerprint(canonical);
    if (original.isEmpty()) {
        fail(QStringLiteral("The selected file cannot be read."));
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
    session_->workspace.reset();
    auto engine = std::make_unique<eo::Document>();
    const int status = engine->Open(canonical.toStdWString(), workspace->path().toStdWString(),
                                    std::wstring(), eo::TextOptions(), QStringLiteral("en").toStdWString());
    if (status != 0) {
        emit stateChanged({}, true);
        fail(status == eo::Document::ERROR_PASSWORD
             ? QStringLiteral("This document requires a password to open.")
             : QStringLiteral("Euro-Office could not open the document (%1).").arg(status));
        return;
    }
    if (format == "pdf" && engine->Execute(L"eoEngine.kind") == "pdf") {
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
    session_->engine = std::move(engine);
    session_->workspace = std::move(workspace);
    session_->path = canonical;
    session_->format = format;
    session_->kind = SheetFormats.contains(format) ? "sheet"
        : format == "pdf" && session_->engine->Execute(L"eoEngine.kind") == "pdf" ? "pdf" : "word";
    session_->original = original;
    session_->page = 0;
    session_->pendingWrite = false;
    session_->geometry.clear();
    session_->tools.clear();
    session_->pageSizes.clear();
    refresh(true);
    emit operationFinished({}, false);
}

void DocumentWorker::close()
{
    if (session_->layoutTimer)
        session_->layoutTimer->stop();
    session_->engine.reset();
    session_->source.reset();
    session_->workspace.reset();
    session_->state.clear();
    session_->geometry.clear();
    session_->tools.clear();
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
            {"kind", "source"}, {"format", session_->format}, {"saveFormat", session_->format},
            {"suggestedCopyName", file.completeBaseName() + "-edited." + session_->format},
            {"sourceText", source.text}, {"sourcePreview", source.preview}, {"sourceIssues", source.issues},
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
    const QString saveFormat = session_->format == "doc" ? "docx" : session_->format;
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
        {"kind", session_->kind}, {"format", session_->format},
        {"suggestedCopyName", file.completeBaseName() + "-edited." + saveFormat},
        {"saveFormat", saveFormat}, {"modified", session_->pendingWrite || state.value("modified").toBool()},
        {"page", session_->page}, {"pageCount", count}, {"pageSizes", session_->pageSizes},
        {"widthMm", size.width()}, {"heightMm", size.height()}, {"cursor", state.value("cursor")},
        {"selection", state.value("selection")}, {"selectedCell", selectedCell},
        {"column", col}, {"row", row}, {"columnEdges", cols}, {"rowEdges", rows},
        {"sheetName", sheetName}, {"cellText", sheet.value("text")},
        {"cellAddress", sheet.contains("col") && sheet.contains("row") ? cellAddress(col, row) : QString()},
        {"sheets", sheets}, {"activeSheet", activeSheet},
        {"pdfTextBox", pdf.value("textBox").toBool()},
        {"pdfTextSelected", pdf.value("textSelected").toBool()},
        {"pdfNoteId", pdf.value("annotation").toMap().value("id").toString()},
        {"notes", session_->kind == "pdf"
                      ? engineJson(engine, L"eoEngine.getComments()").array().toVariantList() : QVariantList()},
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
    if (session_->source && command == "sourceText" && args.size() == 1) {
        const QString text = args.first().toString();
        if (text.contains(QChar(0))) {
            fail(QStringLiteral("Source text cannot contain NUL characters."));
            return;
        }
        if (session_->source->text != text) {
            session_->source->text = text;
            session_->source->analyse(session_->format);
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
    } else if (command == "cell" && args.size() == 3 && session_->kind == "sheet") {
        const int col = args.at(1).toInt(), row = args.at(2).toInt();
        error = run(engine, "selectCells", {col, row, col, row});
        if (error.isEmpty())
            error = run(engine, "setCellText", {args.first()});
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
    } else if (command == "functions" && session_->kind == "sheet") {
        if (!session_->tools.contains("functions"))
            session_->tools.insert("functions", engineJson(engine, L"eoEngine.getFunctions()").array().toVariantList());
    } else if ((CommonEdits.contains(command) && session_->kind != "pdf")
               || (WordEdits.contains(command) && session_->kind == "word")
               || (SheetEdits.contains(command) && session_->kind == "sheet")) {
        error = run(engine, command, args);
        redraw = true;
    } else if (command == "undo" || command == "redo") {
        error = run(engine, command);
        redraw = true;
    } else {
        fail(QStringLiteral("This operation is unavailable for the open file."));
        return;
    }
    const bool stateOk = refresh(redraw, command == "find" || command == "replace" || command == "gotoOutline"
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

void DocumentWorker::save(const QString &destination, bool copy)
{
    if (!session_->engine && !session_->source) {
        fail(QStringLiteral("Open a document first."));
        return;
    }
    const QString format = session_->format == "doc" ? "docx" : session_->format;
    if (!copy && format != session_->format) {
        fail(QStringLiteral("Save a DOCX copy of this legacy Word document."));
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
        fail(QStringLiteral("Could not prepare the save."));
        return;
    }
    const QDir stagedFiles(staging.path());
    const QString output = stagedFiles.filePath("output." + format);
    const QString engineFormat = format == "xls" ? "xlsx" : format;
    const QString engineOutput = format == "xls" ? stagedFiles.filePath("intermediate.xlsx") : output;
    const bool wasModified = session_->state.value("modified").toBool();
    QString error;
    QByteArray sourceBytes;
    if (session_->source) {
        QFile stream(output);
        sourceBytes = session_->source->bytes();
        if (!stream.open(QIODevice::WriteOnly) || stream.write(sourceBytes) != sourceBytes.size() || !stream.flush())
            error = QStringLiteral("Could not prepare the source file for saving.");
    } else {
        const int result = session_->engine->Save(engineOutput.toStdWString(), engineFormat.toStdWString());
        const bool converted = result == 0 && (format != "xls" || convertXls(engineOutput, output));
        if (!converted || !supportedOutput(output, format))
            error = QStringLiteral("Euro-Office could not produce a valid %1 file.").arg(format.toUpper());
    }
    if (error.isEmpty()) {
        if (copy) {
            writeNewFile(output, target, &error);
        } else if (replaceOriginal(output, target, session_->original, &error) && session_->source) {
            session_->source->originalBytes = std::move(sourceBytes);
            session_->source->savedText = session_->source->text;
        }
    }

    // The engine marks its document saved as soon as it writes the staging file.
    // Keep the app dirty whenever that file did not reach the user's original.
    session_->pendingWrite = wasModified && (copy || !error.isEmpty());
    refresh();
    if (!error.isEmpty()) {
        fail(error);
    } else {
        emit operationFinished(copy ? QStringLiteral("Saved %1").arg(destination) : QStringLiteral("Saved"), false);
        emit fileSaved(target);
    }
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
    if (session_->format == "pdf" && !session_->state.value("modified").toBool()) {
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
    bool exported = false;
    if (session_->source) {
        QTextDocument text;
        if (session_->format == "md" || session_->format == "markdown") {
            text.setHtml(session_->source->preview);
        } else {
            text.setDefaultFont(QFont(QStringLiteral("monospace"), 10));
            text.setPlainText(session_->source->text);
        }
        QPdfWriter writer(output);
        writer.setTitle(QFileInfo(session_->path).fileName());
        text.print(&writer);
        exported = true;
    } else if (session_->engine) {
        session_->pendingWrite = session_->state.value("modified").toBool();
        exported = session_->engine->Save(output.toStdWString(), L"pdf") == 0;
        refresh();
    }

    if (!exported || !supportedOutput(output, "pdf")) {
        fail(QStringLiteral("OfficeFish could not prepare a PDF to print."));
        return;
    }
    job.setAutoRemove(false);
    emit operationFinished({}, false);
    emit printReady(output);
}
