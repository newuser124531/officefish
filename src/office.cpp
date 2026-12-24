#include "office.h"
#include "openattempt.h"

#include <QDateTime>
#include "documentworker.h"
#include "recovery.h"
#include "localfile.h"
#include "formats.h"
#include "delimited.h"
#include "textencoding.h"
#include "configsyntax.h"
#include "sourcefile.h"

#include <QFile>
#include <QClipboard>
#include <QGuiApplication>
#include <QUrl>

#include <QCryptographicHash>

#include <QDir>
#include <QDirIterator>
#include <QFileInfo>
#include <QMutexLocker>
#include <QMimeData>
#include <QSettings>
#include <QStandardPaths>


namespace {
const char SelectionClipboard[] = "application/x-officefish-selection-token";
const char WorksheetClipboard[] = "application/x-officefish-worksheet-token";
QString recentSettingsFile()
{
    const QString directory = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    if (directory.isEmpty() || !QDir().mkpath(directory))
        return {};
    return QDir(directory).filePath(QStringLiteral("recent-files.ini"));
}

bool validFileName(const QString &name, const QString &extension)
{
    return !name.isEmpty() && name == QFileInfo(name).fileName() && name != "." && name != ".."
        && !name.contains(QChar(0)) && !name.contains(QLatin1Char('\n')) && !name.contains(QLatin1Char('\r'))
        && QFileInfo(name).suffix().toLower() == extension;
}

QString readingKey(const QString &path)
{
    return QStringLiteral("positions/") + QString::fromLatin1(
        QCryptographicHash::hash(path.toUtf8(), QCryptographicHash::Sha256).toHex());
}

bool exportAllowed(const QString &id, const QString &format)
{
    return formatForSuffix(id).exports.contains(format);
}

}

FrameProvider::FrameProvider() : QQuickImageProvider(QQuickImageProvider::Image) {}

QImage FrameProvider::requestImage(const QString &id, QSize *size, const QSize &)
{
    QMutexLocker lock(&mutex_);
    const QImage image = images_.value(id);
    if (size)
        *size = image.size();
    return image;
}

void FrameProvider::setFrame(const QString &id, const QImage &image)
{
    QMutexLocker lock(&mutex_);
    images_.insert(id, image);
}

void FrameProvider::removeFrame(const QString &id)
{
    QMutexLocker lock(&mutex_);
    images_.remove(id);
}

