#pragma once

#include <QStringList>

#include <atomic>
#include <functional>

// The worker owns the child. The UI only requests cancellation of a specific operation.
class ConversionProcess
{
public:
    using Progress = std::function<void(unsigned int)>;

    void begin();
    bool cancelled() const { return cancelled_; }
    void cancel(unsigned int id) { cancellation_.store(id); }
    void stop() { stopping_.store(true); }
    int run(const QString &program, const QStringList &arguments, const QString &directory,
            const Progress &progress, int timeout = -1);

private:
    std::atomic<unsigned int> cancellation_{0};
    std::atomic<bool> stopping_{false};
    unsigned int serial_ = 0;
    bool cancelled_ = false;
};
