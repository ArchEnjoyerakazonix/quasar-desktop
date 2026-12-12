#pragma once

#include <QAbstractListModel>
#include <QProcess>
#include <QTimer>
#include <QJsonArray>
#include <QJsonObject>
#include <QJsonDocument>
#include <QLocalSocket>
#include <QtQml/qqml.h>

namespace gf {

struct MonitorInfo {
    QString name;
    QString description;
    int width = 0;
    int height = 0;
    double refreshRate = 0.0;
    int x = 0;
    int y = 0;
    double scale = 1.0;
    bool vrr = false;
    bool disabled = false;
    bool focused = false;
    QString mirrorOf;
    QStringList availableModes;
};

class MonitorModel : public QAbstractListModel {
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(int selectedIndex READ selectedIndex WRITE selectMonitor NOTIFY selectedMonitorChanged)
    Q_PROPERTY(QString selectedName READ selectedName NOTIFY selectedMonitorChanged)
    Q_PROPERTY(QString selectedDescription READ selectedDescription NOTIFY selectedMonitorChanged)
    Q_PROPERTY(int selectedWidth READ selectedWidth NOTIFY selectedMonitorChanged)
    Q_PROPERTY(int selectedHeight READ selectedHeight NOTIFY selectedMonitorChanged)
    Q_PROPERTY(double selectedRefreshRate READ selectedRefreshRate NOTIFY selectedMonitorChanged)
    Q_PROPERTY(double selectedScale READ selectedScale NOTIFY selectedMonitorChanged)
    Q_PROPERTY(bool selectedVrr READ selectedVrr NOTIFY selectedMonitorChanged)
    Q_PROPERTY(bool selectedDisabled READ selectedDisabled NOTIFY selectedMonitorChanged)

    Q_PROPERTY(QStringList monitorLabels READ monitorLabels NOTIFY changed)
    Q_PROPERTY(QStringList multiDisplayModes READ multiDisplayModes NOTIFY changed)
    Q_PROPERTY(int currentMultiDisplayModeIndex READ currentMultiDisplayModeIndex NOTIFY multiDisplayModeChanged)

    Q_PROPERTY(QStringList availableResolutions READ availableResolutions NOTIFY availableModesChanged)
    Q_PROPERTY(QStringList availableRefreshRates READ availableRefreshRates NOTIFY availableModesChanged)
    Q_PROPERTY(QString currentResolutionText READ currentResolutionText NOTIFY selectedMonitorChanged)
    Q_PROPERTY(QString currentRefreshRateText READ currentRefreshRateText NOTIFY selectedMonitorChanged)
    Q_PROPERTY(QString currentScaleText READ currentScaleText NOTIFY selectedMonitorChanged)

    // Brightness & Auto-Brightness
    Q_PROPERTY(int brightness READ brightness WRITE setBrightness NOTIFY brightnessChanged)
    Q_PROPERTY(bool autoBrightnessEnabled READ autoBrightnessEnabled WRITE setAutoBrightnessEnabled NOTIFY autoBrightnessChanged)
    Q_PROPERTY(QString contentAdaptiveBrightness READ contentAdaptiveBrightness WRITE setContentAdaptiveBrightness NOTIFY contentAdaptiveBrightnessChanged)
    Q_PROPERTY(QStringList contentAdaptiveModes READ contentAdaptiveModes CONSTANT)

    // Night Light
    Q_PROPERTY(bool nightLightEnabled READ nightLightEnabled WRITE setNightLightEnabled NOTIFY nightLightChanged)
    Q_PROPERTY(int colorTemperature READ colorTemperature WRITE setColorTemperature NOTIFY colorTemperatureChanged)
    Q_PROPERTY(QString nightLightSchedule READ nightLightSchedule WRITE setNightLightSchedule NOTIFY scheduleChanged)

public:
    enum Roles {
        NameRole = Qt::UserRole + 1,
        DescriptionRole,
        WidthRole,
        HeightRole,
        RefreshRateRole,
        XRole,
        YRole,
        ScaleRole,
        VrrRole,
        DisabledRole,
        FocusedRole,
        AvailableModesRole
    };