Office::Office(FrameProvider *provider, QObject *parent)
    : QObject(parent), provider_(provider), worker_(new DocumentWorker)
{
    interruptedOpen_ = OpenAttempt::recover();
    const QString preferences = recentSettingsFile();
    if (!preferences.isEmpty()) {
        QSettings settings(preferences, QSettings::IniFormat);
        const QString key = QStringLiteral("recentFiles");
        recentPaths_ = (settings.contains(key) ? settings.value(key) : QSettings().value(key)).toStringList().mid(0, 16);
        recentPaths_.removeDuplicates();
        recentTimes_ = settings.value(QStringLiteral("recentTimes")).toMap();
        if (!settings.contains(key) && !recentPaths_.isEmpty())
            persistRecentFiles();
    }
    worker_->moveToThread(&thread_);
    connect(&thread_, &QThread::finished, worker_, &QObject::deleteLater);
    connect(this, &Office::openRequested, worker_, &DocumentWorker::open);
    connect(worker_, &DocumentWorker::conversionChanged, this, [this](unsigned int id) {
        conversionId_ = id;
        emit conversionActiveChanged();
    });
    connect(this, &Office::recoveryCopyRequested, worker_, &DocumentWorker::copyRecovery);
    connect(worker_, &DocumentWorker::recoveryChanged, this, &Office::recoveryFilesChanged);
    connect(worker_, &DocumentWorker::clipboardText, this, [](const QString &text) {
        if (auto *clipboard = QGuiApplication::clipboard())
            clipboard->setText(text);
    });
    connect(worker_, &DocumentWorker::worksheetCopied, this, [this](const QString &text, const QString &token) {
        auto *clipboard = QGuiApplication::clipboard();
        if (!clipboard)
            return;
        auto *data = new QMimeData;
        data->setText(text);
        if (!token.isEmpty())
            data->setData(WorksheetClipboard, token.toUtf8());
        clipboardWorksheetSession_ = document_.value("sessionId").toString();
        clipboard->setMimeData(data);
    });
    connect(worker_, &DocumentWorker::selectionCopied, this, [this](const QString &text, const QString &token) {
        auto *clipboard = QGuiApplication::clipboard();
        if (!clipboard)
            return;
        auto *data = new QMimeData;
        if (!text.isEmpty())
            data->setText(text);
        if (!token.isEmpty())
            data->setData(SelectionClipboard, token.toUtf8());
        clipboardSelectionSession_ = document_.value("sessionId").toString();
        clipboard->setMimeData(data);
    });
    if (auto *clipboard = QGuiApplication::clipboard())
        connect(clipboard, &QClipboard::dataChanged, this, &Office::clipboardChanged);
    connect(worker_, &DocumentWorker::viewNavigation, this, &Office::viewNavigation);
    connect(worker_, &DocumentWorker::externalLink, this, [this](const QString &address) {
        const QUrl url(address, QUrl::StrictMode);
        const QString scheme = url.scheme().toLower();
        const bool web = (scheme == "https" || scheme == "http") && !url.host().isEmpty();
        const bool mail = scheme == "mailto" && url.path().contains('@') && !url.path().contains('\r') && !url.path().contains('\n');
        if (url.isValid() && url.userInfo().isEmpty() && (web || mail))
            emit externalLink(url.toString(QUrl::FullyEncoded));
        else
            emit notice(QStringLiteral("The document link uses an unsupported address."), true);
    });
    connect(this, &Office::createRequested, worker_, &DocumentWorker::create);
    connect(this, &Office::exportRequested, worker_, &DocumentWorker::exportFile);
    connect(worker_, &DocumentWorker::passwordNeeded, this, &Office::passwordNeeded);
    connect(worker_, &DocumentWorker::fileExported, this, &Office::fileExported);
    connect(this, &Office::closeRequested, worker_, &DocumentWorker::close);
    connect(this, &Office::editRequested, worker_, &DocumentWorker::edit);
    connect(this, &Office::pageRequested, worker_, &DocumentWorker::selectPage);
    connect(this, &Office::renderRequested, worker_, &DocumentWorker::render);
    connect(this, &Office::thumbnailRequested, worker_, &DocumentWorker::thumbnail);
    connect(worker_, &DocumentWorker::thumbnailRendered, this, [this](const QString &session, int page, const QImage &image) {
        if (session != document_.value("sessionId").toString())
            return;
        thumbnailPending_.remove(page);
        if (image.isNull())
            return;
        if (thumbnailOrder_.size() == 24) {
            const QString oldest = QString::number(thumbnailOrder_.dequeue());
            provider_->removeFrame(thumbnails_.take(oldest).toString());
        }
        const QString key = QString::number(page);
        const QString frame = QStringLiteral("slide-%1-%2").arg(revision_).arg(page);
        thumbnailOrder_.enqueue(page);
        thumbnails_.insert(key, frame);
        provider_->setFrame(frame, image);
        emit thumbnailsChanged();
    });
    connect(this, &Office::saveRequested, worker_, &DocumentWorker::save);
    connect(this, &Office::renameRequested, worker_, &DocumentWorker::renameDocument);
    connect(this, &Office::printRequested, worker_, &DocumentWorker::preparePrint);
    connect(worker_, &DocumentWorker::fileRenamed, this, [this](const QString &oldPath) {
        recentPaths_.removeAll(oldPath);
    });
    connect(worker_, &DocumentWorker::printReady, this, &Office::printReady);
    // The engine publishes state on the worker thread. Update the QML-facing cache here.
    connect(worker_, &DocumentWorker::stateChanged, this, [this](const QVariantMap &state, bool redraw) {
        const bool newFile = state.value("path") != document_.value("path");
        const bool changedSession = state.value("sessionId") != document_.value("sessionId");
        if (changedSession
                || state.value("activeSheet") != document_.value("activeSheet"))
            resetTiles();
        if (newFile && !state.isEmpty() && !state.value("example").toBool())
            rememberFile(state.value("path").toString());
        const auto previewKey = [](const QVariantMap &document) {
            return document.value("details").toMap().value("previewRevision");
        };
        const bool resetPreviews = changedSession || previewKey(state) != previewKey(document_);
        const auto dirty = state.value("dirtyPreviewPages").toStringList();
        bool previewsChanged = resetPreviews;
        if (changedSession)
            lastFrameMilliseconds_ = -1;
        if (resetPreviews) {
            for (const auto &frame : thumbnails_)
                provider_->removeFrame(frame.toString());
            thumbnails_.clear();
            thumbnailOrder_.clear();
            thumbnailPending_.clear();
        } else if (!dirty.isEmpty()) {
            for (const QString &page : dirty) {
                auto frame = thumbnails_.find(page);
                if (frame == thumbnails_.end())
                    continue;
                provider_->removeFrame(frame.value().toString());
                thumbnails_.erase(frame);
                thumbnailOrder_.removeAll(page.toInt());
                previewsChanged = true;
            }
        }
        document_ = state;
        if (previewsChanged)
            emit thumbnailsChanged();
        if (changedSession && !state.isEmpty()) {
            const QString settingsPath = recentSettingsFile();
            const QString path = state.value("path").toString();
            if (!settingsPath.isEmpty()) {
                QSettings settings(settingsPath, QSettings::IniFormat);
                auto options = openingOptions_;
                if (!options.contains("recoveryId"))
                    settings.setValue(QStringLiteral("open/") + readingKey(path), options);
            }
        }
        if (redraw)
            ++revision_;
        emit documentChanged();
        if (redraw)
            emit revisionChanged();
    });
    connect(worker_, &DocumentWorker::operationFinished, this, [this](const QString &message, bool error) {
        if (!message.isEmpty())
            emit notice(message, error);
        if (operations_.isEmpty())
            return;
        const bool foreground = operations_.dequeue();
        if (operations_.isEmpty())
            emit operationPendingChanged();
        if (foreground) {
            setBusy(false);
            emit operationCompleted(error);
        }
    });
    connect(worker_, &DocumentWorker::fileSaved, this, &Office::fileSaved);
    connect(worker_, &DocumentWorker::fileCreated, this, &Office::fileCreated);
    connect(worker_, &DocumentWorker::backgroundError, this, [this](const QString &message) {
        emit notice(message, true);
    });
    connect(worker_, &DocumentWorker::rendered, this, [this](int token, const QRect &area, const QImage &image) {
        const RenderRequest request = rendering_;
        rendering_ = {};
        if (token == request.token && request.revision == revision_ && visibleTiles_.contains(request.key)
                && !image.isNull()) {
            lastFrameMilliseconds_ = frameClock_.elapsed();
            const QString id = QString::number(token);
            const auto old = rendered_.constFind(request.key);
            if (old != rendered_.constEnd())
                provider_->removeFrame(QString::number(old->token));
            provider_->setFrame(id, image);
            rendered_.insert(request.key, request);
            tiles_.insert(request.key, QVariantMap{
                {"id", id}, {"area", area}, {"size", request.size}
            });
            emit tilesChanged();
        }
        dispatchFrame();
    });
    thread_.start();
}

