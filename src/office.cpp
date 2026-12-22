#include "office.h"
#include "documentworker.h"
#include "localfile.h"
#include "sourcefile.h"

#include <QDir>
#include <QFileInfo>
#include <QMutexLocker>
#include <QSettings>
#include <QStandardPaths>


namespace {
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
    const QString preferences = recentSettingsFile();
    if (!preferences.isEmpty()) {
        QSettings settings(preferences, QSettings::IniFormat);
        const QString key = QStringLiteral("recentFiles");
        recentPaths_ = (settings.contains(key) ? settings.value(key) : QSettings().value(key)).toStringList().mid(0, 16);
        recentPaths_.removeDuplicates();
        if (!settings.contains(key) && !recentPaths_.isEmpty())
            persistRecentFiles();
    }
    worker_->moveToThread(&thread_);
    connect(&thread_, &QThread::finished, worker_, &QObject::deleteLater);
    connect(this, &Office::openRequested, worker_, &DocumentWorker::open);
    connect(this, &Office::closeRequested, worker_, &DocumentWorker::close);
    connect(this, &Office::editRequested, worker_, &DocumentWorker::edit);
    connect(this, &Office::pageRequested, worker_, &DocumentWorker::selectPage);
    connect(this, &Office::renderRequested, worker_, &DocumentWorker::render);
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
        if (state.value("sessionId") != document_.value("sessionId")
                || state.value("activeSheet") != document_.value("activeSheet"))
            resetTiles();
        if (newFile && !state.isEmpty())
            rememberFile(state.value("path").toString());
        document_ = state;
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
    connect(worker_, &DocumentWorker::backgroundError, this, [this](const QString &message) {
        emit notice(message, true);
    });
    connect(worker_, &DocumentWorker::rendered, this, [this](int token, const QRect &area, const QImage &image) {
        const RenderRequest request = rendering_;
        rendering_ = {};
        if (token == request.token && request.revision == revision_ && visiblePages_.contains(request.page)
                && !image.isNull()) {
            const QString id = QString::number(token);
            const auto old = rendered_.constFind(request.page);
            if (old != rendered_.constEnd())
                provider_->removeFrame(QString::number(old->token));
            provider_->setFrame(id, image);
            rendered_.insert(request.page, request);
            tiles_.insert(QString::number(request.page), QVariantMap{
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
    QMetaObject::invokeMethod(worker_, "shutdown", Qt::BlockingQueuedConnection);
    thread_.quit();
    thread_.wait();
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
        files.append(QVariantMap{{"name", info.fileName()}, {"path", path}, {"folder", info.absolutePath()}});
    }
    return files;
}

void Office::rememberFile(const QString &path)
{
    recentPaths_.removeAll(path);
    recentPaths_.prepend(path);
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
    settings.sync();
}

void Office::open(const QString &path)
{
    if (busy_ || !document_.isEmpty())
        return;
    const QString localPath = localFilePath(path);
    if (localPath.isEmpty()) {
        emit notice(QStringLiteral("Choose a supported local document."), true);
        return;
    }
    beginOperation();
    emit openRequested(localPath);
}

void Office::close()
{
    if (busy_)
        return;
    beginOperation();
    emit closeRequested();
}

void Office::edit(const QString &command, const QVariantList &arguments)
{
    if (busy_ || document_.isEmpty())
        return;
    beginOperation();
    emit editRequested(command, arguments);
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

void Office::requestTiles(const QVariantList &viewport)
{
    QSet<int> requested;
    pending_.clear();
    for (const QVariant &value : viewport) {
        const QVariantMap tile = value.toMap();
        const int page = tile.value("page", -1).toInt();
        const QSize size = tile.value("size").toSize();
        const QRect area = tile.value("area").toRect().intersected(QRect(QPoint(), size));
        if (page < 0 || page >= document_.value("pageCount").toInt() || !area.isValid() || requested.contains(page))
            continue;
        requested.insert(page);
        const auto matches = [&](const RenderRequest &item) {
            return item.token && item.page == page && item.revision == revision_
                && item.size == size && item.area.contains(area);
        };
        if (!matches(rendered_.value(page)) && !matches(rendering_))
            pending_.enqueue({++frameToken_, page, revision_, size, area});
    }

    bool removed = false;
    for (auto it = rendered_.begin(); it != rendered_.end();) {
        if (requested.contains(it.key())) {
            ++it;
        } else {
            provider_->removeFrame(QString::number(it->token));
            tiles_.remove(QString::number(it.key()));
            it = rendered_.erase(it);
            removed = true;
        }
    }
    visiblePages_ = requested;
    if (removed)
        emit tilesChanged();
    dispatchFrame();
}

void Office::dispatchFrame()
{
    if (rendering_.token || pending_.isEmpty())
        return;
    rendering_ = pending_.dequeue();
    emit renderRequested(rendering_.token, rendering_.page, rendering_.size, rendering_.area);
}

void Office::resetTiles()
{
    visiblePages_.clear();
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
    if (text.toUtf8().size() > SourceFile::MaxBytes || text.contains(QChar(0))) {
        emit notice(QStringLiteral("Source files can contain up to 2 MiB of UTF-8 text."), true);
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

void Office::saveCopy(const QString &name, const QVariant &sourceDraft)
{
    if (busy_ || document_.isEmpty())
        return;
    const QString clean = name.trimmed();
    if (!validFileName(clean, document_.value("saveFormat").toString())) {
        emit notice(QStringLiteral("Enter a filename ending in .%1.").arg(document_.value("saveFormat").toString()), true);
        return;
    }
    if (!syncSourceDraft(sourceDraft))
        return;
    beginOperation();
    emit saveRequested(clean, true);
}

void Office::renameDocument(const QString &name)
{
    if (busy_ || document_.isEmpty())
        return;
    const QString clean = name.trimmed();
    const QString extension = document_.value("format").toString();
    if (!validFileName(clean, extension)) {
        emit notice(QStringLiteral("Enter a filename ending in .%1.").arg(extension), true);
        return;
    }
    beginOperation();
    emit renameRequested(clean);
}

void Office::printDocument(const QVariant &sourceDraft)
{
    if (busy_ || document_.isEmpty() || !syncSourceDraft(sourceDraft))
        return;
    beginOperation();
    emit printRequested();
}
