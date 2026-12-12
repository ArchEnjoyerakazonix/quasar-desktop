#include <QtTest>
#include <QGuiApplication>
#include <QTemporaryDir>
#include <QSignalSpy>
#include <QDir>
#include <QFile>

#include "ShellConfigModel.h"
#include "HyprlandEffectsModel.h"
#include "HyprlockConfigModel.h"
#include "PowerModel.h"
#include "HyprlandBackend.h"
#include "SettingsStore.h"

using namespace gf;

class TestPersonalizationModels : public QObject
{
    Q_OBJECT

private slots:
    void idleConfigFollowsThePowerPage();
    void initTestCase();
    void testShellConfigModelOsd();
    void testShellConfigModelWallpaperHub();
    void testHyprlandEffectsModelDefaults();
    void testHyprlandEffectsModelSetters();
    void testHyprlandEffectsModelLiveIPC();
    void testHyprlockConfigModelDefaults();
    void testHyprlockConfigModelSetters();
    void testHyprlockConfigGeneration();
    void testHyprlandBackendIPC();
};

void TestPersonalizationModels::initTestCase()
{
    SettingsStore *store = SettingsStore::instance();
    store->load();
}

/// The bar moved to appearance.sidebar.*; what is left here is the OSD.
void TestPersonalizationModels::testShellConfigModelOsd()
{
    ShellConfigModel model;
    QSignalSpy anchorSpy(&model, &ShellConfigModel::osdAnchorChanged);
    QSignalSpy styleSpy(&model, &ShellConfigModel::osdStyleChanged);

    model.setOsdAnchor(QStringLiteral("bottomLeft"));
    QCOMPARE(model.osdAnchor(), QStringLiteral("bottomLeft"));
    QCOMPARE(anchorSpy.count(), 1);

    model.setOsdStyle(QStringLiteral("banner"));
    QCOMPARE(model.osdStyle(), QStringLiteral("banner"));
    QCOMPARE(styleSpy.count(), 1);

    model.resetToDefaults();
    QCOMPARE(model.osdAnchor(), QStringLiteral("topRight"));
    QCOMPARE(model.osdStyle(), QStringLiteral("compact"));
}

/// Какой из переключателей обоев открывается по Super+W.
void TestPersonalizationModels::testShellConfigModelWallpaperHub()
{
    ShellConfigModel model;
    QSignalSpy hubSpy(&model, &ShellConfigModel::wallpaperHubChanged);

    // По умолчанию остаётся тот, которым пользовались: обновление не должно
    // молча подменять переключатель.
    QCOMPARE(model.wallpaperHub(), QStringLiteral("quickswitcher"));

    model.setWallpaperHub(QStringLiteral("qml"));
    QCOMPARE(model.wallpaperHub(), QStringLiteral("qml"));
    QCOMPARE(hubSpy.count(), 1);

    // Значение вне списка игнорируется: скрипт запуска читает его буквально,
    // и опечатка оставила бы Super+W без действия.
    model.setWallpaperHub(QStringLiteral("teleport"));
    QCOMPARE(model.wallpaperHub(), QStringLiteral("qml"));
    QCOMPARE(hubSpy.count(), 1);

    model.resetToDefaults();
    QCOMPARE(model.wallpaperHub(), QStringLiteral("quickswitcher"));
}

void TestPersonalizationModels::testHyprlandEffectsModelDefaults()
{
    HyprlandEffectsModel model;
    model.resetToDefaults();
    QCOMPARE(model.cornerRadius(), 12);
    QCOMPARE(model.gapsInner(), 6);
    QCOMPARE(model.gapsOuter(), 12);
    QVERIFY(model.blurEnabled());
    QCOMPARE(model.blurPasses(), 3);
    QCOMPARE(model.activeOpacity(), 100);
    QCOMPARE(model.inactiveOpacity(), 94);
    QCOMPARE(model.animationPreset(), QStringLiteral("smooth"));
    QCOMPARE(model.animationPresets().size(), 4);
    QVERIFY(!model.curves().isEmpty());
}