Office::~Office()
{
    worker_->stopConversions();
    QMetaObject::invokeMethod(worker_, "shutdown", Qt::BlockingQueuedConnection);
    thread_.quit();
    thread_.wait();
}

void Office::cancelConversion()
{
    if (conversionId_)
        worker_->cancelConversion(conversionId_);
}

void Office::setBusy(bool value)
{
    if (value == busy_)
        return;
    busy_ = value;
    emit busyChanged();
}

void Office::beginOperation(bool foreground)
{
    const bool wasIdle = operations_.isEmpty();
    operations_.enqueue(foreground);
    if (wasIdle)
        emit operationPendingChanged();
    if (foreground)
        setBusy(true);
}

QVariantList Office::recentFiles() const
{
    QVariantList files;
    files.reserve(recentPaths_.size());
    for (const QString &path : recentPaths_) {
        const QFileInfo info(path);
        files.append(QVariantMap{{"name", info.fileName()}, {"path", path}, {"folder", info.absolutePath()},
            {"missing", !info.isFile()}, {"opened", recentTimes_.value(path)}});
    }
    return files;
}

void Office::removeRecentFile(const QString &path)
{
    if (recentPaths_.removeAll(path)) {
        persistRecentFiles();
        emit recentFilesChanged();
    }
}

QVariantList Office::recoveryFiles() const
{
    return RecoveryStore(RecoveryStore::directory()).entries();
}

void Office::discardRecovery(const QString &id)
{
    discardRecoveryDrafts({id});
}

