#include "GamesModel.h"

#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QProcess>
#include <QStandardPaths>
#include <QTextStream>

namespace {

QString home()
{
    return QDir::homePath();
}

/// Есть ли программа в PATH. Ищем так же, как её будет искать оболочка:
/// спрашивать пакетный менеджер бесполезно — пакет может называться иначе,
/// чем команда, и стоять из другого источника.
bool inPath(const QString &command)
{
    return !QStandardPaths::findExecutable(command).isEmpty();
}

QString humanSize(qint64 bytes)
{
    if (bytes >= 1024LL * 1024 * 1024)
        return QStringLiteral("%1 GB").arg(bytes / double(1024LL * 1024 * 1024), 0, 'f', 1);
    if (bytes >= 1024 * 1024)
        return QStringLiteral("%1 MB").arg(bytes / double(1024 * 1024), 0, 'f', 0);
    return QStringLiteral("%1 KB").arg(bytes / 1024.0, 0, 'f', 0);
}

qint64 directorySize(const QString &path)
{
    // du, а не обход вручную: на каталоге данных совместимости обход по одному
    // файлу занимает секунды, а du отвечает сразу и считает так же.
    QProcess proc;
    proc.start(QStringLiteral("du"), { QStringLiteral("-sb"), path });
    if (!proc.waitForFinished(4000))
        return 0;
    const QByteArray out = proc.readAllStandardOutput();
    return out.split('\t').value(0).trimmed().toLongLong();
}

} // namespace

GamesModel::GamesModel(QObject *parent)
    : QObject(parent)
{
    refresh();
}

QString GamesModel::gamemodeConfigPath() const
{
    return home() + QStringLiteral("/.config/gamemode.ini");
}

QString GamesModel::compatDataPath() const
{
    return m_steamRoot.isEmpty() ? QString()
                                 : m_steamRoot + QStringLiteral("/steamapps/compatdata");
}

void GamesModel::refresh()
{
    scanTools();
    scanSteam();
}

void GamesModel::scanTools()
{
    // Подсказка установки — команда pacman этой машины. Ставить молча за
    // человека нечего: это система, а не настройка, и согласие спрашивается
    // в терминале.
    struct Tool { const char *id; const char *name; const char *command;
                  const char *hint; const char *install; };
    static const Tool known[] = {
        { "steam", "Steam", "steam",
          "The client itself: libraries, Proton and the games live under it",
          "sudo pacman -S steam" },
        { "gamemode", "GameMode", "gamemoded",
          "Raises the CPU governor and the game's priority while it runs",
          "sudo pacman -S gamemode lib32-gamemode" },
        { "gamescope", "gamescope", "gamescope",
          "A micro-compositor: fixed resolution, upscaling, framerate limit",
          "sudo pacman -S gamescope" },
        { "mangohud", "MangoHud", "mangohud",
          "On-screen framerate, frametimes and temperatures",
          "sudo pacman -S mangohud lib32-mangohud" },
        { "protontricks", "protontricks", "protontricks",
          "Winetricks for Proton prefixes, per game",
          "sudo pacman -S protontricks" },
        { "lutris", "Lutris", "lutris",
          "Launcher for everything that is not Steam",
          "sudo pacman -S lutris" },
    };

    QVariantList list;
    for (const Tool &tool : known) {
        QVariantMap entry;
        entry[QStringLiteral("id")] = QString::fromUtf8(tool.id);
        entry[QStringLiteral("name")] = QString::fromUtf8(tool.name);
        entry[QStringLiteral("present")] = inPath(QString::fromUtf8(tool.command));
        entry[QStringLiteral("hint")] = QString::fromUtf8(tool.hint);
        entry[QStringLiteral("install")] = QString::fromUtf8(tool.install);
        list.append(entry);
    }

    m_tools = list;
    emit toolsChanged();
}

void GamesModel::scanSteam()
{
    // Два обычных места установки. Оба проверяем, а не предполагаем одно:
    // ~/.steam обычно ссылка, но бывает и каталогом.
    const QStringList candidates = {
        home() + QStringLiteral("/.local/share/Steam"),
        home() + QStringLiteral("/.steam/steam"),
    };

    m_steamRoot.clear();
    for (const QString &path : candidates) {
        if (QFileInfo::exists(path + QStringLiteral("/steamapps"))) {
            m_steamRoot = path;
            break;
        }
    }
    m_steamPresent = !m_steamRoot.isEmpty();

    m_installedGames = 0;
    m_protonVersions.clear();
    m_compatDataSize.clear();

    m_installedTools = 0;

    if (m_steamPresent) {
        // Каждому установленному приложению соответствует appmanifest. Но не
        // всякое приложение — игра: среды выполнения Steam, сборки Proton и
        // общие библиотеки лежат там же. Считать их играми значит показать
        // человеку число втрое больше правды — на этой машине 11 против 3.
        //
        // Надёжного признака в самом файле нет (проверено сравнением ключей
        // игры и среды), поэтому различаем по installdir: у служебного его
        // имя задаёт Valve, и оно не переводится, в отличие от названия.
        QDir apps(m_steamRoot + QStringLiteral("/steamapps"));
        const QStringList manifests = apps.entryList({ QStringLiteral("appmanifest_*.acf") },
                                                     QDir::Files);
        for (const QString &manifest : manifests) {
            QFile file(apps.filePath(manifest));
            if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
                continue;
            }
            const QString text = QString::fromUtf8(file.readAll());
            const int at = text.indexOf(QStringLiteral("\"installdir\""));
            QString installDir;
            if (at >= 0) {
                const QStringList parts = text.mid(at).section(QLatin1Char('\n'), 0, 0)
                                              .split(QLatin1Char('"'), Qt::SkipEmptyParts);
                installDir = parts.value(parts.size() - 1).trimmed();
            }
            const bool isTool = installDir.startsWith(QStringLiteral("SteamLinuxRuntime"))
                             || installDir.startsWith(QStringLiteral("Proton"))
                             || installDir.startsWith(QStringLiteral("Steamworks"));
            if (isTool)
                ++m_installedTools;
            else
                ++m_installedGames;
        }

        QDir common(m_steamRoot + QStringLiteral("/steamapps/common"));
        const QStringList entries = common.entryList(QDir::Dirs | QDir::NoDotAndDotDot);
        for (const QString &entry : entries) {
            if (entry.startsWith(QStringLiteral("Proton"), Qt::CaseInsensitive))
                m_protonVersions.append(entry);
        }

        const QString compat = compatDataPath();
        if (QFileInfo::exists(compat))
            m_compatDataSize = humanSize(directorySize(compat));
    }

    emit steamChanged();
}