    explicit MonitorModel(QObject *parent = nullptr);

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role = Qt::DisplayRole) const override;
    QHash<int, QByteArray> roleNames() const override;

    int selectedIndex() const { return m_selectedIndex; }
    QString selectedName() const;
    QString selectedDescription() const;
    int selectedWidth() const;
    int selectedHeight() const;
    double selectedRefreshRate() const;
    double selectedScale() const;
    bool selectedVrr() const;
    bool selectedDisabled() const;

    QStringList monitorLabels() const;
    QStringList multiDisplayModes() const;
    int currentMultiDisplayModeIndex() const { return m_multiDisplayModeIndex; }

    QStringList availableResolutions() const;
    QStringList availableRefreshRates() const;
    QString currentResolutionText() const;
    QString currentRefreshRateText() const;
    QString currentScaleText() const;

    int brightness() const { return m_brightness; }
    bool autoBrightnessEnabled() const { return m_autoBrightnessEnabled; }
    QString contentAdaptiveBrightness() const { return m_contentAdaptiveBrightness; }
    QStringList contentAdaptiveModes() const {
        return {QStringLiteral("Off"), QStringLiteral("On battery only"), QStringLiteral("Always")};
    }

    bool nightLightEnabled() const { return m_nightLightEnabled; }
    int colorTemperature() const { return m_colorTemperature; }
    QString nightLightSchedule() const { return m_nightLightSchedule; }

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void setBrightness(int pct);
    Q_INVOKABLE void setAutoBrightnessEnabled(bool enabled);
    Q_INVOKABLE void setContentAdaptiveBrightness(const QString &mode);

    Q_INVOKABLE void selectMonitor(int index);
    Q_INVOKABLE void setMultiDisplayMode(int modeIndex);
    Q_INVOKABLE void setResolution(const QString &resStr);
    Q_INVOKABLE void setRefreshRate(const QString &rateStr);
    Q_INVOKABLE void setScale(double scale);
    Q_INVOKABLE void setScaleFromIndex(int index);
    Q_INVOKABLE void setVrr(bool enabled);
    Q_INVOKABLE void apply(const QString &name, int width, int height, double refreshRate, int x, int y, double scale);
    Q_INVOKABLE void setDisabled(const QString &name, bool disabled);

    Q_INVOKABLE void setNightLightEnabled(bool enabled);
    Q_INVOKABLE void setColorTemperature(int kelvin);
    Q_INVOKABLE void setNightLightSchedule(const QString &schedule);

signals:
    void changed();
    void selectedMonitorChanged();
    void availableModesChanged();
    void multiDisplayModeChanged();
    void brightnessChanged();
    void autoBrightnessChanged();
    void contentAdaptiveBrightnessChanged();
    void nightLightChanged();
    void colorTemperatureChanged();
    void scheduleChanged();

private:
    void parseJson(const QByteArray &data);
    void saveMonitorsLua();
    void applyHyprlandMonitor(const MonitorInfo &m);
    void readHardwareBrightness();
    void evaluateAutoBrightness();

    // Подписка на события Hyprland о появлении и пропаже мониторов.
    //
    // Список экранов до сих пор читался ровно один раз, в конструкторе.
    // Подключённый после запуска монитор страница не замечала никогда: там так
    // и оставалось "Single display", пока приложение не перезапустят.
    void listenForMonitorChanges();
    void connectEventSocket();

    QLocalSocket *m_events = nullptr;
    QTimer *m_monitorDebounce = nullptr;
    QTimer *m_eventRetry = nullptr;
    QByteArray m_eventBuffer;

    QList<MonitorInfo> m_monitors;
    int m_selectedIndex = 0;
    int m_multiDisplayModeIndex = 0;

    int m_brightness = 100;
    bool m_autoBrightnessEnabled = false;
    QString m_contentAdaptiveBrightness = QStringLiteral("On battery only");
    QTimer *m_autoBrightnessTimer = nullptr;

    bool m_nightLightEnabled = false;
    int m_colorTemperature = 4500;
    QString m_nightLightSchedule = QStringLiteral("Sunset to sunrise");
};

} // namespace gf