void Office::discardRecoveryDrafts(const QStringList &ids)
{
    if (busy_ || !document_.isEmpty() || ids.isEmpty())
        return;
    RecoveryStore store(RecoveryStore::directory());
    int removed = 0;
    for (const QString &id : ids) {
        if (store.discard(id))
            ++removed;
    }
    if (removed)
        emit recoveryFilesChanged();
    if (removed != ids.size())
        emit notice(QStringLiteral("Some recovery drafts could not be removed."), true);
}

void Office::copyRecovery(const QString &id, const QString &folder, const QString &name)
{
    if (busy_ || !document_.isEmpty())
        return;
    const auto draft = RecoveryStore(RecoveryStore::directory()).entry(id);
    if (!draft.valid() || !QDir::isAbsolutePath(folder) || !validFileName(name, draft.format)) {
        emit notice(QStringLiteral("Choose a folder and a filename with the draft's extension."), true);
        return;
    }
    beginOperation();
    emit recoveryCopyRequested(id, QDir(folder).filePath(name));
}

void Office::rememberFile(const QString &path)
{
    recentPaths_.removeAll(path);
    recentPaths_.prepend(path);
    recentTimes_.insert(path, QDateTime::currentDateTime());
    recentPaths_ = recentPaths_.mid(0, 16);
    persistRecentFiles();
    emit recentFilesChanged();
}

void Office::clearRecentFiles()
{
    recentPaths_.clear();
    persistRecentFiles();
    emit recentFilesChanged();
}

void Office::persistRecentFiles()
{
    const QString file = recentSettingsFile();
    if (file.isEmpty())
        return;
    QSettings settings(file, QSettings::IniFormat);
    settings.setValue(QStringLiteral("recentFiles"), recentPaths_);
    QVariantMap retained;
    for (const QString &path : recentPaths_) {
        if (recentTimes_.contains(path))
            retained.insert(path, recentTimes_.value(path));
    }
    recentTimes_.swap(retained);
    settings.setValue(QStringLiteral("recentTimes"), recentTimes_);
    settings.sync();
}

void Office::open(const QString &path, const QVariantMap &options, const QString &password)
{
    if (busy_ || !document_.isEmpty())
        return;
    const QString localPath = canonicalLocalPath(path);
    if (localPath.isEmpty()) {
        emit notice(QStringLiteral("Choose a supported local document."), true);
        return;
    }
    openingOptions_ = options;
    beginOperation();
    emit openRequested(localPath, options, password);
}

QString Office::canonicalLocalPath(const QString &argument) const
{
    const QString local = localFilePath(argument);
    if (local.isEmpty())
        return {};
    const QString canonical = QFileInfo(local).canonicalFilePath();
    return canonical.isEmpty() ? local : canonical;
}

QVariantList Office::newFormats() const
{
    return creationFormats();
}

QVariantMap Office::preferredOpenOptions(const QString &path) const
{
    const QString file = QFileInfo(localFilePath(path)).canonicalFilePath();
    const QString settingsPath = recentSettingsFile();
    if (file.isEmpty() || settingsPath.isEmpty())
        return {};
    return QSettings(settingsPath, QSettings::IniFormat).value(QStringLiteral("open/") + readingKey(file)).toMap();
}

QVariantMap Office::describeFile(const QString &path) const
{
    QString error;
    const auto format = detectFormat(localFilePath(path), &error);
    const QString delimiter = format.id == "tsv" ? QStringLiteral("\t") : format.id == "psv" ? QStringLiteral("|") : QString();
    return {{"id", format.id}, {"table", format.delimited()}, {"delimiter", delimiter}, {"error", error},
            {"mimeType", format.mimeTypes.value(0)}, {"editable", !format.save.isEmpty()},
            {"template", reusableTemplateFormat(format.id) && formatForSuffix(QFileInfo(path).suffix()).id == format.id}};
}

QVariantList Office::examples() const
{
    const QDir folder(QStringLiteral(OFFICEFISH_EXAMPLE_DIR));
    const QList<QPair<QString, QString>> files = {
        {"p0-layout.docx", "A document with headings and a table"},
        {"p0-workbook.xlsx", "A workbook with data and a chart"},
        {"slide-deck.pptx", "A presentation with speaker notes"},
        {"rotated-form.pdf", "A fillable PDF with rotated pages"},
        {"format-sample.xps", "A two-page XPS document"},
        {"outline-sample.djvu", "A DjVu document with an outline"}
    };
    QVariantList result;
    for (const auto &file : files)
        if (QFileInfo(folder.filePath(file.first)).isReadable())
            result.append(QVariantMap{{"name", file.first}, {"title", file.second}, {"path", folder.filePath(file.first)}});
    return result;
}

