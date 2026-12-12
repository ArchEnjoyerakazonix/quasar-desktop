#pragma once

#include <QObject>
#include <QVariantList>
#include <QProcess>
#include <QTimer>
#include <QElapsedTimer>
#include <QStringList>
#include <QList>
#include <QtQml/qqml.h>

namespace gf {

struct AudioDevice {
    int id = 0;
    QString name;
    bool isDefault = false;
};

class AudioModel : public QObject {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON
    
    Q_PROPERTY(double volume READ volume WRITE setVolume NOTIFY volumeChanged)
    Q_PROPERTY(bool muted READ muted WRITE setMuted NOTIFY mutedChanged)

    Q_PROPERTY(double micVolume READ micVolume WRITE setMicVolume NOTIFY micVolumeChanged)
    Q_PROPERTY(bool micMuted READ micMuted WRITE setMicMuted NOTIFY micMutedChanged)

    Q_PROPERTY(QStringList outputDevices READ outputDevices NOTIFY devicesChanged)
    Q_PROPERTY(int currentOutputDeviceIndex READ currentOutputDeviceIndex NOTIFY outputDeviceChanged)

    Q_PROPERTY(QStringList inputDevices READ inputDevices NOTIFY devicesChanged)
    Q_PROPERTY(int currentInputDeviceIndex READ currentInputDeviceIndex NOTIFY inputDeviceChanged)

    Q_PROPERTY(QString soundTheme READ soundTheme WRITE setSoundTheme NOTIFY soundThemeChanged)
    Q_PROPERTY(QStringList availableSoundThemes READ availableSoundThemes CONSTANT)
    Q_PROPERTY(int systemSoundsVolume READ systemSoundsVolume WRITE setSystemSoundsVolume NOTIFY systemSoundsVolumeChanged)
    Q_PROPERTY(bool notificationSoundEnabled READ notificationSoundEnabled WRITE setNotificationSoundEnabled NOTIFY notificationSoundEnabledChanged)
    Q_PROPERTY(bool deviceSoundEnabled READ deviceSoundEnabled WRITE setDeviceSoundEnabled NOTIFY deviceSoundEnabledChanged)
    Q_PROPERTY(bool volumeFeedbackEnabled READ volumeFeedbackEnabled WRITE setVolumeFeedbackEnabled NOTIFY volumeFeedbackEnabledChanged)

    // Equalisation is provided by EasyEffects when it is installed; without it
    // there is no DSP chain to configure and the UI hides the row (I12).
    /// Playback streams of individual applications (the per-app mixer).
    Q_PROPERTY(QVariantList appStreams READ appStreams NOTIFY appStreamsChanged)

    Q_PROPERTY(bool hasEqualizer READ hasEqualizer NOTIFY equalizerChanged)
    Q_PROPERTY(QStringList equalizerPresets READ equalizerPresets NOTIFY equalizerChanged)
    Q_PROPERTY(QString equalizerPreset READ equalizerPreset WRITE setEqualizerPreset NOTIFY equalizerChanged)

public:
    explicit AudioModel(QObject *parent = nullptr);

    double volume() const { return m_volume; }
    Q_INVOKABLE void setVolume(double volume);

    bool muted() const { return m_muted; }
    Q_INVOKABLE void setMuted(bool muted);

    double micVolume() const { return m_micVolume; }
    Q_INVOKABLE void setMicVolume(double volume);

    bool micMuted() const { return m_micMuted; }
    Q_INVOKABLE void setMicMuted(bool muted);

    QStringList outputDevices() const;
    int currentOutputDeviceIndex() const { return m_currentOutputIndex; }
    Q_INVOKABLE void setOutputDevice(int index);

    QStringList inputDevices() const;
    int currentInputDeviceIndex() const { return m_currentInputIndex; }
    Q_INVOKABLE void setInputDevice(int index);

    QString soundTheme() const { return m_soundTheme; }
    Q_INVOKABLE void setSoundTheme(const QString &theme);
    QStringList availableSoundThemes() const;

    int systemSoundsVolume() const { return m_systemSoundsVolume; }
    Q_INVOKABLE void setSystemSoundsVolume(int vol);

    bool notificationSoundEnabled() const { return m_notificationSoundEnabled; }
    Q_INVOKABLE void setNotificationSoundEnabled(bool enabled);

    bool deviceSoundEnabled() const { return m_deviceSoundEnabled; }
    Q_INVOKABLE void setDeviceSoundEnabled(bool enabled);

    bool volumeFeedbackEnabled() const { return m_volumeFeedbackEnabled; }
    Q_INVOKABLE void setVolumeFeedbackEnabled(bool enabled);
    
    QVariantList appStreams() const { return m_appStreams; }
    Q_INVOKABLE void refreshAppStreams();
    Q_INVOKABLE void setAppVolume(int streamIndex, int percent);
    Q_INVOKABLE void setAppMuted(int streamIndex, bool muted);

    bool hasEqualizer() const { return m_hasEqualizer; }
    QStringList equalizerPresets() const { return m_equalizerPresets; }
    QString equalizerPreset() const { return m_equalizerPreset; }
    Q_INVOKABLE void setEqualizerPreset(const QString &preset);

    Q_INVOKABLE void playSound(const QString &soundEvent);
    Q_INVOKABLE void refresh();

signals:
    void volumeChanged();
    void mutedChanged();
    void micVolumeChanged();
    void micMutedChanged();
    void devicesChanged();
    void outputDeviceChanged();
    void inputDeviceChanged();
    void soundThemeChanged();
    void systemSoundsVolumeChanged();
    void notificationSoundEnabledChanged();
    void deviceSoundEnabledChanged();
    void volumeFeedbackEnabledChanged();
    void equalizerChanged();
    void appStreamsChanged();

private slots:
    void commitVolume();
    void commitMicVolume();

private:
    void probeEqualizer();

    QVariantList m_appStreams;
    bool m_hasEqualizer = false;
    QStringList m_equalizerPresets;
    QString m_equalizerPreset;

    void parseWpctlStatus(const QString &text);

    double m_volume = 1.0;
    double m_pendingVolume = 1.0;
    bool m_muted = false;

    double m_micVolume = 0.8;
    double m_pendingMicVolume = 0.8;
    bool m_micMuted = false;

    QList<AudioDevice> m_sinks;
    int m_currentOutputIndex = 0;

    QList<AudioDevice> m_sources;
    int m_currentInputIndex = 0;

    QString m_soundTheme = QStringLiteral("Ocean (Modern · Default)");
    int m_systemSoundsVolume = 70;
    bool m_notificationSoundEnabled = true;
    bool m_deviceSoundEnabled = true;
    bool m_volumeFeedbackEnabled = true;

    QTimer m_pollTimer;
    QTimer m_volCommitTimer;
    QTimer m_micCommitTimer;
    QElapsedTimer m_lastFeedbackPlay;
    bool m_isRefreshing = false;
};

} // namespace gf
