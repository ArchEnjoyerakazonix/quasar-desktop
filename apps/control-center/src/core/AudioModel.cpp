#include "AudioModel.h"

#include <QDebug>
#include <QJsonObject>
#include <QJsonDocument>
#include <QJsonArray>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QProcess>
#include <QRegularExpression>
#include <QStandardPaths>

namespace gf {

AudioModel::AudioModel(QObject *parent)
    : QObject(parent)
{
    m_volCommitTimer.setSingleShot(true);
    m_volCommitTimer.setInterval(50);
    connect(&m_volCommitTimer, &QTimer::timeout, this, &AudioModel::commitVolume);

    m_micCommitTimer.setSingleShot(true);
    m_micCommitTimer.setInterval(50);
    connect(&m_micCommitTimer, &QTimer::timeout, this, &AudioModel::commitMicVolume);

    m_lastFeedbackPlay.start();

    connect(&m_pollTimer, &QTimer::timeout, this, &AudioModel::refresh);
    m_pollTimer.start(3000);
    refresh();
}

void AudioModel::setVolume(double volume)
{
    if (volume < 0.0) volume = 0.0;
    if (volume > 1.5) volume = 1.5;

    m_volume = volume;
    m_pendingVolume = volume;
    emit volumeChanged();

    m_volCommitTimer.start();

    if (m_volumeFeedbackEnabled && m_lastFeedbackPlay.elapsed() > 300) {
        m_lastFeedbackPlay.restart();
        playSound(QStringLiteral("audio-volume-change"));
    }
}

void AudioModel::commitVolume()
{
    QProcess::startDetached(QStringLiteral("wpctl"), {
        QStringLiteral("set-volume"),
        QStringLiteral("-l"),
        QStringLiteral("1.5"),
        QStringLiteral("@DEFAULT_AUDIO_SINK@"),
        QString::number(m_pendingVolume, 'f', 2)
    });
}

void AudioModel::setMuted(bool muted)
{
    m_muted = muted;
    QProcess::startDetached(QStringLiteral("wpctl"), {
        QStringLiteral("set-mute"),
        QStringLiteral("@DEFAULT_AUDIO_SINK@"),
        muted ? QStringLiteral("1") : QStringLiteral("0")
    });
    emit mutedChanged();
}

void AudioModel::setMicVolume(double volume)
{
    if (volume < 0.0) volume = 0.0;
    if (volume > 1.5) volume = 1.5;

    m_micVolume = volume;
    m_pendingMicVolume = volume;
    emit micVolumeChanged();

    m_micCommitTimer.start();
}

void AudioModel::commitMicVolume()
{
    QProcess::startDetached(QStringLiteral("wpctl"), {
        QStringLiteral("set-volume"),
        QStringLiteral("-l"),
        QStringLiteral("1.5"),
        QStringLiteral("@DEFAULT_AUDIO_SOURCE@"),
        QString::number(m_pendingMicVolume, 'f', 2)
    });
}

void AudioModel::setMicMuted(bool muted)
{
    m_micMuted = muted;
    QProcess::startDetached(QStringLiteral("wpctl"), {
        QStringLiteral("set-mute"),
        QStringLiteral("@DEFAULT_AUDIO_SOURCE@"),
        muted ? QStringLiteral("1") : QStringLiteral("0")
    });
    emit micMutedChanged();
}

QStringList AudioModel::outputDevices() const
{
    QStringList list;
    for (const auto &dev : m_sinks) {
        list.append(dev.name);
    }
    if (list.isEmpty()) {
        list.append(QStringLiteral("Built-in Speakers"));
    }
    return list;
}

void AudioModel::setOutputDevice(int index)
{
    if (index >= 0 && index < m_sinks.size()) {
        m_currentOutputIndex = index;
        QProcess proc;
        proc.start(QStringLiteral("wpctl"), {
            QStringLiteral("set-default"),
            QString::number(m_sinks[index].id)
        });
        proc.waitForFinished(500);

        emit outputDeviceChanged();
        if (m_deviceSoundEnabled) {
            playSound(QStringLiteral("device-added"));
        }
        refresh();
    }
}

QStringList AudioModel::inputDevices() const
{
    QStringList list;
    for (const auto &dev : m_sources) {
        list.append(dev.name);
    }
    if (list.isEmpty()) {
        list.append(QStringLiteral("Default Audio Input"));
    }
    return list;
}

void AudioModel::setInputDevice(int index)
{
    if (index >= 0 && index < m_sources.size()) {
        m_currentInputIndex = index;
        QProcess proc;
        proc.start(QStringLiteral("wpctl"), {
            QStringLiteral("set-default"),
            QString::number(m_sources[index].id)
        });
        proc.waitForFinished(500);

        emit inputDeviceChanged();
        if (m_deviceSoundEnabled) {
            playSound(QStringLiteral("device-added"));
        }
        refresh();
    }
}

QStringList AudioModel::availableSoundThemes() const
{
    return QStringList{
        QStringLiteral("Ocean (Modern · Default)"),
        QStringLiteral("Freedesktop (Classic)"),
        QStringLiteral("None (Muted)")
    };
}

void AudioModel::setSoundTheme(const QString &theme)
{
    if (m_soundTheme != theme) {
        m_soundTheme = theme;
        emit soundThemeChanged();
        if (!theme.startsWith(QLatin1String("None"))) {
            playSound(QStringLiteral("message-new-instant"));
        }
    }
}

void AudioModel::setSystemSoundsVolume(int vol)
{
    if (m_systemSoundsVolume != vol) {
        m_systemSoundsVolume = vol;
        emit systemSoundsVolumeChanged();
    }
}

void AudioModel::setNotificationSoundEnabled(bool enabled)
{
    if (m_notificationSoundEnabled != enabled) {
        m_notificationSoundEnabled = enabled;
        emit notificationSoundEnabledChanged();
    }
}

void AudioModel::setDeviceSoundEnabled(bool enabled)
{
    if (m_deviceSoundEnabled != enabled) {
        m_deviceSoundEnabled = enabled;
        emit deviceSoundEnabledChanged();
    }
}

void AudioModel::setVolumeFeedbackEnabled(bool enabled)
{
    if (m_volumeFeedbackEnabled != enabled) {
        m_volumeFeedbackEnabled = enabled;
        emit volumeFeedbackEnabledChanged();
    }
}

void AudioModel::playSound(const QString &soundEvent)
{
    if (m_soundTheme.startsWith(QLatin1String("None")) || m_systemSoundsVolume <= 0) return;

    QString themeFolder = m_soundTheme.contains(QLatin1String("Freedesktop")) ? QStringLiteral("freedesktop") : QStringLiteral("ocean");
    QString filePath = QStringLiteral("/usr/share/sounds/%1/stereo/%2.oga").arg(themeFolder).arg(soundEvent);

    double vol = m_systemSoundsVolume / 100.0;
    if (QFile::exists(filePath)) {
        QProcess::startDetached(QStringLiteral("pw-play"), {
            QStringLiteral("--volume"),
            QString::number(vol, 'f', 2),
            filePath
        });
    } else {
        QProcess::startDetached(QStringLiteral("canberra-gtk-play"), {
            QStringLiteral("-i"),
            soundEvent
        });
    }
}

void AudioModel::refreshAppStreams()
{
    // `pactl -f json list sink-inputs` is the only interface that reports which
    // application owns a stream; wpctl only prints a tree meant for humans.
    QProcess *proc = new QProcess(this);
    connect(proc, &QProcess::finished, this, [this, proc](int exitCode, QProcess::ExitStatus) {
        proc->deleteLater();
        if (exitCode != 0)
            return;

        const QJsonDocument doc = QJsonDocument::fromJson(proc->readAllStandardOutput());
        if (!doc.isArray())
            return;

        QVariantList streams;
        for (const QJsonValue &v : doc.array()) {
            const QJsonObject o = v.toObject();
            const QJsonObject props = o.value(QStringLiteral("properties")).toObject();

            QString name = props.value(QStringLiteral("application.name")).toString();
            if (name.isEmpty())
                name = props.value(QStringLiteral("media.name")).toString();
            if (name.isEmpty())
                name = tr("Unknown application");

            // The volume object is keyed by channel; the front-left channel is
            // representative for the single slider the UI shows.
            int percent = 100;
            const QJsonObject volume = o.value(QStringLiteral("volume")).toObject();
            if (!volume.isEmpty()) {
                const QJsonObject first = volume.begin().value().toObject();
                const QString text = first.value(QStringLiteral("value_percent")).toString();
                percent = text.endsWith(QLatin1Char('%')) ? text.chopped(1).toInt() : percent;
            }

            streams.append(QVariantMap{
                { QStringLiteral("index"), o.value(QStringLiteral("index")).toInt() },
                { QStringLiteral("name"), name },
                { QStringLiteral("media"), props.value(QStringLiteral("media.name")).toString() },
                { QStringLiteral("icon"), props.value(QStringLiteral("application.icon_name")).toString() },
                { QStringLiteral("volume"), percent },
                { QStringLiteral("muted"), o.value(QStringLiteral("mute")).toBool() },
            });
        }

        if (streams != m_appStreams) {
            m_appStreams = streams;
            emit appStreamsChanged();
        }
    });
    proc->start(QStringLiteral("pactl"), {QStringLiteral("-f"), QStringLiteral("json"),
                                          QStringLiteral("list"), QStringLiteral("sink-inputs")});
}

void AudioModel::setAppVolume(int streamIndex, int percent)
{
    const int clamped = qBound(0, percent, 150);
    QProcess::startDetached(QStringLiteral("pactl"),
        {QStringLiteral("set-sink-input-volume"), QString::number(streamIndex),
         QString::number(clamped) + QStringLiteral("%")});

    for (QVariant &v : m_appStreams) {
        QVariantMap m = v.toMap();
        if (m.value(QStringLiteral("index")).toInt() == streamIndex) {
            m[QStringLiteral("volume")] = clamped;
            v = m;
            break;
        }
    }
    emit appStreamsChanged();
}

void AudioModel::setAppMuted(int streamIndex, bool muted)
{
    QProcess::startDetached(QStringLiteral("pactl"),
        {QStringLiteral("set-sink-input-mute"), QString::number(streamIndex),
         muted ? QStringLiteral("1") : QStringLiteral("0")});

    for (QVariant &v : m_appStreams) {
        QVariantMap m = v.toMap();
        if (m.value(QStringLiteral("index")).toInt() == streamIndex) {
            m[QStringLiteral("muted")] = muted;
            v = m;
            break;
        }
    }
    emit appStreamsChanged();
}

void AudioModel::probeEqualizer()
{
    const bool installed = !QStandardPaths::findExecutable(QStringLiteral("easyeffects")).isEmpty();
    QStringList presets;

    if (installed) {
        // EasyEffects keeps one JSON file per output preset.
        const QString dir = QStandardPaths::writableLocation(QStandardPaths::GenericConfigLocation)
                            + QStringLiteral("/easyeffects/output");
        const QFileInfoList files = QDir(dir).entryInfoList({QStringLiteral("*.json")}, QDir::Files, QDir::Name);
        for (const QFileInfo &fi : files)
            presets << fi.completeBaseName();
    }

    if (m_hasEqualizer == installed && m_equalizerPresets == presets)
        return;

    m_hasEqualizer = installed;
    m_equalizerPresets = presets;
    if (!presets.contains(m_equalizerPreset))
        m_equalizerPreset.clear();
    emit equalizerChanged();
}

void AudioModel::setEqualizerPreset(const QString &preset)
{
    if (!m_hasEqualizer || m_equalizerPreset == preset || !m_equalizerPresets.contains(preset))
        return;

    m_equalizerPreset = preset;
    emit equalizerChanged();
    QProcess::startDetached(QStringLiteral("easyeffects"), {QStringLiteral("-l"), preset});
}

void AudioModel::refresh()
{
    if (m_isRefreshing) return;
    m_isRefreshing = true;

    probeEqualizer();
    refreshAppStreams();

    // 1. Get sink volume and mute status
    QProcess *procSink = new QProcess(this);
    connect(procSink, &QProcess::finished, this, [this, procSink](int exitCode, QProcess::ExitStatus) {
        if (exitCode == 0) {
            QString out = QString::fromUtf8(procSink->readAllStandardOutput()).trimmed();
            if (out.startsWith(QLatin1String("Volume:"))) {
                QStringList parts = out.split(QLatin1Char(' '), Qt::SkipEmptyParts);
                if (parts.size() >= 2) {
                    double newVol = parts[1].toDouble();
                    bool newMuted = out.contains(QLatin1String("[MUTED]"));
                    if (!m_volCommitTimer.isActive() && !qFuzzyCompare(m_volume, newVol)) {
                        m_volume = newVol;
                        emit volumeChanged();
                    }
                    if (m_muted != newMuted) {
                        m_muted = newMuted;
                        emit mutedChanged();
                    }
                }
            }
        }
        procSink->deleteLater();
    });
    procSink->start(QStringLiteral("wpctl"), {QStringLiteral("get-volume"), QStringLiteral("@DEFAULT_AUDIO_SINK@")});

    // 2. Get source (microphone) volume and mute status
    QProcess *procSource = new QProcess(this);
    connect(procSource, &QProcess::finished, this, [this, procSource](int exitCode, QProcess::ExitStatus) {
        if (exitCode == 0) {
            QString out = QString::fromUtf8(procSource->readAllStandardOutput()).trimmed();
            if (out.startsWith(QLatin1String("Volume:"))) {
                QStringList parts = out.split(QLatin1Char(' '), Qt::SkipEmptyParts);
                if (parts.size() >= 2) {
                    double newMicVol = parts[1].toDouble();
                    bool newMicMuted = out.contains(QLatin1String("[MUTED]"));
                    if (!m_micCommitTimer.isActive() && !qFuzzyCompare(m_micVolume, newMicVol)) {
                        m_micVolume = newMicVol;
                        emit micVolumeChanged();
                    }
                    if (m_micMuted != newMicMuted) {
                        m_micMuted = newMicMuted;
                        emit micMutedChanged();
                    }
                }
            }
        }
        procSource->deleteLater();
    });
    procSource->start(QStringLiteral("wpctl"), {QStringLiteral("get-volume"), QStringLiteral("@DEFAULT_AUDIO_SOURCE@")});

    // 3. Parse devices and filter out inactive HDMI ports
    QProcess *procStatus = new QProcess(this);
    connect(procStatus, &QProcess::finished, this, [this, procStatus](int exitCode, QProcess::ExitStatus) {
        if (exitCode == 0) {
            parseWpctlStatus(QString::fromUtf8(procStatus->readAllStandardOutput()));
        }
        m_isRefreshing = false;
        procStatus->deleteLater();
    });
    procStatus->start(QStringLiteral("wpctl"), {QStringLiteral("status")});
}

void AudioModel::parseWpctlStatus(const QString &text)
{
    QStringList lines = text.split(QLatin1Char('\n'));
    enum Section { None, Sinks, Sources } section = None;

    QList<AudioDevice> newSinks;
    QList<AudioDevice> newSources;
    int defSinkIdx = 0;
    int defSourceIdx = 0;

    QRegularExpression boxClean(QStringLiteral("[│├└─]"));
    QRegularExpression devRegex(QStringLiteral("([*]?)\\s*(\\d+)\\.\\s+(.+?)(?:\\s+\\[vol:.*\\])?$"));

    // Check ALSA port availability
    QProcess procPorts;
    procPorts.start(QStringLiteral("pactl"), {QStringLiteral("list"), QStringLiteral("sinks")});
    procPorts.waitForFinished(300);
    QString pactlOutput = QString::fromUtf8(procPorts.readAllStandardOutput());

    for (const QString &line : lines) {
        QString clean = line;
        clean.replace(boxClean, QStringLiteral(" "));

        if (clean.contains(QLatin1String("Sinks:"))) {
            section = Sinks;
            continue;
        } else if (clean.contains(QLatin1String("Sources:"))) {
            section = Sources;
            continue;
        } else if (clean.contains(QLatin1String("Filters:")) || clean.contains(QLatin1String("Streams:")) || clean.contains(QLatin1String("Video"))) {
            section = None;
        }

        if (section == Sinks || section == Sources) {
            QRegularExpressionMatch match = devRegex.match(clean);
            if (match.hasMatch()) {
                bool isDef = (match.captured(1) == QLatin1String("*"));
                int id = match.captured(2).toInt();
                QString rawName = match.captured(3).trimmed();

                // Clean up technical prefixes
                QString cleanName = rawName;
                cleanName.remove(QStringLiteral("Raptor Lake-P/U/H cAVS "));
                cleanName.remove(QStringLiteral("Audio/Source"));

                if (section == Sinks) {
                    // Filter out inactive HDMI/DisplayPort endpoints
                    if (cleanName.contains(QLatin1String("HDMI")) || cleanName.contains(QLatin1String("DisplayPort"))) {
                        // Check if this specific HDMI endpoint is connected in pactl
                        bool isAvailable = false;
                        if (pactlOutput.contains(QStringLiteral("Sink #%1").arg(id)) && pactlOutput.contains(QStringLiteral("available: yes"))) {
                            isAvailable = true;
                        }
                        if (!isAvailable && !isDef) {
                            continue; // Hide empty/disconnected HDMI port
                        }
                        cleanName = QStringLiteral("External Display Audio (HDMI/DP)");
                    } else if (cleanName.startsWith(QLatin1String("Speaker"))) {
                        cleanName = QStringLiteral("Built-in Speakers");
                    } else if (cleanName.contains(QLatin1String("Canyon"))) {
                        cleanName = QStringLiteral("Canyon BSP-8 (Bluetooth)");
                    }
                }

                AudioDevice dev{id, cleanName, isDef};
                if (section == Sinks) {
                    if (isDef) defSinkIdx = newSinks.size();
                    newSinks.append(dev);
                } else {
                    // Don't show handsfree bluetooth mic to avoid degrading speaker A2DP profile
                    if (cleanName.contains(QLatin1String("bluez")) || cleanName.contains(QLatin1String("Canyon"))) {
                        continue;
                    }
                    if (isDef) defSourceIdx = newSources.size();
                    newSources.append(dev);
                }
            }
        }
    }

    if (!newSinks.isEmpty()) {
        m_sinks = newSinks;
        m_currentOutputIndex = defSinkIdx;
    }
    if (!newSources.isEmpty()) {
        m_sources = newSources;
        m_currentInputIndex = defSourceIdx;
    }

    emit devicesChanged();
    emit outputDeviceChanged();
    emit inputDeviceChanged();
}

} // namespace gf
