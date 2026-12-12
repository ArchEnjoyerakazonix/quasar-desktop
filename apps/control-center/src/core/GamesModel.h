#pragma once

#include <QObject>
#include <QQmlEngine>
#include <QVariantList>

/// Игровая оснастка машины: что установлено, как настроен GameMode, что знает
/// Steam.
///
/// Ничего своего здесь не хранится. GameMode читает ~/.config/gamemode.ini —
/// туда и пишем; список Proton и размер данных совместимости берутся из
/// каталогов Steam; присутствие инструментов проверяется поиском их в PATH.
/// Настройка, которую никто не читает, хуже отсутствующей.
class GamesModel : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    /// [{ id, name, present, hint, install }] — инструменты и их наличие.
    Q_PROPERTY(QVariantList tools READ tools NOTIFY toolsChanged)

    Q_PROPERTY(bool steamPresent READ steamPresent NOTIFY steamChanged)
    Q_PROPERTY(QString steamRoot READ steamRoot NOTIFY steamChanged)
    Q_PROPERTY(int installedGames READ installedGames NOTIFY steamChanged)
    /// Сколько из установленного — не игры: среды выполнения Steam, сборки
    /// Proton и общие библиотеки. Раньше они считались играми, и число в
    /// интерфейсе было втрое больше правды.
    Q_PROPERTY(int installedTools READ installedTools NOTIFY steamChanged)
    /// Регуляторы частоты, которые есть у этого процессора. Список спрошен у
    /// ядра: предложить чужой значит записать в конфиг то, чего система не
    /// умеет. На этой машине их два, а не три.
    Q_PROPERTY(QStringList cpuGovernors READ cpuGovernors CONSTANT)
    Q_PROPERTY(QStringList protonVersions READ protonVersions NOTIFY steamChanged)
    Q_PROPERTY(QString compatDataSize READ compatDataSize NOTIFY steamChanged)
    Q_PROPERTY(QString compatDataPath READ compatDataPath NOTIFY steamChanged)

    /// Путь к файлу настроек GameMode — показываем его прямо, чтобы человек
    /// знал, что именно правится.
    Q_PROPERTY(QString gamemodeConfigPath READ gamemodeConfigPath CONSTANT)

public:
    explicit GamesModel(QObject *parent = nullptr);

    QVariantList tools() const { return m_tools; }
    bool steamPresent() const { return m_steamPresent; }
    QString steamRoot() const { return m_steamRoot; }
    int installedGames() const { return m_installedGames; }
    int installedTools() const { return m_installedTools; }
    QStringList cpuGovernors() const;
    QStringList protonVersions() const { return m_protonVersions; }
    QString compatDataSize() const { return m_compatDataSize; }
    QString compatDataPath() const;
    QString gamemodeConfigPath() const;

    /// Значение из gamemode.ini. Пусто значит «в файле его нет», и тогда
    /// действует встроенное умолчание самого GameMode, а не наше.
    Q_INVOKABLE QString gamemodeValue(const QString &section, const QString &key) const;
    Q_INVOKABLE void setGamemodeValue(const QString &section, const QString &key,
                                      const QString &value);

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void openPath(const QString &path);

signals:
    void toolsChanged();
    void steamChanged();
    void gamemodeChanged();

private:
    void scanTools();
    void scanSteam();

    QVariantList m_tools;
    bool m_steamPresent = false;
    QString m_steamRoot;
    int m_installedGames = 0;
    int m_installedTools = 0;
    QStringList m_protonVersions;
    QString m_compatDataSize;
};