QVariantMap Office::fileDetails() const
{
    const QFileInfo file(document_.value("path").toString());
    qint64 memoryKiB = -1;
    QFile process(QStringLiteral("/proc/self/status"));
    if (process.open(QIODevice::ReadOnly)) {
        for (const auto &line : process.readAll().split('\n')) {
            if (line.startsWith("VmRSS:")) {
                bool ok = false;
                const auto value = line.mid(6).simplified().split(' ').value(0).toLongLong(&ok);
                if (ok)
                    memoryKiB = value;
                break;
            }
        }
    }
    return {{"sizeKiB", double(file.size()) / 1024}, {"openMs", document_.value("openMilliseconds")},
            {"tileMs", lastFrameMilliseconds_}, {"memoryKiB", memoryKiB}, {"tiles", tiles_.size()}};
}

QVariantList Office::licenceFiles() const
{
    const QDir directory(QStringLiteral(OFFICEFISH_NOTICE_DIR));
    QDirIterator entries(directory.absolutePath(), QDir::Files | QDir::Readable | QDir::NoSymLinks,
                         QDirIterator::Subdirectories);
    QStringList names;
    while (entries.hasNext())
        names.append(directory.relativeFilePath(entries.next()));
    names.sort(Qt::CaseInsensitive);
    QVariantList list;
    for (const QString &name : names)
        list.append(name);
    return list;
}

QString Office::licenceText(const QString &name) const
{
    const QDir directory(QStringLiteral(OFFICEFISH_NOTICE_DIR));
    const QString root = directory.canonicalPath();
    const auto fileInfo = QFileInfo(directory.filePath(name));
    const QString path = fileInfo.canonicalFilePath();
    QFile file(path);
    if (root.isEmpty() || !path.startsWith(root + '/') || !fileInfo.isFile() || !file.open(QIODevice::ReadOnly))
        return QStringLiteral("This licence notice could not be read.");
    return QString::fromUtf8(file.readAll());
}

QVariantMap Office::tablePreview(const QString &path, const QVariantMap &options) const
{
    return previewTable(localFilePath(path), options);
}

QVariantList Office::grammars() const
{
    return sourceGrammars();
}

QString Office::formattedJson(const QString &text) const
{
    return text.size() <= 512 * 1024 ? indentJson(text) : text;
}

QVariantMap Office::textPreview(const QString &path, const QString &codec) const
{
    QFile file(canonicalLocalPath(path));
    if (!QFileInfo(file).isFile() || !file.open(QIODevice::ReadOnly))
        return {{"error", QStringLiteral("Cannot read this text file.")}};
    const QByteArray bytes = file.read(4096);
    if (file.error() != QFileDevice::NoError)
        return {{"error", file.errorString()}};
    TextEncoding encoding;
    QString text;
    if (!encoding.decode(bytes, codec.toLatin1(), &text, !file.atEnd()))
        return {{"error", QStringLiteral("This sample cannot be decoded using the selected encoding.")}};
    return {{"text", text.left(480)}, {"encoding", QString::fromLatin1(encoding.name)},
            {"sampled", !file.atEnd() || text.size() > 480}};
}

QString Office::defaultFolder() const
{
    const QString documents = QStandardPaths::writableLocation(QStandardPaths::DocumentsLocation);
    return QFileInfo(documents).isDir() ? documents : QDir::homePath();
}

QString Office::containingFolder(const QString &path) const
{
    return QFileInfo(path).absolutePath();
}

QString Office::parentFolder(const QString &path) const
{
    QDir directory(path);
    directory.cdUp();
    return directory.absolutePath();
}

QVariantList Office::folders(const QString &path) const
{
    QVariantList list;
    const QDir folder(path);
    for (const QFileInfo &entry : folder.entryInfoList(QDir::Dirs | QDir::NoDotAndDotDot,
                                                       QDir::Name | QDir::IgnoreCase))
        list.append(QVariantMap{{"name", entry.fileName()}, {"path", entry.absoluteFilePath()}});
    return list;
}

bool Office::fileExists(const QString &folder, const QString &name) const
{
    const QFileInfo target(QDir(folder).filePath(name));
    return target.exists() || target.isSymLink();
}