QStringList GamesModel::cpuGovernors() const
{
    QFile file(QStringLiteral(
        "/sys/devices/system/cpu/cpu0/cpufreq/scaling_available_governors"));
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text))
        return {};
    return QString::fromUtf8(file.readAll()).trimmed()
        .split(QLatin1Char(' '), Qt::SkipEmptyParts);
}

QString GamesModel::gamemodeValue(const QString &section, const QString &key) const
{
    QFile file(gamemodeConfigPath());
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text))
        return QString();

    QString current;
    QTextStream in(&file);
    while (!in.atEnd()) {
        const QString line = in.readLine().trimmed();
        if (line.startsWith(QLatin1Char('[')) && line.endsWith(QLatin1Char(']'))) {
            current = line.mid(1, line.size() - 2).trimmed();
            continue;
        }
        if (line.isEmpty() || line.startsWith(QLatin1Char(';')) || line.startsWith(QLatin1Char('#')))
            continue;
        const int eq = line.indexOf(QLatin1Char('='));
        if (eq <= 0)
            continue;
        if (current.compare(section, Qt::CaseInsensitive) == 0
            && line.left(eq).trimmed().compare(key, Qt::CaseInsensitive) == 0) {
            return line.mid(eq + 1).trimmed();
        }
    }
    return QString();
}

void GamesModel::setGamemodeValue(const QString &section, const QString &key,
                                  const QString &value)
{
    // Разбор и запись руками, а не QSettings.
    //
    // QSettings обходится с секцией General особым образом: группа с таким
    // именем сохраняется как [%General], чтобы отличаться от неявной. Файл
    // GameMode называет свою секцию именно general, и такой записи он не
    // поймёт. Поймано тестом, а не догадкой.
    const QString path = gamemodeConfigPath();
    QStringList lines;
    QFile file(path);
    if (file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        QTextStream in(&file);
        while (!in.atEnd())
            lines << in.readLine();
        file.close();
    }

    // Пустое значение убирает ключ, а не пишет пустоту: без ключа действует
    // встроенное умолчание GameMode, а «ключ=» он прочтёт как заданное.
    const bool removing = value.isEmpty();

    QString current;
    bool done = false;
    int sectionEnd = -1;
    for (int i = 0; i < lines.size(); ++i) {
        const QString trimmed = lines.at(i).trimmed();
        if (trimmed.startsWith(QLatin1Char('[')) && trimmed.endsWith(QLatin1Char(']'))) {
            if (current.compare(section, Qt::CaseInsensitive) == 0 && sectionEnd < 0)
                sectionEnd = i;
            current = trimmed.mid(1, trimmed.size() - 2).trimmed();
            continue;
        }
        const int eq = trimmed.indexOf(QLatin1Char('='));
        if (eq <= 0)
            continue;
        if (current.compare(section, Qt::CaseInsensitive) != 0
            || trimmed.left(eq).trimmed().compare(key, Qt::CaseInsensitive) != 0)
            continue;

        if (removing)
            lines.removeAt(i);
        else
            lines[i] = key + QLatin1Char('=') + value;
        done = true;
        break;
    }

    if (!done && !removing) {
        // Секции ещё нет — заводим её в конце, чужих не трогая.
        if (!lines.contains(QLatin1Char('[') + section + QLatin1Char(']'))) {
            if (!lines.isEmpty() && !lines.last().trimmed().isEmpty())
                lines << QString();
            lines << QLatin1Char('[') + section + QLatin1Char(']');
            lines << key + QLatin1Char('=') + value;
        } else {
            const int at = (sectionEnd >= 0) ? sectionEnd
                                             : lines.indexOf(QLatin1Char('[') + section + QLatin1Char(']')) + 1;
            lines.insert(at, key + QLatin1Char('=') + value);
        }
    }

    QDir().mkpath(QFileInfo(path).absolutePath());
    if (!file.open(QIODevice::WriteOnly | QIODevice::Text | QIODevice::Truncate))
        return;
    QTextStream out(&file);
    for (const QString &line : std::as_const(lines))
        out << line << '\n';
    file.close();

    emit gamemodeChanged();
}

void GamesModel::openPath(const QString &path)
{
    if (path.isEmpty())
        return;
    QProcess::startDetached(QStringLiteral("xdg-open"), { path });
}