void TestPersonalizationModels::testHyprlandEffectsModelSetters()
{
    HyprlandEffectsModel model;
    QSignalSpy radiusSpy(&model, &HyprlandEffectsModel::cornerRadiusChanged);
    QSignalSpy gapsInSpy(&model, &HyprlandEffectsModel::gapsInnerChanged);
    QSignalSpy gapsOutSpy(&model, &HyprlandEffectsModel::gapsOuterChanged);
    QSignalSpy blurSpy(&model, &HyprlandEffectsModel::blurEnabledChanged);
    QSignalSpy passesSpy(&model, &HyprlandEffectsModel::blurPassesChanged);
    QSignalSpy actOpSpy(&model, &HyprlandEffectsModel::activeOpacityChanged);
    QSignalSpy inactOpSpy(&model, &HyprlandEffectsModel::inactiveOpacityChanged);
    QSignalSpy curveSpy(&model, &HyprlandEffectsModel::animationCurveChanged);
    QSignalSpy speedSpy(&model, &HyprlandEffectsModel::animationSpeedChanged);

    model.setCornerRadius(18);
    QCOMPARE(model.cornerRadius(), 18);
    QCOMPARE(radiusSpy.count(), 1);

    model.setCornerRadius(100); // Clamped to 24
    QCOMPARE(model.cornerRadius(), 24);

    model.setGapsInner(10);
    QCOMPARE(model.gapsInner(), 10);
    QCOMPARE(gapsInSpy.count(), 1);

    model.setGapsOuter(20);
    QCOMPARE(model.gapsOuter(), 20);
    QCOMPARE(gapsOutSpy.count(), 1);

    model.setBlurEnabled(false);
    QCOMPARE(model.blurEnabled(), false);
    QCOMPARE(blurSpy.count(), 1);

    model.setBlurPasses(4);
    QCOMPARE(model.blurPasses(), 4);
    QCOMPARE(passesSpy.count(), 1);

    model.setActiveOpacity(85);
    QCOMPARE(model.activeOpacity(), 85);
    QCOMPARE(actOpSpy.count(), 1);

    model.setInactiveOpacity(75);
    QCOMPARE(model.inactiveOpacity(), 75);
    QCOMPARE(inactOpSpy.count(), 1);

    model.setAnimationCurve(QStringLiteral("ios"));
    QCOMPARE(model.animationCurve(), QStringLiteral("ios"));
    QCOMPARE(curveSpy.count(), 1);

    QSignalSpy presetSpy(&model, &HyprlandEffectsModel::animationPresetChanged);
    model.setAnimationPreset(QStringLiteral("snappy"));
    QCOMPARE(model.animationPreset(), QStringLiteral("snappy"));
    QCOMPARE(presetSpy.count(), 1);

    model.setAnimationSpeed(1.5);
    QVERIFY(qAbs(model.animationSpeed() - 1.5) < 0.01);
    QCOMPARE(speedSpy.count(), 1);

    QSignalSpy animSpy(&model, &HyprlandEffectsModel::animationTested);
    model.testAnimation();
    QCOMPARE(animSpy.count(), 1);

    model.resetToDefaults();
    QCOMPARE(model.cornerRadius(), 12);
    QCOMPARE(model.gapsInner(), 6);
    QCOMPARE(model.gapsOuter(), 12);
}

void TestPersonalizationModels::testHyprlandEffectsModelLiveIPC()
{
    // Test that backend socket methods don't crash when executed
    bool res = HyprlandBackend::sendKeyword(QStringLiteral("decoration:rounding"), QStringLiteral("12"));
    Q_UNUSED(res);
}

