#pragma once

#include <QImage>
#include <QHash>
#include <QQueue>
#include <QSet>
#include <QMutex>
#include <QObject>
#include <QQuickImageProvider>
#include <QRect>
#include <QThread>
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
    Q_PROPERTY(bool operationPending READ operationPending NOTIFY operationPendingChanged)
    Q_PROPERTY(int revision READ revision NOTIFY revisionChanged)
    Q_PROPERTY(QVariantMap tiles READ tiles NOTIFY tilesChanged)
    Q_PROPERTY(QVariantList recentFiles READ recentFiles NOTIFY recentFilesChanged)

public:
    explicit Office(FrameProvider *provider, QObject *parent = nullptr);
    ~Office() override;
    QVariantMap document() const { return document_; }
    bool busy() const { return busy_; }
    bool operationPending() const { return !operations_.isEmpty(); }
    int revision() const { return revision_; }
    QVariantMap tiles() const { return tiles_; }
    QVariantList recentFiles() const;

    Q_INVOKABLE void open(const QString &path);
    Q_INVOKABLE void close();
    Q_INVOKABLE void edit(const QString &command, const QVariantList &arguments = QVariantList());
    Q_INVOKABLE void page(int index);
    Q_INVOKABLE void requestTiles(const QVariantList &viewport);
    Q_INVOKABLE void input(const QString &command, const QVariantList &arguments);
    Q_INVOKABLE void synchronizeInput();
    Q_INVOKABLE void clearRecentFiles();
    Q_INVOKABLE void save(const QVariant &sourceDraft = QVariant());
    Q_INVOKABLE void saveCopy(const QString &name, const QVariant &sourceDraft = QVariant());
    Q_INVOKABLE void renameDocument(const QString &name);
    Q_INVOKABLE void printDocument(const QVariant &sourceDraft = QVariant());

signals:
    void documentChanged();
    void busyChanged();
    void operationPendingChanged();
    void revisionChanged();
    void tilesChanged();
    void recentFilesChanged();
    void notice(const QString &message, bool error);
    void operationCompleted(bool error);
    void fileSaved(const QString &path);
    void printReady(const QString &path);
    void openRequested(const QString &path);
    void closeRequested();
    void editRequested(const QString &command, const QVariantList &arguments);
    void pageRequested(int page);
    void renderRequested(int token, int page, QSize size, QRect area);
    void saveRequested(const QString &path, bool copy);
    void renameRequested(const QString &name);
    void printRequested();

private:
    struct RenderRequest {
        int token = 0;
        int page = 0;
        int revision = 0;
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
    QVariantMap document_;
    bool busy_ = false;
    int revision_ = 0;
    int frameToken_ = 0;
    RenderRequest rendering_;
    QQueue<RenderRequest> pending_;
    QSet<int> visiblePages_;
    QHash<int, RenderRequest> rendered_;
    QQueue<bool> operations_;
    QVariantMap tiles_;
    QStringList recentPaths_;
};
