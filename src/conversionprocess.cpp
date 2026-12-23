#include "conversionprocess.h"

#include <QElapsedTimer>
#include <QProcess>

void ConversionProcess::begin()
{
    cancelled_ = false;
    if (++serial_ == 0)
        ++serial_;
}

int ConversionProcess::run(const QString &program, const QStringList &arguments,
                           const QString &directory, const Progress &progress, int timeout)
{
    const auto cancellationPending = [this] { return stopping_.load() || cancellation_.load() == serial_; };
    if (cancelled_ || cancellationPending()) {
        cancelled_ = true;
        return -1;
    }

    QProcess process;
    process.setWorkingDirectory(directory);
    process.setStandardOutputFile(QProcess::nullDevice());
    process.setStandardErrorFile(QProcess::nullDevice());
    process.start(program, arguments);
    if (!process.waitForStarted(5000))
        return -1;

    progress(serial_);
    QElapsedTimer elapsed;
    elapsed.start();
    while (process.state() != QProcess::NotRunning) {
        cancelled_ = cancellationPending();
        if (cancelled_ || (timeout >= 0 && elapsed.hasExpired(timeout))) {
            process.kill();
            process.waitForFinished(-1);
            progress(0);
            return -1;
        }
        process.waitForFinished(50);
    }
    progress(0);
    cancelled_ = cancellationPending();
    return !cancelled_ && process.exitStatus() == QProcess::NormalExit ? process.exitCode() : -1;
}