void TestPersonalizationModels::testHyprlockConfigModelDefaults()
{
    HyprlockConfigModel model;
    QCOMPARE(model.engine(), QStringLiteral("quickshell"));
    QCOMPARE(model.wallpaperType(), QStringLiteral("image"));
    QVERIFY(model.wallpaperBlur() >= 0 && model.wallpaperBlur() <= 64);
    QVERIFY(model.wallpaperDim() >= 0 && model.wallpaperDim() <= 80);
    QCOMPARE(model.clockStyle(), QStringLiteral("modern"));
    QCOMPARE(model.clockFormat(), QStringLiteral("24h"));
    QVERIFY(model.clockFontSize() >= 48 && model.clockFontSize() <= 120);
    QCOMPARE(model.avatarShape(), QStringLiteral("circle"));
    QVERIFY(model.showClock());
    QVERIFY(model.showDate());
    QVERIFY(model.showGreeting());
    QVERIFY(model.showMedia());
    QVERIFY(model.showStatusPills());
    QVERIFY(model.showPowerButtons());
    QVERIFY(model.showCapsLockWarning());
    QCOMPARE(model.idleLockMinutes(), 10);
}

void TestPersonalizationModels::testHyprlockConfigModelSetters()
{
    HyprlockConfigModel model;
    QSignalSpy engineSpy(&model, &HyprlockConfigModel::engineChanged);
    QSignalSpy wallpaperSpy(&model, &HyprlockConfigModel::wallpaperChanged);
    QSignalSpy clockSpy(&model, &HyprlockConfigModel::clockChanged);
    QSignalSpy identitySpy(&model, &HyprlockConfigModel::identityChanged);
    QSignalSpy widgetsSpy(&model, &HyprlockConfigModel::widgetsChanged);
    QSignalSpy idleSpy(&model, &HyprlockConfigModel::idleChanged);

    model.setEngine(QStringLiteral("hyprlock"));
    QCOMPARE(model.engine(), QStringLiteral("hyprlock"));
    QCOMPARE(engineSpy.count(), 1);

    model.setWallpaperType(QStringLiteral("video"));
    model.setWallpaperPath(QStringLiteral("/tmp/quasar-test-loop.mp4"));
    model.setWallpaperBlur(48);
    model.setWallpaperDim(65);
    QCOMPARE(model.wallpaperType(), QStringLiteral("video"));
    QCOMPARE(model.wallpaperPath(), QStringLiteral("/tmp/quasar-test-loop.mp4"));
    QCOMPARE(model.wallpaperBlur(), 48);
    QCOMPARE(model.wallpaperDim(), 65);
    QCOMPARE(wallpaperSpy.count(), 4);

    // Ranges are enforced rather than trusted.
    model.setWallpaperBlur(999);
    QCOMPARE(model.wallpaperBlur(), 64);
    model.setWallpaperDim(-10);
    QCOMPARE(model.wallpaperDim(), 0);
    model.setClockFontSize(400);
    QCOMPARE(model.clockFontSize(), 120);

    model.setClockStyle(QStringLiteral("split"));
    model.setClockFormat(QStringLiteral("12h"));
    model.setShowDate(false);
    QCOMPARE(model.clockStyle(), QStringLiteral("split"));
    QCOMPARE(model.clockFormat(), QStringLiteral("12h"));
    QVERIFY(!model.showDate());
    QVERIFY(clockSpy.count() >= 4);

    model.setGreetingText(QStringLiteral("Hello, {user}"));
    model.setUserDisplayName(QStringLiteral("Tester"));
    model.setAvatarShape(QStringLiteral("squircle"));
    QCOMPARE(model.resolvedUserName(), QStringLiteral("Tester"));
    QCOMPARE(model.greetingPreview(), QStringLiteral("Hello, Tester"));
    QCOMPARE(model.avatarShape(), QStringLiteral("squircle"));
    QVERIFY(identitySpy.count() >= 3);

    model.setShowStatusPills(false);
    model.setShowPowerButtons(false);
    model.setGlassAcrylic(false);
    QVERIFY(!model.showStatusPills());
    QVERIFY(!model.showPowerButtons());
    QVERIFY(!model.glassAcrylic());
    QCOMPARE(widgetsSpy.count(), 3);

    model.setIdleLockMinutes(30);
    QCOMPARE(model.idleLockMinutes(), 30);
    QCOMPARE(idleSpy.count(), 1);

    model.resetToDefaults();
    QCOMPARE(model.engine(), QStringLiteral("quickshell"));
    QCOMPARE(model.wallpaperType(), QStringLiteral("image"));
    QCOMPARE(model.idleLockMinutes(), 10);
}

