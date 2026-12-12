#include "MonitorModel.h"
#include <QDir>
#include <QFile>
#include <QJsonDocument>
#include <QProcess>
#include <QRegularExpression>
#include <QTextStream>
#include <QDebug>
#include <algorithm>
#include "SettingsStore.h"

namespace gf {

MonitorModel::MonitorModel(QObject *parent)
    : QAbstractListModel(parent)
{
    refresh();
    listenForMonitorChanges();
    readHardwareBrightness();

    m_autoBrightnessEnabled = SettingsStore::instance()->value(QStringLiteral("display.autoBrightness")).toBool();
    const QVariant cabcVal = SettingsStore::instance()->value(QStringLiteral("display.cabcMode"));
    if (cabcVal.isValid() && !cabcVal.toString().isEmpty()) {
        m_contentAdaptiveBrightness = cabcVal.toString();
    } else {
        m_contentAdaptiveBrightness = QStringLiteral("On battery only");
    }

    m_autoBrightnessTimer = new QTimer(this);
    m_autoBrightnessTimer->setInterval(15000);
    connect(m_autoBrightnessTimer, &QTimer::timeout, this, &MonitorModel::evaluateAutoBrightness);
    if (m_autoBrightnessEnabled) {
        m_autoBrightnessTimer->start();
    }

    // Check if hyprsunset daemon is active
    QProcess checkProcess;
    checkProcess.start("pgrep", {"-x", "hyprsunset"});
    if (checkProcess.waitForFinished(500) && checkProcess.exitCode() == 0) {
        m_nightLightEnabled = true;
    }
}

int MonitorModel::rowCount(const QModelIndex &parent) const
{
    if (parent.isValid()) return 0;
    return m_monitors.size();
}

QVariant MonitorModel::data(const QModelIndex &index, int role) const
{
    if (!index.isValid() || index.row() >= m_monitors.size())
        return QVariant();

    const auto &m = m_monitors[index.row()];
    switch (role) {
    case NameRole: return m.name;
    case DescriptionRole: return m.description;
    case WidthRole: return m.width;
    case HeightRole: return m.height;
    case RefreshRateRole: return m.refreshRate;
    case XRole: return m.x;
    case YRole: return m.y;
    case ScaleRole: return m.scale;
    case VrrRole: return m.vrr;
    case DisabledRole: return m.disabled;
    case FocusedRole: return m.focused;
    case AvailableModesRole: return m.availableModes;
    }
    return QVariant();
}

QHash<int, QByteArray> MonitorModel::roleNames() const
{
    return {
        {NameRole, "name"},
        {DescriptionRole, "description"},
        {WidthRole, "width"},
        {HeightRole, "height"},
        {RefreshRateRole, "refreshRate"},
        {XRole, "x"},
        {YRole, "y"},
        {ScaleRole, "scale"},
        {VrrRole, "vrr"},
        {DisabledRole, "disabled"},
        {FocusedRole, "focused"},
        {AvailableModesRole, "availableModes"}
    };
}

QString MonitorModel::selectedName() const
{
    if (m_selectedIndex >= 0 && m_selectedIndex < m_monitors.size())
        return m_monitors[m_selectedIndex].name;
    return QStringLiteral("Display");
}

QString MonitorModel::selectedDescription() const
{
    if (m_selectedIndex >= 0 && m_selectedIndex < m_monitors.size())
        return m_monitors[m_selectedIndex].description;
    return QStringLiteral("Connected Display");
}

int MonitorModel::selectedWidth() const
{
    if (m_selectedIndex >= 0 && m_selectedIndex < m_monitors.size())
        return m_monitors[m_selectedIndex].width;
    return 1920;
}

int MonitorModel::selectedHeight() const
{
    if (m_selectedIndex >= 0 && m_selectedIndex < m_monitors.size())
        return m_monitors[m_selectedIndex].height;
    return 1080;
}

double MonitorModel::selectedRefreshRate() const
{
    if (m_selectedIndex >= 0 && m_selectedIndex < m_monitors.size())
        return m_monitors[m_selectedIndex].refreshRate;
    return 60.0;
}

double MonitorModel::selectedScale() const
{
    if (m_selectedIndex >= 0 && m_selectedIndex < m_monitors.size())
        return m_monitors[m_selectedIndex].scale;
    return 1.0;
}

bool MonitorModel::selectedVrr() const
{
    if (m_selectedIndex >= 0 && m_selectedIndex < m_monitors.size())
        return m_monitors[m_selectedIndex].vrr;
    return false;
}

bool MonitorModel::selectedDisabled() const
{
    if (m_selectedIndex >= 0 && m_selectedIndex < m_monitors.size())
        return m_monitors[m_selectedIndex].disabled;
    return false;
}

QStringList MonitorModel::monitorLabels() const
{
    QStringList labels;
    for (int i = 0; i < m_monitors.size(); ++i) {
        const auto &m = m_monitors[i];
        QString shortType = m.name.startsWith(QLatin1String("eDP")) ? QStringLiteral("Built-in")
                                                                    : QStringLiteral("External");
        QString label = QString::number(i + 1) + QStringLiteral(" | ") + shortType + QStringLiteral(" (") + m.name + QStringLiteral(")");
        if (m.disabled) {
            label += QStringLiteral(" [Off]");
        } else if (m.focused) {
            label += QStringLiteral(" [Active]");
        }
        labels.append(label);
    }
    if (labels.isEmpty()) {
        labels << QStringLiteral("1 | Built-in (eDP-1)");
    }
    return labels;
}

QStringList MonitorModel::multiDisplayModes() const
{
    QStringList modes;
    if (m_monitors.size() < 2) {
        modes << QStringLiteral("Single display");
        return modes;
    }

    modes << QStringLiteral("Extend displays");
    modes << QStringLiteral("Duplicate displays");

    for (int i = 0; i < m_monitors.size(); ++i) {
        QString shortType = m_monitors[i].name.startsWith(QLatin1String("eDP")) ? QStringLiteral("Built-in (%1)").arg(m_monitors[i].name)
                                                                               : QStringLiteral("External (%1)").arg(m_monitors[i].name);
        modes << QStringLiteral("Only %1").arg(shortType);
    }
    return modes;
}

void MonitorModel::setMultiDisplayMode(int modeIndex)
{
    if (m_monitors.size() < 2) return;
    m_multiDisplayModeIndex = modeIndex;

    if (modeIndex == 0) {
        // Extend: enable all, side-by-side
        for (int i = 0; i < m_monitors.size(); ++i) {
            m_monitors[i].disabled = false;
            m_monitors[i].mirrorOf = QStringLiteral("none");
            QString pos = (i == 0) ? QStringLiteral("0x0") : QStringLiteral("auto-right");
            QString modeStr = QString::number(m_monitors[i].width > 0 ? m_monitors[i].width : 1920) + "x" +
                              QString::number(m_monitors[i].height > 0 ? m_monitors[i].height : 1080) + "@" +
                              QString::number(m_monitors[i].refreshRate > 0 ? m_monitors[i].refreshRate : 60, 'f', 2);

            QString luaCmd = QStringLiteral("hl.monitor({ output = '%1', mode = '%2', position = '%3', scale = %4, disabled = false })")
                                .arg(m_monitors[i].name).arg(modeStr).arg(pos).arg(m_monitors[i].scale > 0 ? m_monitors[i].scale : 1.0);
            QProcess::startDetached(QStringLiteral("hyprctl"), {QStringLiteral("eval"), luaCmd});
        }
    } else if (modeIndex == 1) {
        // Duplicate (Mirror)
        m_monitors[0].disabled = false;
        m_monitors[0].mirrorOf = QStringLiteral("none");
        QString mode0 = QString::number(m_monitors[0].width > 0 ? m_monitors[0].width : 1920) + "x" +
                        QString::number(m_monitors[0].height > 0 ? m_monitors[0].height : 1080) + "@" +
                        QString::number(m_monitors[0].refreshRate > 0 ? m_monitors[0].refreshRate : 60, 'f', 2);
        QProcess::startDetached(QStringLiteral("hyprctl"), {QStringLiteral("eval"),
            QStringLiteral("hl.monitor({ output = '%1', mode = '%2', position = '0x0', scale = %3, disabled = false })")
            .arg(m_monitors[0].name).arg(mode0).arg(m_monitors[0].scale)});

        for (int i = 1; i < m_monitors.size(); ++i) {
            m_monitors[i].disabled = false;
            m_monitors[i].mirrorOf = m_monitors[0].name;
            QProcess::startDetached(QStringLiteral("hyprctl"), {QStringLiteral("eval"),
                QStringLiteral("hl.monitor({ output = '%1', mode = 'preferred', position = '0x0', scale = %2, mirror = '%3', disabled = false })")
                .arg(m_monitors[i].name).arg(m_monitors[i].scale).arg(m_monitors[0].name)});
        }
    } else {
        // Show only on N (modeIndex 2 -> monitor 0, modeIndex 3 -> monitor 1, etc.)
        int activeIdx = modeIndex - 2;
        for (int i = 0; i < m_monitors.size(); ++i) {
            if (i == activeIdx) {
                m_monitors[i].disabled = false;
                m_monitors[i].mirrorOf = QStringLiteral("none");
                QString modeStr = QString::number(m_monitors[i].width > 0 ? m_monitors[i].width : 1920) + "x" +
                                  QString::number(m_monitors[i].height > 0 ? m_monitors[i].height : 1080) + "@" +
                                  QString::number(m_monitors[i].refreshRate > 0 ? m_monitors[i].refreshRate : 60, 'f', 2);
                QProcess::startDetached(QStringLiteral("hyprctl"), {QStringLiteral("eval"),
                    QStringLiteral("hl.monitor({ output = '%1', mode = '%2', position = '0x0', scale = %3, disabled = false })")
                    .arg(m_monitors[i].name).arg(modeStr).arg(m_monitors[i].scale)});
            } else {
                m_monitors[i].disabled = true;
                QProcess::startDetached(QStringLiteral("hyprctl"), {QStringLiteral("eval"),
                    QStringLiteral("hl.monitor({ output = '%1', disabled = true })").arg(m_monitors[i].name)});
            }
        }
    }

    saveMonitorsLua();
    emit changed();
    emit selectedMonitorChanged();
    emit multiDisplayModeChanged();
}

QString MonitorModel::currentResolutionText() const
{
    const int w = selectedWidth();
    const int h = selectedHeight();
    const QString prefix = QString::number(w) + QStringLiteral(" × ") + QString::number(h);
    const QStringList avail = availableResolutions();
    for (const QString &res : avail) {
        if (res.startsWith(prefix))
            return res;
    }
    return prefix;
}

QString MonitorModel::currentRefreshRateText() const
{
    double rate = selectedRefreshRate();
    int rounded = qRound(rate);
    return QString::number(rounded) + QStringLiteral(" Hz");
}

QString MonitorModel::currentScaleText() const
{
    const double sc = selectedScale();
    if (qFuzzyCompare(sc, 1.0)) return QStringLiteral("100% (Default)");
    if (qFuzzyCompare(sc, 1.25)) return QStringLiteral("125%");
    if (qFuzzyCompare(sc, 1.5)) return QStringLiteral("150%");
    if (qFuzzyCompare(sc, 1.75)) return QStringLiteral("175%");
    if (qFuzzyCompare(sc, 2.0)) return QStringLiteral("200%");
    return QString::number(sc * 100, 'f', 0) + QStringLiteral("%");
}

QStringList MonitorModel::availableResolutions() const
{
    return QStringList{
        QStringLiteral("3840 × 2160 (4K UHD)"),
        QStringLiteral("2560 × 1440 (2K QHD)"),
        QStringLiteral("1920 × 1200 (16:10)"),
        QStringLiteral("1920 × 1080 (16:9 FHD)"),
        QStringLiteral("1680 × 1050 (16:10)"),
        QStringLiteral("1600 × 900 (16:9)"),
        QStringLiteral("1440 × 900 (16:10)"),
        QStringLiteral("1366 × 768 (16:9)"),
        QStringLiteral("1280 × 1024 (5:4)"),
        QStringLiteral("1280 × 800 (16:10)"),
        QStringLiteral("1280 × 720 (16:9 HD)"),
        QStringLiteral("1024 × 768 (4:3)"),
        QStringLiteral("800 × 600 (4:3)")
    };
}

QStringList MonitorModel::availableRefreshRates() const
{
    QList<int> supported;

    if (m_selectedIndex >= 0 && m_selectedIndex < m_monitors.size()) {
        const auto &modes = m_monitors[m_selectedIndex].availableModes;
        int currentW = m_monitors[m_selectedIndex].width;
        int currentH = m_monitors[m_selectedIndex].height;
        if (currentW <= 0) currentW = 1920;
        if (currentH <= 0) currentH = 1080;

        for (const QString &mode : modes) {
            QStringList parts = mode.split(QLatin1Char('@'));
            if (parts.size() >= 2) {
                QString resPart = parts[0];
                if (resPart.contains(QStringLiteral("x"))) {
                    QStringList wh = resPart.split(QLatin1Char('x'));
                    if (wh.size() >= 2) {
                        int w = wh[0].toInt();
                        int h = wh[1].toInt();
                        if (w != currentW || h != currentH) {
                            // Filter only refresh rates supported at native/current resolution
                            continue;
                        }
                    }
                }

                QString rateStr = parts[1];
                rateStr.remove(QStringLiteral("Hz"));
                double rawRate = rateStr.trimmed().toDouble();
                int rounded = qRound(rawRate);
                if (rounded >= 45 && !supported.contains(rounded)) {
                    supported.append(rounded);
                }
            }
        }
    }

    if (supported.isEmpty()) {
        supported = {240, 165, 144, 120, 60};
    }

    std::sort(supported.begin(), supported.end(), std::greater<int>());

    QStringList result;
    for (int rate : supported) {
        result.append(QString::number(rate) + QStringLiteral(" Hz"));
    }
    return result;
}

void MonitorModel::selectMonitor(int index)
{
    if (index >= 0 && index < m_monitors.size() && m_selectedIndex != index) {
        m_selectedIndex = index;
        emit selectedMonitorChanged();
        emit availableModesChanged();
    }
}

void MonitorModel::listenForMonitorChanges()
{
    // Hyprland рассказывает о своих событиях во второй сокет. Слушаем его, а не
    // опрашиваем hyprctl по таймеру: опрос на каждые пару секунд поднимал бы
    // процесс впустую, а монитор подключают раз в день.
    m_monitorDebounce = new QTimer(this);
    m_monitorDebounce->setSingleShot(true);
    // Одно подключение даёт очередь событий — monitoradded, потом смена
    // раскладки. Собираем их в один пересчёт.
    m_monitorDebounce->setInterval(250);
    connect(m_monitorDebounce, &QTimer::timeout, this, [this] {
        refresh();
        Q_EMIT multiDisplayModeChanged();
        Q_EMIT availableModesChanged();
    });

    m_eventRetry = new QTimer(this);
    m_eventRetry->setSingleShot(true);
    m_eventRetry->setInterval(3000);
    connect(m_eventRetry, &QTimer::timeout, this, &MonitorModel::connectEventSocket);

    m_events = new QLocalSocket(this);
    connect(m_events, &QLocalSocket::readyRead, this, [this] {
        m_eventBuffer.append(m_events->readAll());
        int cut = 0;
        while ((cut = m_eventBuffer.indexOf('\n')) >= 0) {
            const QByteArray line = m_eventBuffer.left(cut);
            m_eventBuffer.remove(0, cut + 1);
            if (line.startsWith("monitoradded") || line.startsWith("monitorremoved")) {
                m_monitorDebounce->start();
            }
        }
    });
    // Сокет переживает перезапуск компоновщика: если он пропал, пробуем снова,
    // а не остаёмся молча без событий до конца сеанса.
    connect(m_events, &QLocalSocket::disconnected, this, [this] { m_eventRetry->start(); });
    connect(m_events, &QLocalSocket::errorOccurred, this,
            [this](QLocalSocket::LocalSocketError) { m_eventRetry->start(); });

    connectEventSocket();
}

void MonitorModel::connectEventSocket()
{
    if (!m_events || m_events->state() != QLocalSocket::UnconnectedState) {
        return;
    }
    const QByteArray runtime = qgetenv("XDG_RUNTIME_DIR");
    const QByteArray signature = qgetenv("HYPRLAND_INSTANCE_SIGNATURE");
    if (runtime.isEmpty() || signature.isEmpty()) {
        return;
    }
    m_eventBuffer.clear();
    m_events->connectToServer(QString::fromLocal8Bit(runtime) + QStringLiteral("/hypr/")
                              + QString::fromLocal8Bit(signature)
                              + QStringLiteral("/.socket2.sock"));
}

void MonitorModel::refresh()
{
    QProcess process;
    process.start("hyprctl", {"monitors", "all", "-j"});
    process.waitForFinished(1500);

    if (process.exitStatus() == QProcess::NormalExit && process.exitCode() == 0) {
        parseJson(process.readAllStandardOutput());
    }
}

void MonitorModel::parseJson(const QByteArray &data)
{
    QJsonDocument doc = QJsonDocument::fromJson(data);
    if (!doc.isArray()) return;

    beginResetModel();
    m_monitors.clear();
    QJsonArray arr = doc.array();
    int focusedIdx = 0;
    int disabledCount = 0;
    int singleActiveIdx = -1;

    for (int i = 0; i < arr.size(); ++i) {
        QJsonObject obj = arr[i].toObject();
        MonitorInfo m;
        m.name = obj["name"].toString();
        m.description = obj["description"].toString();
        m.width = obj["width"].toInt();
        m.height = obj["height"].toInt();
        m.refreshRate = obj["refreshRate"].toDouble();
        m.x = obj["x"].toInt();
        m.y = obj["y"].toInt();
        m.scale = obj["scale"].toDouble();
        m.vrr = obj["vrr"].toBool();
        m.disabled = obj["disabled"].toBool();
        m.focused = obj["focused"].toBool();
        m.mirrorOf = obj["mirrorOf"].toString();

        if (m.focused) {
            focusedIdx = i;
        }
        if (m.disabled) {
            disabledCount++;
        } else {
            singleActiveIdx = i;
        }
        
        QJsonArray modes = obj["availableModes"].toArray();
        for (const auto &modeVal : modes) {
            m.availableModes.append(modeVal.toString());
        }
        m_monitors.append(m);
    }
    endResetModel();

    if (!m_monitors.isEmpty()) {
        m_selectedIndex = focusedIdx;
    }

    if (m_monitors.size() >= 2) {
        if (disabledCount == m_monitors.size() - 1 && singleActiveIdx >= 0) {
            m_multiDisplayModeIndex = singleActiveIdx + 2;
        } else {
            bool isMirror = false;
            for (const auto &mon : m_monitors) {
                if (mon.mirrorOf != QStringLiteral("none") && !mon.mirrorOf.isEmpty()) {
                    isMirror = true;
                    break;
                }
            }
            m_multiDisplayModeIndex = isMirror ? 1 : 0;
        }
    }

    emit changed();
    emit selectedMonitorChanged();
    emit availableModesChanged();
    emit multiDisplayModeChanged();
}

void MonitorModel::applyHyprlandMonitor(const MonitorInfo &m)
{
    const QString modeStr = QString::number(m.width) + QStringLiteral("x") + QString::number(m.height) + QStringLiteral("@") + QString::number(m.refreshRate, 'f', 2);
    const QString posStr = QString::number(m.x) + QStringLiteral("x") + QString::number(m.y);
    const QString luaCmd = QStringLiteral("hl.monitor({ output = '%1', mode = '%2', position = '%3', scale = %4, disabled = false })")
                                .arg(m.name)
                                .arg(modeStr)
                                .arg(posStr)
                                .arg(m.scale);

    QProcess::startDetached(QStringLiteral("hyprctl"), {QStringLiteral("eval"), luaCmd});
    saveMonitorsLua();
}

void MonitorModel::saveMonitorsLua()
{
    const QString path = QDir::homePath() + QStringLiteral("/.config/hypr/monitors.lua");
    QFile file(path);
    if (file.open(QIODevice::WriteOnly | QIODevice::Text)) {
        QTextStream out(&file);
        out << "-- Generated by Quasar Control Center with Safe Fallback Protection\n";
        out << "local function is_external_connected()\n";
        out << "    local p = io.popen(\"ls /sys/class/drm/card*-*/status 2>/dev/null\")\n";
        out << "    if not p then return false end\n";
        out << "    for line in p:lines() do\n";
        out << "        if not line:find(\"eDP\") then\n";
        out << "            local sf = io.open(line, \"r\")\n";
        out << "            if sf then\n";
        out << "                local st = sf:read(\"*l\")\n";
        out << "                sf:close()\n";
        // Ровно равенство, а не поиск подстроки.
        //
        // Здесь стояло st:find("connected"), а слово "disconnected" эту
        // подстроку содержит — Lua находит её с четвёртой позиции. Значит
        // has_external получался истинным всегда, даже когда внешнего экрана
        // нет вовсе: в системе всегда есть хотя бы один незанятый разъём, и он
        // отвечает "disconnected". Hyprland из-за этого всегда применял ветку
        // с внешним монитором.
        out << "                if st == \"connected\" then\n";
        out << "                    p:close()\n";
        out << "                    return true\n";
        out << "                end\n";
        out << "            end\n";
        out << "        end\n";
        out << "    end\n";
        out << "    p:close()\n";
        out << "    return false\n";
        out << "end\n\n";
        out << "local has_external = is_external_connected()\n\n";
        out << "if not has_external then\n";
        out << "    -- Fallback: laptop screen MUST ALWAYS be active when no external monitor is attached\n";
        out << "    hl.monitor({ output = 'eDP-1', mode = 'preferred', position = '0x0', scale = 1, disabled = false })\n";
        out << "else\n";
        out << "    -- Profile with external monitor connected\n";
        for (const auto &m : m_monitors) {
            if (m.disabled) {
                out << QStringLiteral("    hl.monitor({ output = '%1', disabled = true })\n").arg(m.name);
            } else {
                // Вырожденную геометрию не записываем.
                //
                // width и height у монитора, которого сейчас нет на месте,
                // равны нулю, а x и y — минус единице. Отсюда в конфиге
                // появлялась строка mode = '0x0@60.00', position = '-1x-1', и
                // Hyprland честно пытался её применить к живому экрану, когда
                // тот подключали. "preferred" и "auto" значат «спроси у самого
                // монитора» — единственный осмысленный ответ, когда своих
                // чисел нет.
                const bool sane = m.width > 0 && m.height > 0 && m.refreshRate > 0;
                const QString modeStr = sane
                    ? QString::number(m.width) + QStringLiteral("x") + QString::number(m.height)
                      + QStringLiteral("@") + QString::number(m.refreshRate, 'f', 2)
                    : QStringLiteral("preferred");
                const QString posStr = (m.x >= 0 && m.y >= 0)
                    ? QString::number(m.x) + QStringLiteral("x") + QString::number(m.y)
                    : QStringLiteral("auto");
                if (m.mirrorOf != QStringLiteral("none") && !m.mirrorOf.isEmpty()) {
                    out << QStringLiteral("    hl.monitor({ output = '%1', mode = 'preferred', position = '0x0', scale = %2, mirror = '%3', disabled = false })\n")
                                .arg(m.name).arg(m.scale).arg(m.mirrorOf);
                } else {
                    out << QStringLiteral("    hl.monitor({ output = '%1', mode = '%2', position = '%3', scale = %4, disabled = false })\n")
                                .arg(m.name)
                                .arg(modeStr)
                                .arg(posStr)
                                .arg(m.scale);
                }
            }
        }
        out << "end\n";
    }
}

void MonitorModel::setResolution(const QString &resStr)
{
    if (m_selectedIndex < 0 || m_selectedIndex >= m_monitors.size()) return;

    QRegularExpression re(QStringLiteral("(\\d+)\\s*[x×]\\s*(\\d+)"));
    QRegularExpressionMatch match = re.match(resStr);
    if (match.hasMatch()) {
        int w = match.captured(1).toInt();
        int h = match.captured(2).toInt();
        if (w > 0 && h > 0) {
            m_monitors[m_selectedIndex].width = w;
            m_monitors[m_selectedIndex].height = h;
            applyHyprlandMonitor(m_monitors[m_selectedIndex]);
            emit dataChanged(index(m_selectedIndex), index(m_selectedIndex));
            emit selectedMonitorChanged();
            emit availableModesChanged();
        }
    }
}

void MonitorModel::setRefreshRate(const QString &rateStr)
{
    if (m_selectedIndex < 0 || m_selectedIndex >= m_monitors.size()) return;

    QString clean = rateStr;
    clean.remove(QStringLiteral("Hz"));
    int targetRounded = clean.trimmed().toInt();
    if (targetRounded <= 0) return;

    double exactRate = static_cast<double>(targetRounded);
    const auto &modes = m_monitors[m_selectedIndex].availableModes;
    for (const QString &mode : modes) {
        QStringList parts = mode.split(QLatin1Char('@'));
        if (parts.size() >= 2) {
            QString rStr = parts[1];
            rStr.remove(QStringLiteral("Hz"));
            double r = rStr.trimmed().toDouble();
            if (qRound(r) == targetRounded) {
                exactRate = r;
                break;
            }
        }
    }

    m_monitors[m_selectedIndex].refreshRate = exactRate;
    applyHyprlandMonitor(m_monitors[m_selectedIndex]);
    emit dataChanged(index(m_selectedIndex), index(m_selectedIndex));
    emit selectedMonitorChanged();
}

void MonitorModel::setScale(double scale)
{
    if (m_selectedIndex < 0 || m_selectedIndex >= m_monitors.size()) return;
    if (scale <= 0.0) scale = 1.0;

    m_monitors[m_selectedIndex].scale = scale;
    applyHyprlandMonitor(m_monitors[m_selectedIndex]);
    emit dataChanged(index(m_selectedIndex), index(m_selectedIndex));
    emit selectedMonitorChanged();
}

void MonitorModel::setScaleFromIndex(int index)
{
    double scales[] = {1.0, 1.25, 1.5, 1.75, 2.0};
    if (index >= 0 && index < 5) {
        setScale(scales[index]);
    }
}

void MonitorModel::setVrr(bool enabled)
{
    if (m_selectedIndex < 0 || m_selectedIndex >= m_monitors.size()) return;

    m_monitors[m_selectedIndex].vrr = enabled;
    const QString luaCmd = QStringLiteral("hl.config({ misc = { vrr = %1 } })").arg(enabled ? 1 : 0);
    QProcess::startDetached(QStringLiteral("hyprctl"), {QStringLiteral("eval"), luaCmd});
    emit dataChanged(index(m_selectedIndex), index(m_selectedIndex));
    emit selectedMonitorChanged();
}

void MonitorModel::apply(const QString &name, int width, int height, double refreshRate, int x, int y, double scale)
{
    for (int i = 0; i < m_monitors.size(); ++i) {
        if (m_monitors[i].name == name) {
            m_monitors[i].width = width;
            m_monitors[i].height = height;
            m_monitors[i].refreshRate = refreshRate;
            m_monitors[i].x = x;
            m_monitors[i].y = y;
            m_monitors[i].scale = scale;
            applyHyprlandMonitor(m_monitors[i]);
            emit dataChanged(index(i), index(i));
            if (m_selectedIndex == i)
                emit selectedMonitorChanged();
            break;
        }
    }
}

void MonitorModel::setDisabled(const QString &name, bool disabled)
{
    for (int i = 0; i < m_monitors.size(); ++i) {
        if (m_monitors[i].name == name) {
            m_monitors[i].disabled = disabled;
            if (disabled) {
                QProcess::startDetached(QStringLiteral("hyprctl"), {QStringLiteral("eval"),
                    QStringLiteral("hl.monitor({ output = '%1', disabled = true })").arg(name)});
            } else {
                applyHyprlandMonitor(m_monitors[i]);
            }
            saveMonitorsLua();
            emit dataChanged(index(i), index(i));
            break;
        }
    }
}

void MonitorModel::setNightLightEnabled(bool enabled)
{
    m_nightLightEnabled = enabled;

    if (enabled) {
        QProcess::execute(QStringLiteral("pkill"), {QStringLiteral("-9"), QStringLiteral("hyprsunset")});
        QProcess::startDetached(QStringLiteral("hyprsunset"), {QStringLiteral("-t"), QString::number(m_colorTemperature)});
    } else {
        QProcess::startDetached(QStringLiteral("hyprctl"), {QStringLiteral("hyprsunset"), QStringLiteral("identity")});
        QProcess::execute(QStringLiteral("pkill"), {QStringLiteral("-9"), QStringLiteral("hyprsunset")});
    }
    emit nightLightChanged();
}

void MonitorModel::setColorTemperature(int kelvin)
{
    if (m_colorTemperature == kelvin) return;
    m_colorTemperature = kelvin;
    emit colorTemperatureChanged();

    if (m_nightLightEnabled) {
        QProcess proc;
        proc.start(QStringLiteral("pgrep"), {QStringLiteral("-x"), QStringLiteral("hyprsunset")});
        if (proc.waitForFinished(300) && proc.exitCode() == 0) {
            QProcess::startDetached(QStringLiteral("hyprctl"), {QStringLiteral("hyprsunset"), QStringLiteral("temperature"), QString::number(kelvin)});
        } else {
            QProcess::startDetached(QStringLiteral("hyprsunset"), {QStringLiteral("-t"), QString::number(kelvin)});
        }
    }
}

void MonitorModel::readHardwareBrightness()
{
    QDir backlightDir(QStringLiteral("/sys/class/backlight"));
    QStringList devices = backlightDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot);
    if (devices.isEmpty()) {
        m_brightness = 100;
        emit brightnessChanged();
        return;
    }

