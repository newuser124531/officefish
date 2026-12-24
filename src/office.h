#pragma once

#include <QImage>
#include <QElapsedTimer>
#include <QHash>
#include <QQueue>
#include <QSet>
#include <QMutex>
#include <QObject>
#include <QQuickImageProvider>
#include <QRect>
#include <QThread>
#include <QTemporaryDir>
#include <memory>
#include <QVariant>

class FrameProvider final : public QQuickImageProvider
{
public:
    FrameProvider();
    QImage requestImage(const QString &id, QSize *size, const QSize &requestedSize) override;
    void setFrame(const QString &id, const QImage &image);
    void removeFrame(const QString &id);

private:
    QMutex mutex_;
    QHash<QString, QImage> images_;
};

class DocumentWorker;

class Office final : public QObject
{
    Q_OBJECT
    Q_PROPERTY(QVariantMap document READ document NOTIFY documentChanged)
    Q_PROPERTY(bool busy READ busy NOTIFY busyChanged)
    Q_PROPERTY(bool conversionActive READ conversionActive NOTIFY conversionActiveChanged)
    Q_PROPERTY(bool operationPending READ operationPending NOTIFY operationPendingChanged)
    Q_PROPERTY(int revision READ revision NOTIFY revisionChanged)
    Q_PROPERTY(QVariantMap tiles READ tiles NOTIFY tilesChanged)
    Q_PROPERTY(QVariantMap thumbnails READ thumbnails NOTIFY thumbnailsChanged)
    Q_PROPERTY(QVariantList recentFiles READ recentFiles NOTIFY recentFilesChanged)
    Q_PROPERTY(QString interruptedOpen READ interruptedOpen CONSTANT)
    Q_PROPERTY(QVariantList recoveryFiles READ recoveryFiles NOTIFY recoveryFilesChanged)
    Q_PROPERTY(bool clipboardTextAvailable READ clipboardTextAvailable NOTIFY clipboardChanged)
    Q_PROPERTY(bool selectionClipboardAvailable READ selectionClipboardAvailable NOTIFY clipboardChanged)
    Q_PROPERTY(bool worksheetClipboardAvailable READ worksheetClipboardAvailable NOTIFY clipboardChanged)

public:
    explicit Office(FrameProvider *provider, QObject *parent = nullptr);
    ~Office() override;
    QVariantMap document() const { return document_; }
    bool busy() const { return busy_; }
    bool conversionActive() const { return conversionId_ != 0; }
    Q_INVOKABLE void cancelConversion();
    bool operationPending() const { return !operations_.isEmpty(); }
    int revision() const { return revision_; }
    QVariantMap tiles() const { return tiles_; }
    QVariantMap thumbnails() const { return thumbnails_; }
    QVariantList recentFiles() const;
    QString interruptedOpen() const { return interruptedOpen_; }
    QVariantList recoveryFiles() const;
    bool clipboardTextAvailable() const;
    bool worksheetClipboardAvailable() const;
    bool selectionClipboardAvailable() const;