void TestPersonalizationModels::testHyprlockConfigGeneration()
{
    HyprlockConfigModel model;
    model.setEngine(QStringLiteral("hyprlock"));
    model.setShowClock(true);
    model.setShowDate(true);
    model.setShowGreeting(true);
    model.setShowMedia(true);
    model.setShowCapsLockWarning(true);
    model.setWallpaperBlur(32);
    model.setWallpaperDim(50);
    model.setClockFontSize(96);
    model.setIdleLockMinutes(10);

    const QString lockConf = model.renderHyprlockConfig();
    QVERIFY(lockConf.contains(QStringLiteral("background {")));
    QVERIFY(lockConf.contains(QStringLiteral("input-field {")));
    QVERIFY(lockConf.contains(QStringLiteral("label {")));
    // The typography settings must reach the generated file, not just the UI.
    QVERIFY(lockConf.contains(QStringLiteral("font_size = 96")));
    // Dimming becomes brightness for hyprlock: 50% dim -> 0.5.
    QVERIFY(lockConf.contains(QStringLiteral("brightness = 0.5")));
    QVERIFY(lockConf.contains(QStringLiteral("blur_passes = 3")));

    const QString twelveHour = [&model] {
        model.setClockFormat(QStringLiteral("12h"));
        return model.renderHyprlockConfig();
    }();
    QVERIFY(twelveHour.contains(QStringLiteral("%I:%M %p")));
    model.setClockFormat(QStringLiteral("24h"));

    // The idle timer must summon the engine the user picked.
    QString idleConf = model.renderHypridleConfig();
    QVERIFY(idleConf.contains(QStringLiteral("general {")));
    QVERIFY(idleConf.contains(QStringLiteral("listener {")));
    QVERIFY(idleConf.contains(QStringLiteral("timeout = 600")));
    QVERIFY(idleConf.contains(QStringLiteral("lock_cmd = pidof hyprlock || hyprlock")));

    model.setEngine(QStringLiteral("quickshell"));
    idleConf = model.renderHypridleConfig();
    if (model.isQuickshellLockAvailable()) {
        QVERIFY(idleConf.contains(QStringLiteral("ipc call lock lock")));
        QVERIFY(idleConf.contains(model.shellConfigName()));
    } else {
        // Without a running shell there is nothing to call, so the native
        // locker stays the command rather than a line that would silently fail.
        QVERIFY(idleConf.contains(QStringLiteral("pidof hyprlock")));
    }

    QSignalSpy genSpy(&model, &HyprlockConfigModel::configsGenerated);
    model.generateConfigs();
    QCOMPARE(genSpy.count(), 1);

    model.resetToDefaults();
}