    const QString devPath = QStringLiteral("/sys/class/backlight/") + devices.first();
    QFile bFile(devPath + QStringLiteral("/brightness"));
    QFile mFile(devPath + QStringLiteral("/max_brightness"));

    int raw = 0, maxVal = 1;
    if (bFile.open(QIODevice::ReadOnly | QIODevice::Text)) {
        raw = bFile.readAll().trimmed().toInt();
        bFile.close();
    }
    if (mFile.open(QIODevice::ReadOnly | QIODevice::Text)) {
        maxVal = mFile.readAll().trimmed().toInt();
        mFile.close();
    }

    if (maxVal > 0) {
        int pct = qRound((raw * 100.0) / maxVal);
        m_brightness = std::clamp(pct, 1, 100);
        emit brightnessChanged();
    }
}

void MonitorModel::setBrightness(int pct)
{
    int clamped = std::clamp(pct, 1, 100);
    if (m_brightness == clamped) return;

    m_brightness = clamped;
    emit brightnessChanged();

    QProcess::startDetached(QStringLiteral("brightnessctl"), {QStringLiteral("set"), QString::number(clamped) + QStringLiteral("%"), QStringLiteral("--quiet")});
}

void MonitorModel::setAutoBrightnessEnabled(bool enabled)
{
    if (m_autoBrightnessEnabled == enabled) return;
    m_autoBrightnessEnabled = enabled;
    SettingsStore::instance()->setValue(QStringLiteral("display.autoBrightness"), enabled);
    emit autoBrightnessChanged();

    if (enabled) {
        if (!m_autoBrightnessTimer->isActive()) m_autoBrightnessTimer->start();
        evaluateAutoBrightness();
    } else {
        m_autoBrightnessTimer->stop();
    }
}