void Office::createFile(const QString &folder, const QString &name, const QString &format,
                        bool replace, const QString &templatePath)
{
    if (busy_)
        return;
    if (!document_.isEmpty()) {
        emit notice(QStringLiteral("Close the open document before creating a new one."), true);
        return;
    }
    const QString directory = QFileInfo(folder).canonicalFilePath();
    if (!QDir::isAbsolutePath(folder) || directory.isEmpty() || !QFileInfo(directory).isDir()) {
        emit notice(QStringLiteral("Choose an accessible folder for the new document."), true);
        return;
    }
    const QString extension = QFileInfo(name).suffix().toLower();
    const auto type = formatForSuffix(extension);
    if (!validFileName(name, extension)
            || (format == "custom" ? (type.valid() && !type.source())
                                  : (type.id != format || !type.create))) {
        emit notice(QStringLiteral("Enter a valid filename for the selected format."), true);
        return;
    }
    const QString original = templatePath.isEmpty() ? QString() : canonicalLocalPath(templatePath);
    if (!templatePath.isEmpty() && (replace || original.isEmpty() || !reusableTemplateFormat(format))) {
        emit notice(QStringLiteral("Choose a readable template and a new filename."), true);
        return;
    }
    beginOperation();
    emit createRequested(QDir(directory).filePath(name), format, replace, original);
}

QVariantList Office::exportFormats() const
{
    QVariantList result;
    const auto id = document_.value("formatId").toString();
    const QList<QPair<QString, QString>> options = {
        {"pdf", "PDF"}, {"handout", "Handout (four slides per PDF page)"}, {"png", "Current page or slide as PNG"},
        {"docx", "Word document (DOCX)"}, {"rtf", "Rich text (RTF)"},
        {"odt", "OpenDocument text (ODT)"}, {"xlsx", "Excel workbook (XLSX)"},
        {"ods", "OpenDocument spreadsheet (ODS)"}, {"csv", "Table as CSV"},
        {"tsv", "Table as TSV"}, {"txt", document_.value("kind").toString() == "slide" ? "Speaker notes (TXT)" : "UTF-8 text"},
        {"html", "Formatted HTML"}, {"pptx", "PowerPoint presentation (PPTX)"}, {"odp", "OpenDocument presentation (ODP)"}
    };
    for (const auto &option : options)
        if (exportAllowed(id, option.first)
                && (!document_.value("protectedFile").toBool()
                    || (id != "pdf" && option.first != "rtf" && option.first != "txt")
                    || option.first == "pdf"))
            result.append(QVariantMap{{"id", option.first}, {"label", option.second},
                {"suffix", option.first == "handout" ? QStringLiteral("pdf") : option.first}});
    return result;
}

void Office::exportFile(const QString &folder, const QString &name, const QString &format, int first, int last,
                        const QVariant &draft)
{
    if (busy_ || document_.isEmpty())
        return;
    const QString suffix = format == "handout" ? QStringLiteral("pdf") : format;
    if (!QDir::isAbsolutePath(folder) || !validFileName(name, suffix)
            || !exportAllowed(document_.value("formatId").toString(), format)) {
        emit notice(QStringLiteral("Choose a valid filename and export format."), true);
        return;
    }
    if (!syncSourceDraft(draft))
        return;
    beginOperation();
    emit exportRequested(QDir(folder).filePath(name), format, first, last);
}

QVariantMap Office::readingPosition(const QString &path) const
{
    const QString settingsPath = recentSettingsFile();
    if (settingsPath.isEmpty() || path.isEmpty())
        return {};
    return QSettings(settingsPath, QSettings::IniFormat).value(readingKey(path)).toMap();
}

void Office::saveReadingPosition(const QString &path, const QVariantMap &position)
{
    if (path.isEmpty() || position.isEmpty())
        return;
    const QString settingsPath = recentSettingsFile();
    if (!settingsPath.isEmpty()) {
        QSettings settings(settingsPath, QSettings::IniFormat);
        settings.setValue(readingKey(path), position);
    }
}

void Office::close(bool discard)
{
    if (busy_)
        return;
    beginOperation();
    emit closeRequested(discard);
}

QString Office::prepareCameraPhoto()
{
    if (busy())
        return {};
    cameraWorkspace_.reset(new QTemporaryDir);
    if (!cameraWorkspace_->isValid()) {
        emit notice(QStringLiteral("Could not create a private camera workspace."), true);
        return {};
    }
    return QDir(cameraWorkspace_->path()).filePath(QStringLiteral("photo.jpg"));
}

