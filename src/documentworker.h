#pragma once

#include <QImage>
#include <QObject>
#include <QVariant>

#include <memory>

// Owns the engine and its scratch directory on the rendering and editing thread.
class DocumentWorker final : public QObject
{
    Q_OBJECT
public:
    explicit DocumentWorker(QObject *parent = nullptr);
    ~DocumentWorker() override;

public slots:
    void open(const QString &path, const QVariantMap &options, const QString &password);
    void create(const QString &path, const QString &format, bool replace);
    void exportFile(const QString &path, const QString &format, int first, int last);
    void close(bool discard);
    void copyRecovery(const QString &id, const QString &target);
    void edit(const QString &command, const QVariantList &arguments);
    void selectPage(int page);
    void thumbnail(const QString &session, int page);
    void render(int token, int page, QSize size, QRect area);
    void save(const QString &destination, bool copy);
    void renameDocument(const QString &name);
    void preparePrint();
    void shutdown();

signals:
    void stateChanged(const QVariantMap &state, bool redraw);
    void operationFinished(const QString &message, bool error);
    void fileSaved(const QString &path);
    void fileCreated(const QString &path);
    void fileRenamed(const QString &oldPath);
    void passwordNeeded(const QString &path, bool retry);
    void fileExported(const QString &path);
    void printReady(const QString &path);
    void backgroundError(const QString &message);
    void recoveryChanged();
    void clipboardText(const QString &text);
    void worksheetCopied(const QString &text, const QString &token);
    void externalLink(const QString &url);
    void viewNavigation(int index, double x, double y, bool link);
    void thumbnailRendered(const QString &session, int page, const QImage &image);
    void rendered(int token, const QRect &area, const QImage &image);

private:
    struct Session;
    std::unique_ptr<Session> session_;
    bool refresh(bool redraw = false, bool followSelection = false);
    void fail(const QString &message);
    void scheduleRecovery();
    void checkpointRecovery();
    void clearRecovery();
    bool buildOutput(const QString &path, const QString &format, int first, int last, QString *error, bool originalDialect = false);
    QImage renderPage(int page, int dpi);
};