    Q_INVOKABLE void open(const QString &path, const QVariantMap &options, const QString &password);
    Q_INVOKABLE QString canonicalLocalPath(const QString &argument) const;
    Q_INVOKABLE QVariantList newFormats() const;
    Q_INVOKABLE QVariantList examples() const;
    Q_INVOKABLE QVariantMap fileDetails() const;
    Q_INVOKABLE QVariantList licenceFiles() const;
    Q_INVOKABLE QString licenceText(const QString &name) const;
    Q_INVOKABLE QVariantList exportFormats() const;
    Q_INVOKABLE QVariantMap preferredOpenOptions(const QString &path) const;
    Q_INVOKABLE QVariantMap describeFile(const QString &path) const;
    Q_INVOKABLE QVariantMap tablePreview(const QString &path, const QVariantMap &options) const;
    Q_INVOKABLE QVariantList grammars() const;
    Q_INVOKABLE QString formattedJson(const QString &text) const;
    Q_INVOKABLE QVariantMap textPreview(const QString &path, const QString &codec) const;
    Q_INVOKABLE QString defaultFolder() const;
    Q_INVOKABLE QString containingFolder(const QString &path) const;
    Q_INVOKABLE QString parentFolder(const QString &path) const;
    Q_INVOKABLE QVariantList folders(const QString &path) const;
    Q_INVOKABLE bool fileExists(const QString &folder, const QString &name) const;
    Q_INVOKABLE void createFile(const QString &folder, const QString &name, const QString &format,
                               bool replace, const QString &templatePath);
    Q_INVOKABLE void exportFile(const QString &folder, const QString &name, const QString &format,
                               int first, int last, const QVariant &draft);
    Q_INVOKABLE QVariantMap readingPosition(const QString &path) const;
    Q_INVOKABLE void saveReadingPosition(const QString &path, const QVariantMap &position);
    Q_INVOKABLE void close(bool discard = false);
    Q_INVOKABLE void discardRecovery(const QString &id);
    Q_INVOKABLE void discardRecoveryDrafts(const QStringList &ids);
    Q_INVOKABLE void copyRecovery(const QString &id, const QString &folder, const QString &name);
    Q_INVOKABLE void removeRecentFile(const QString &path);
    Q_INVOKABLE void edit(const QString &command, const QVariantList &arguments = QVariantList());
    Q_INVOKABLE QString prepareCameraPhoto();
    Q_INVOKABLE void insertCameraPhoto(const QString &path, int page);
    Q_INVOKABLE void page(int index);
    Q_INVOKABLE void requestThumbnail(int page);
    Q_INVOKABLE void requestTiles(const QVariantList &viewport);
    Q_INVOKABLE void pasteWorksheet(const QString &mode);
    Q_INVOKABLE void pasteDocumentText();
    Q_INVOKABLE void pasteEditorSelection();
    Q_INVOKABLE void input(const QString &command, const QVariantList &arguments);
    Q_INVOKABLE void synchronizeInput();
    Q_INVOKABLE void clearRecentFiles();
    Q_INVOKABLE void save(const QVariant &sourceDraft = QVariant());
    Q_INVOKABLE void saveCopy(const QString &folder, const QString &name, const QVariant &sourceDraft);
    Q_INVOKABLE void renameDocument(const QString &name);
    Q_INVOKABLE bool printDocument(const QVariant &sourceDraft = QVariant());

signals:
    void documentChanged();
    void busyChanged();
    void conversionActiveChanged();
    void operationPendingChanged();
    void revisionChanged();
    void tilesChanged();
    void thumbnailsChanged();
    void thumbnailRequested(const QString &session, int page);
    void recentFilesChanged();
    void recoveryFilesChanged();
    void clipboardChanged();
    void externalLink(const QString &url);
    void viewNavigation(int index, double x, double y, bool link);
    void notice(const QString &message, bool error);
    void operationCompleted(bool error);
    void fileSaved(const QString &path);
    void fileCreated(const QString &path);
    void printReady(const QString &path);
    void passwordNeeded(const QString &path, bool retry);
    void fileExported(const QString &path);
    void openRequested(const QString &path, const QVariantMap &options, const QString &password);
    void createRequested(const QString &path, const QString &format, bool replace, const QString &templatePath);
    void exportRequested(const QString &path, const QString &format, int first, int last);
    void closeRequested(bool discard);
    void recoveryCopyRequested(const QString &id, const QString &target);
    void editRequested(const QString &command, const QVariantList &arguments);
    void pageRequested(int page);
    void renderRequested(int token, int page, QSize size, QRect area);
    void saveRequested(const QString &path, bool copy);
    void renameRequested(const QString &name);
    void printRequested();

private:
    QElapsedTimer frameClock_;
    qint64 lastFrameMilliseconds_ = -1;
    struct RenderRequest {
        int token = 0;
        int page = 0;
        int revision = 0;
        QString key;
        QSize size;
        QRect area;
    };
    void setBusy(bool value);
    void dispatchFrame();
    void resetTiles();
    void beginOperation(bool foreground = true);
    void rememberFile(const QString &path);
    void persistRecentFiles();
    bool syncSourceDraft(const QVariant &draft);
    FrameProvider *provider_;
    QThread thread_;
    DocumentWorker *worker_;
    unsigned int conversionId_ = 0;
    std::unique_ptr<QTemporaryDir> cameraWorkspace_;
    QString clipboardWorksheetSession_;
    QString clipboardSelectionSession_;
    QVariantMap document_;
    bool busy_ = false;
    int revision_ = 0;
    int frameToken_ = 0;
    RenderRequest rendering_;
    QQueue<RenderRequest> pending_;
    QSet<QString> visibleTiles_;
    QHash<QString, RenderRequest> rendered_;
    QQueue<bool> operations_;
    QVariantMap tiles_;
    QVariantMap thumbnails_;
    QQueue<int> thumbnailOrder_;
    QSet<int> thumbnailPending_;
    QStringList recentPaths_;
    QVariantMap recentTimes_;
    QString interruptedOpen_;
    QVariantMap openingOptions_;
};