void Office::insertCameraPhoto(const QString &path, int page)
{
    const QFileInfo photo(path);
    const QString directory = cameraWorkspace_ ? QFileInfo(cameraWorkspace_->path()).canonicalFilePath() : QString();
    if (directory.isEmpty() || photo.isSymLink() || !photo.isFile()
            || photo.canonicalFilePath() != QDir(directory).filePath(QStringLiteral("photo.jpg"))) {
        emit notice(QStringLiteral("The camera did not save a photo in the app workspace."), true);
        return;
    }
    edit(QStringLiteral("insertPicture"), {photo.canonicalFilePath(), page});
}

void Office::edit(const QString &command, const QVariantList &arguments)
{
    if (busy_ || document_.isEmpty())
        return;
    beginOperation();
    emit editRequested(command, arguments);
}

bool Office::clipboardTextAvailable() const
{
    const auto *clipboard = QGuiApplication::clipboard();
    return clipboard && clipboard->mimeData() && clipboard->mimeData()->hasText();
}

bool Office::selectionClipboardAvailable() const
{
    const auto *clipboard = QGuiApplication::clipboard();
    return clipboard && clipboard->mimeData() && clipboard->mimeData()->hasFormat(SelectionClipboard)
        && !clipboardSelectionSession_.isEmpty() && clipboardSelectionSession_ == document_.value("sessionId").toString();
}

void Office::pasteEditorSelection()
{
    if (busy_ || document_.value("readOnly").toBool())
        return;
    const auto *clipboard = QGuiApplication::clipboard();
    const auto *data = clipboard ? clipboard->mimeData() : nullptr;
    if (!data)
        return;
    if (selectionClipboardAvailable())
        edit("pasteEditorSelection", {data->text(), QString::fromUtf8(data->data(SelectionClipboard))});
    else if (document_.value("kind") == "sheet")
        pasteWorksheet("all");
    else
        pasteDocumentText();
}

bool Office::worksheetClipboardAvailable() const
{
    const auto *clipboard = QGuiApplication::clipboard();
    return clipboard && clipboard->mimeData() && clipboard->mimeData()->hasFormat(WorksheetClipboard)
        && !clipboardWorksheetSession_.isEmpty() && clipboardWorksheetSession_ == document_.value("sessionId").toString();
}

void Office::pasteWorksheet(const QString &mode)
{
    if (busy_ || document_.value("kind") != "sheet")
        return;
    auto *clipboard = QGuiApplication::clipboard();
    const auto *data = clipboard ? clipboard->mimeData() : nullptr;
    if (!data || (!data->hasText() && !worksheetClipboardAvailable()))
        return;
    const QString token = worksheetClipboardAvailable() ? QString::fromUtf8(data->data(WorksheetClipboard)) : QString();
    edit("pasteWorksheet", {mode, data->text(), token});
}

void Office::pasteDocumentText()
{
    if (busy_ || document_.value("readOnly").toBool())
        return;
    const QString kind = document_.value("kind").toString();
    const bool pdfInput = kind == "pdf" && (document_.value("pdfTextBox").toBool()
        || document_.value("pdfField").toMap().value("text").toBool());
    if (kind != "word" && kind != "slide" && !pdfInput)
        return;
    const auto *clipboard = QGuiApplication::clipboard();
    const QString text = clipboard ? clipboard->text() : QString();
    if (!text.isEmpty())
        edit(kind == "word" ? QStringLiteral("pasteDocumentText") : QStringLiteral("typeText"), {text});
}

void Office::input(const QString &command, const QVariantList &arguments)
{
    if (busy_ || document_.isEmpty())
        return;
    beginOperation(false);
    emit editRequested(command, arguments);
}

void Office::synchronizeInput()
{
    edit(QStringLiteral("synchronizeInput"));
}

void Office::page(int index)
{
    if (!busy_ && index >= 0 && index < document_.value("pageCount").toInt()) {
        beginOperation();
        emit pageRequested(index);
    }
}

void Office::requestThumbnail(int page)
{
    const auto kind = document_.value("kind").toString();
    const auto styles = document_.value("details").toMap().value("stylePreviews").toList();
    const bool supported = page < 0 ? -1 - page < styles.size()
        : (kind == "slide" || kind == "pdf") && page < document_.value("pageCount").toInt();
    if (!supported || thumbnails_.contains(QString::number(page)) || thumbnailPending_.contains(page))
        return;
    thumbnailPending_.insert(page);
    emit thumbnailRequested(document_.value("sessionId").toString(), page);
}

