#include <effect/effect.h>

#include <QDBusConnection>
#include <QElapsedTimer>
#include <QHash>
#include <QTimer>

#include <algorithm>
#include <utility>

namespace KWin
{

class RiceFrames : public Effect
{
    Q_OBJECT
    Q_CLASSINFO("D-Bus Interface", "local.rice.Performance")
    Q_PROPERTY(int fps READ fps SCRIPTABLE true)

public:
    RiceFrames()
    {
        QDBusConnection::sessionBus().registerObject(
            QStringLiteral("/RicePerformance"), this, QDBusConnection::ExportScriptableProperties);
        m_clock.start();
        connect(&m_timer, &QTimer::timeout, this, &RiceFrames::sample);
        m_timer.start(1000);
    }

    ~RiceFrames() override
    {
        QDBusConnection::sessionBus().unregisterObject(QStringLiteral("/RicePerformance"));
    }

    int fps() const { return m_fps; }
    bool blocksDirectScanout() const override { return false; }

    void prePaintScreen(ScreenPrePaintData &data) override
    {
        Effect::prePaintScreen(data);
        if (data.frame) {
            ++m_frames[data.view];
        }
    }

private:
    void sample()
    {
        // Report the busiest output independently so two displays don't add their rates together.
        int maxFrames = 0;
        for (const auto frames : std::as_const(m_frames)) {
            maxFrames = std::max(maxFrames, frames);
        }
        m_frames.clear();
        m_fps = qRound(maxFrames * 1000.0 / std::max<qint64>(1, m_clock.restart()));
    }

    QHash<const RenderView *, int> m_frames;
    QElapsedTimer m_clock;
    QTimer m_timer;
    int m_fps = 0;
};

KWIN_EFFECT_FACTORY(RiceFrames, "metadata.json")

} // namespace KWin

#include "frames.moc"