void MonitorModel::setContentAdaptiveBrightness(const QString &mode)
{
    if (m_contentAdaptiveBrightness == mode) return;
    m_contentAdaptiveBrightness = mode;
    SettingsStore::instance()->setValue(QStringLiteral("display.cabcMode"), mode);
    emit contentAdaptiveBrightnessChanged();

    if (m_autoBrightnessEnabled) {
        evaluateAutoBrightness();
    }
}

void MonitorModel::evaluateAutoBrightness()
{
    if (!m_autoBrightnessEnabled) return;

    // Check battery discharging status
    bool onBattery = false;
    QDir powerDir(QStringLiteral("/sys/class/power_supply"));
    for (const QString &entry : powerDir.entryList(QDir::Dirs | QDir::NoDotAndDotDot)) {
        if (entry.startsWith(QStringLiteral("BAT"))) {
            QFile statFile(QStringLiteral("/sys/class/power_supply/") + entry + QStringLiteral("/status"));
            if (statFile.open(QIODevice::ReadOnly | QIODevice::Text)) {
                QString status = QString::fromUtf8(statFile.readAll()).trimmed();
                if (status.compare(QStringLiteral("Discharging"), Qt::CaseInsensitive) == 0) {
                    onBattery = true;
                }
                statFile.close();
            }
        }
    }

    // Circadian solar curve: high during daylight (10:00-16:00), tapering smoothly to night
    QTime now = QTime::currentTime();
    int hour = now.hour();
    int minute = now.minute();
    double timeOfDay = hour + (minute / 60.0);

    int targetPct = 80;
    if (timeOfDay >= 6.0 && timeOfDay < 10.0) {
        // Morning ramp up (45% -> 90%)
        double factor = (timeOfDay - 6.0) / 4.0;
        targetPct = static_cast<int>(45 + factor * 45);
    } else if (timeOfDay >= 10.0 && timeOfDay < 17.0) {
        // Daytime full luminance
        targetPct = 95;
    } else if (timeOfDay >= 17.0 && timeOfDay < 22.0) {
        // Evening warm down (95% -> 40%)
        double factor = (timeOfDay - 17.0) / 5.0;
        targetPct = static_cast<int>(95 - factor * 55);
    } else {
        // Nighttime comfortable dim (35%)
        targetPct = 35;
    }

    // Content-aware adaptive battery governor
    if ((m_contentAdaptiveBrightness == QStringLiteral("Always")) ||
        (m_contentAdaptiveBrightness == QStringLiteral("On battery only") && onBattery)) {
        targetPct = qRound(targetPct * 0.85); // 15% power savings curve
    }

    setBrightness(targetPct);
}

void MonitorModel::setNightLightSchedule(const QString &schedule)
{
    if (m_nightLightSchedule == schedule) return;
    m_nightLightSchedule = schedule;
    emit scheduleChanged();
}

} // namespace gf