void Office::requestTiles(const QVariantList &viewport)
{
    QSet<QString> requested;
    pending_.clear();
    for (const QVariant &value : viewport) {
        const QVariantMap tile = value.toMap();
        const int page = tile.value("page", -1).toInt();
        const QString key = tile.value("key", QString::number(page)).toString();
        const QSize size = tile.value("size").toSize();
        const QRect area = tile.value("area").toRect().intersected(QRect(QPoint(), size));
        if (page < 0 || page >= document_.value("pageCount").toInt() || !area.isValid() || key.isEmpty() || requested.contains(key))
            continue;
        requested.insert(key);
        const auto matches = [&](const RenderRequest &item) {
            return item.token && item.key == key && item.page == page && item.revision == revision_
                && item.size == size && item.area.contains(area);
        };
        if (!matches(rendered_.value(key)) && !matches(rendering_))
            pending_.enqueue({++frameToken_, page, revision_, key, size, area});
    }

    bool removed = false;
    for (auto it = rendered_.begin(); it != rendered_.end();) {
        if (requested.contains(it.key())) {
            ++it;
        } else {
            provider_->removeFrame(QString::number(it->token));
            tiles_.remove(it.key());
            it = rendered_.erase(it);
            removed = true;
        }
    }
    visibleTiles_ = requested;
    if (removed)
        emit tilesChanged();
    dispatchFrame();
}

void Office::dispatchFrame()
{
    if (rendering_.token || pending_.isEmpty())
        return;
    rendering_ = pending_.dequeue();
    frameClock_.start();
    emit renderRequested(rendering_.token, rendering_.page, rendering_.size, rendering_.area);
}

void Office::resetTiles()
{
    visibleTiles_.clear();
    pending_.clear();
    for (const RenderRequest &tile : rendered_)
        provider_->removeFrame(QString::number(tile.token));
    rendered_.clear();
    tiles_.clear();
    emit tilesChanged();
}

bool Office::syncSourceDraft(const QVariant &draft)
{
    if (document_.value("kind") != "source" || !draft.isValid())
        return true;
    const QString text = draft.toString();
    if (text.contains(QChar(0))) {
        emit notice(QStringLiteral("Source text cannot contain NUL characters."), true);
        return false;
    }
    input(QStringLiteral("sourceText"), {text});
    return true;
}

void Office::save(const QVariant &sourceDraft)
{
    if (busy_ || document_.isEmpty())
        return;
    if (!syncSourceDraft(sourceDraft))
        return;
    beginOperation();
    emit saveRequested({}, false);
}

void Office::saveCopy(const QString &folder, const QString &name, const QVariant &sourceDraft)
{
    if (busy_ || document_.isEmpty())
        return;
    const QString clean = name.trimmed();
    const QString suffix = document_.value("saveFormat").toString();
    if (!validFileName(clean, suffix)) {
        emit notice(suffix.isEmpty() ? QStringLiteral("Enter a filename without an extension.")
                                    : QStringLiteral("Enter a filename ending in .%1.").arg(suffix), true);
        return;
    }
    if (!syncSourceDraft(sourceDraft))
        return;
    const QString destination = QFileInfo(folder).canonicalFilePath();
    if (!QDir::isAbsolutePath(folder) || destination.isEmpty() || !QFileInfo(destination).isDir()) {
        emit notice(QStringLiteral("Choose a folder for the copy."), true);
        return;
    }
    beginOperation();
    emit saveRequested(QDir(destination).filePath(clean), true);
}

void Office::renameDocument(const QString &name)
{
    if (busy_ || document_.isEmpty())
        return;
    const QString clean = name.trimmed();
    const QString extension = QFileInfo(document_.value("path").toString()).suffix().toLower();
    if (!validFileName(clean, extension)) {
        emit notice(extension.isEmpty() ? QStringLiteral("Enter a filename without an extension.")
                                       : QStringLiteral("Enter a filename ending in .%1.").arg(extension), true);
        return;
    }
    beginOperation();
    emit renameRequested(clean);
}

bool Office::printDocument(const QVariant &sourceDraft)
{
    if (busy_ || document_.isEmpty() || !syncSourceDraft(sourceDraft))
        return false;
    beginOperation();
    emit printRequested();
    return true;
}