void TestPersonalizationModels::testHyprlandBackendIPC()
{
    auto *store = SettingsStore::instance();
    HyprlandBackend backend(store);

    // A key sitting at its default stays out of the fragment: a generated file
    // that restated every default would overwrite the hand-written Lua config
    // it sits next to. (Other tests in this binary share the store, so this
    // checks one key rather than the whole file being empty.)
    store->reset(QStringLiteral("windowManager.gapsIn"));
    QVERIFY(!backend.renderConfig().contains(QStringLiteral("gaps_in")));

    store->setValue(QStringLiteral("windowManager.gapsIn"), 11,
                    gf::SettingsStore::Origin::Ui);
    const QString conf = backend.renderConfig();

    // Lua, not ini: this Hyprland refuses `hyprctl keyword` and never reads a
    // sourced .conf fragment.
    QVERIFY(conf.contains(QStringLiteral("hl.config({")));
    QVERIFY(conf.contains(QStringLiteral("general = {")));
    QVERIFY(conf.contains(QStringLiteral("gaps_in = 11")));
    QVERIFY(!conf.contains(QStringLiteral("general {")));

    store->reset(QStringLiteral("windowManager.gapsIn"));

    // Hyprland makes workspaces on demand, so "a fixed set of four" has to
    // become four persistent rules; the Workspaces page used to store a count
    // and a mode that reached nothing.
    store->setValue(QStringLiteral("desktop.workspaces.mode"), QStringLiteral("fixed"),
                    gf::SettingsStore::Origin::Ui);
    store->setValue(QStringLiteral("desktop.workspaces.count"), 4,
                    gf::SettingsStore::Origin::Ui);
    const QString fixed = backend.renderConfig();
    QVERIFY(fixed.contains(QStringLiteral("hl.workspace_rule({ workspace = \"4\", persistent = true })")));
    QVERIFY(!fixed.contains(QStringLiteral("workspace = \"5\"")));

    store->setValue(QStringLiteral("desktop.workspaces.mode"), QStringLiteral("dynamic"),
                    gf::SettingsStore::Origin::Ui);
    QVERIFY(!backend.renderConfig().contains(QStringLiteral("workspace_rule")));

    store->reset(QStringLiteral("desktop.workspaces.mode"));
    store->reset(QStringLiteral("desktop.workspaces.count"));
}


/// "Turn off screen when inactive" and "Put device to sleep" wrote an index
/// into settings.json and nothing else: hypridle.conf hardcoded its blanking
/// timeout at the lock time plus two minutes, and never suspended at all.
void TestPersonalizationModels::idleConfigFollowsThePowerPage()
{
    auto *store = SettingsStore::instance();

    // The dropdown rows have to land on the minutes they promise.
    QCOMPARE(PowerModel::minutesForScreenOffIndex(0), 2);
    QCOMPARE(PowerModel::minutesForScreenOffIndex(4), 30);
    QCOMPARE(PowerModel::minutesForScreenOffIndex(5), 0);      // "Never"
    QCOMPARE(PowerModel::minutesForSleepIndex(1), 15);
    QCOMPARE(PowerModel::minutesForSleepIndex(3), 60);
    QCOMPARE(PowerModel::minutesForSleepIndex(5), 0);

    HyprlockConfigModel model;
    store->setValue(QStringLiteral("system.power.screenOffMinutes"), 5,
                    gf::SettingsStore::Origin::Ui);
    store->setValue(QStringLiteral("system.power.suspendMinutes"), 30,
                    gf::SettingsStore::Origin::Ui);

    const QString conf = model.renderHypridleConfig();
    QVERIFY2(conf.contains(QStringLiteral("timeout = 300")), qPrintable(conf));
    QVERIFY2(conf.contains(QStringLiteral("timeout = 1800")), qPrintable(conf));
    QVERIFY(conf.contains(QStringLiteral("on-timeout = systemctl suspend")));

    // "Never" for both drops the listeners rather than blanking anyway.
    store->setValue(QStringLiteral("system.power.screenOffMinutes"), 0,
                    gf::SettingsStore::Origin::Ui);
    store->setValue(QStringLiteral("system.power.suspendMinutes"), 0,
                    gf::SettingsStore::Origin::Ui);
    const QString never = model.renderHypridleConfig();
    QVERIFY(!never.contains(QStringLiteral("systemctl suspend")));

    store->reset(QStringLiteral("system.power.screenOffMinutes"));
    store->reset(QStringLiteral("system.power.suspendMinutes"));
}


int main(int argc, char *argv[])
{
    // These tests write settings and generate lock configs; keep them away from
    // the developer's real ~/.config.
    QTemporaryDir sandbox;
    qputenv("HOME", sandbox.path().toUtf8());
    qputenv("XDG_CONFIG_HOME", (sandbox.path() + "/.config").toUtf8());
    qputenv("XDG_DATA_HOME", (sandbox.path() + "/.local/share").toUtf8());

    QGuiApplication app(argc, argv);
    TestPersonalizationModels tc;
    return QTest::qExec(&tc, argc, argv);
}
#include "test_personalization_models.moc"
