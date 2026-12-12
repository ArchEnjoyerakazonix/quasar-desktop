#include <QtTest>
#include <QGuiApplication>
#include <QTemporaryDir>
#include <QDir>
#include <QFile>

#include "GamesModel.h"

/// Настройки GameMode живут в его собственном файле, а не в наших.
///
/// Проверяется то, что легко сломать правкой: что пустое значение убирает
/// ключ, а не пишет пустоту (это разные вещи — без ключа действует
/// встроенное умолчание самого GameMode), и что написанное читается обратно.
class TestGamesModel : public QObject
{
    Q_OBJECT

private slots:
    void initTestCase();
    void configPathIsGameModesOwn();
    void missingFileMeansAgentsOwnDefault();
    void valuesSurviveAWriteAndARead();
    void emptyValueRemovesTheKeyRatherThanBlankingIt();
    void toolsAreReportedForEveryKnownName();
    void governorsComeFromTheKernelNotFromUs();

private:
    QTemporaryDir m_home;
};

void TestGamesModel::initTestCase()
{
    QVERIFY(m_home.isValid());
    // Свой HOME: тест не должен ни читать, ни портить настоящий gamemode.ini.
    qputenv("HOME", m_home.path().toUtf8());
    QDir().mkpath(m_home.path() + QStringLiteral("/.config"));
}

void TestGamesModel::configPathIsGameModesOwn()
{
    GamesModel model;
    QCOMPARE(model.gamemodeConfigPath(),
             m_home.path() + QStringLiteral("/.config/gamemode.ini"));
}

void TestGamesModel::missingFileMeansAgentsOwnDefault()
{
    QFile::remove(m_home.path() + QStringLiteral("/.config/gamemode.ini"));
    GamesModel model;
    // Пусто, а не выдуманное значение: чего в файле нет, о том мы не знаем.
    QVERIFY(model.gamemodeValue(QStringLiteral("general"),
                                QStringLiteral("desiredgov")).isEmpty());
}

void TestGamesModel::valuesSurviveAWriteAndARead()
{
    GamesModel model;
    model.setGamemodeValue(QStringLiteral("general"),
                           QStringLiteral("desiredgov"), QStringLiteral("performance"));
    model.setGamemodeValue(QStringLiteral("general"),
                           QStringLiteral("renice"), QStringLiteral("12"));

    QCOMPARE(model.gamemodeValue(QStringLiteral("general"), QStringLiteral("desiredgov")),
             QStringLiteral("performance"));
    QCOMPARE(model.gamemodeValue(QStringLiteral("general"), QStringLiteral("renice")),
             QStringLiteral("12"));

    // И это настоящий ini, который прочтёт сам GameMode, а не наш формат.
    QFile file(model.gamemodeConfigPath());
    QVERIFY(file.open(QIODevice::ReadOnly | QIODevice::Text));
    const QString text = QString::fromUtf8(file.readAll());
    QVERIFY(text.contains(QStringLiteral("[general]")));
    QVERIFY(text.contains(QStringLiteral("desiredgov=performance")));
}

void TestGamesModel::emptyValueRemovesTheKeyRatherThanBlankingIt()
{
    GamesModel model;
    model.setGamemodeValue(QStringLiteral("general"),
                           QStringLiteral("desiredgov"), QStringLiteral("performance"));
    model.setGamemodeValue(QStringLiteral("general"),
                           QStringLiteral("desiredgov"), QString());

    QVERIFY(model.gamemodeValue(QStringLiteral("general"),
                                QStringLiteral("desiredgov")).isEmpty());

    QFile file(model.gamemodeConfigPath());
    QVERIFY(file.open(QIODevice::ReadOnly | QIODevice::Text));
    const QString text = QString::fromUtf8(file.readAll());
    // «desiredgov=» с пустым значением GameMode прочёл бы как заданное, и это
    // не то же самое, что отсутствие ключа.
    QVERIFY(!text.contains(QStringLiteral("desiredgov=")));
}

void TestGamesModel::toolsAreReportedForEveryKnownName()
{
    GamesModel model;
    const QVariantList tools = model.tools();
    QVERIFY(!tools.isEmpty());

    QStringList ids;
    for (const QVariant &entry : tools) {
        const QVariantMap map = entry.toMap();
        ids << map.value(QStringLiteral("id")).toString();
        // У каждого инструмента есть и объяснение, и способ поставить: строка
        // «не установлено» без второго бесполезна.
        QVERIFY(!map.value(QStringLiteral("hint")).toString().isEmpty());
        QVERIFY(!map.value(QStringLiteral("install")).toString().isEmpty());
    }
    QVERIFY(ids.contains(QStringLiteral("gamemode")));
    QVERIFY(ids.contains(QStringLiteral("steam")));
}

void TestGamesModel::governorsComeFromTheKernelNotFromUs()
{
    GamesModel model;
    const QStringList governors = model.cpuGovernors();

    // На машине без cpufreq список пуст — и это честный ответ, а не повод
    // подставить свой. Там, где он есть, в нём не может оказаться того, чего
    // ядро не предлагает: раньше здесь значился schedutil, которого у этого
    // процессора нет.
    QFile file(QStringLiteral(
        "/sys/devices/system/cpu/cpu0/cpufreq/scaling_available_governors"));
    if (!file.open(QIODevice::ReadOnly | QIODevice::Text)) {
        QVERIFY(governors.isEmpty());
        return;
    }

    const QStringList fromKernel = QString::fromUtf8(file.readAll()).trimmed()
        .split(QLatin1Char(' '), Qt::SkipEmptyParts);
    QCOMPARE(governors, fromKernel);
    for (const QString &governor : governors)
        QVERIFY(!governor.isEmpty());
}

QTEST_MAIN(TestGamesModel)
#include "test_games_model.moc"
