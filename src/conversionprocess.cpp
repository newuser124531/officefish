#include "conversionprocess.h"

#include <QElapsedTimer>
#include <QProcess>

#ifdef Q_OS_LINUX
#include <signal.h>
#include <sys/prctl.h>
#include <sys/resource.h>
#include <sys/sysinfo.h>
#include <unistd.h>
#endif

namespace {
class ConverterChild final : public QProcess
{
#ifdef Q_OS_LINUX
public:
    ConverterChild() : parentPid_(::getpid())
    {
        struct sysinfo info {};
        if (::sysinfo(&info) == 0) {
            const quint64 ram = quint64(info.totalram) * info.mem_unit;
            budget_ = rlim_t(ram - ram / 4);
        }
    }

protected:
    void setupChildProcess() override
    {
        // Only async-signal-safe system calls here, after fork and before exec.
        if (::prctl(PR_SET_PDEATHSIG, SIGKILL) == 0 && ::getppid() != parentPid_)
            ::_exit(125);
        struct rlimit limits {};
        if (budget_ > 0 && ::getrlimit(RLIMIT_AS, &limits) == 0 && limits.rlim_cur > budget_) {
            limits.rlim_cur = budget_;
            ::setrlimit(RLIMIT_AS, &limits);
        }
    }

private:
    pid_t parentPid_;
    rlim_t budget_ = 0;
#endif
};
}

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

    ConverterChild process;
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
