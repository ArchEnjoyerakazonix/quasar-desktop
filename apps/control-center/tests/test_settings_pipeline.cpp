#include <QtTest>
#include <QDir>
#include <QSignalSpy>
#include <QStandardPaths>
#include <QTemporaryDir>

#include <QJsonDocument>
#include <QJsonObject>

#include "AccessibilityModel.h"
#include "JsonUtils.h"
#include "Migrator.h"
#include "HyprlockConfigModel.h"
#include "Paths.h"
#include "ProfilesModel.h"
#include "SettingsSearchModel.h"
#include "HyprlandBackend.h"
#include "HyprlandRuntime.h"
#include "SettingsSchema.h"
#include "SettingsController.h"
#include "SettingsStore.h"

using namespace gf;

/// Covers the settings pipeline the whole UI depends on:
///  * a write made straight through SettingsStore -- what every domain model
///    does -- is undoable, so Ctrl+Z works outside the two pages that call
///    Settings.setValue();
///  * accessibility state survives a restart, i.e. it is stored under keys that
///    actually exist in the schema;
///  * values handed to the compositor are formatted as valid Lua.
class TestSettingsPipeline : public QObject
{
    Q_OBJECT

private slots:
    void initTestCase();
    void modelWritesAreUndoable();
    void undoRestoresPreviousValue();
    void accessibilityStateRoundTrips();
    void luaLiteralsAreWellFormed();
    void migrationConsolidatesDuplicateKeys();
    void everyKeyTheDevicePagesWriteIsAccepted();
    void settingLevelSearchFindsTheOwningPage();
    void profilesRoundTripThroughDisk();
    void lockScreenSettingsLandWhereTheShellReadsThem();
    void migrationMovesTheLockScreenToTheShellTree();
    void migrationRetiresPerIslandColours();
    void migrationDropsTheBlackIslandColour();
    void migrationRetiresTheGridAndRibbonStyles();
    void migrationDropsSwitcherKnobsThatMovedNothing();
    void everySwitcherStyleThePageOffersIsAccepted();
    void generatedHyprlandConfigParsesAsLua();

private:
    SettingsStore *m_store = nullptr;
    SettingsController *m_controller = nullptr;
};

void TestSettingsPipeline::initTestCase()
{
    m_store = SettingsStore::instance();
    m_store->load();
    m_controller = SettingsController::global();
    QVERIFY(m_controller);
}

void TestSettingsPipeline::modelWritesAreUndoable()
{
    // Exactly how a domain model writes: no SettingsController involved.
    QVERIFY(m_store->setValue(QStringLiteral("accessibility.textScale"), 1.5));

    // The controller coalesces a burst before pushing one undo entry.
    QTRY_VERIFY_WITH_TIMEOUT(m_controller->canUndo(), 2000);
    QVERIFY(!m_controller->undoText().isEmpty());
}

void TestSettingsPipeline::undoRestoresPreviousValue()
{
    m_store->setValue(QStringLiteral("accessibility.textScale"), 1.0);
    QTRY_VERIFY_WITH_TIMEOUT(m_controller->canUndo(), 2000);

    m_store->setValue(QStringLiteral("accessibility.textScale"), 1.75);
    QTRY_COMPARE_WITH_TIMEOUT(m_store->value(QStringLiteral("accessibility.textScale")).toDouble(), 1.75, 2000);
    QTRY_VERIFY_WITH_TIMEOUT(m_controller->canUndo(), 2000);

    m_controller->undo();
    QCOMPARE(m_store->value(QStringLiteral("accessibility.textScale")).toDouble(), 1.0);
}

void TestSettingsPipeline::accessibilityStateRoundTrips()
{
    m_store->setValue(QStringLiteral("accessibility.textScale"), 1.25);
    m_store->setValue(QStringLiteral("accessibility.largeText"), true);
    m_store->setValue(QStringLiteral("accessibility.cursorTimeout"), 7);
    m_store->setValue(QStringLiteral("appearance.contrast"), QStringLiteral("high"));
    m_store->setValue(QStringLiteral("appearance.reduceMotion"), true);

    // A fresh instance reads the same keys back: this is what a restart does.
    AccessibilityModel model;
    QCOMPARE(model.fontScale(), 1.25);
    QCOMPARE(model.largeText(), true);
    QCOMPARE(model.cursorTimeout(), 7);
    QCOMPARE(model.highContrast(), true);
    QCOMPARE(model.reduceMotion(), true);

    m_store->reset(QStringLiteral("accessibility.textScale"));
    m_store->reset(QStringLiteral("accessibility.largeText"));
    m_store->reset(QStringLiteral("accessibility.cursorTimeout"));
    m_store->reset(QStringLiteral("appearance.contrast"));
    m_store->reset(QStringLiteral("appearance.reduceMotion"));
}

void TestSettingsPipeline::luaLiteralsAreWellFormed()
{
    QCOMPARE(HyprlandRuntime::luaLiteral(true), QStringLiteral("true"));
    QCOMPARE(HyprlandRuntime::luaLiteral(false), QStringLiteral("false"));
    QCOMPARE(HyprlandRuntime::luaLiteral(7), QStringLiteral("7"));
    QCOMPARE(HyprlandRuntime::luaLiteral(1.5), QStringLiteral("1.5"));
    QCOMPARE(HyprlandRuntime::luaLiteral(1.0), QStringLiteral("1"));
    QCOMPARE(HyprlandRuntime::luaLiteral(QStringLiteral("us,ru")), QStringLiteral("'us,ru'"));
    QCOMPARE(HyprlandRuntime::luaLiteral(QStringLiteral("it's")), QStringLiteral("'it\\'s'"));
}

/// A v1 config carried the bar in two trees and the control centre's own
/// chrome inside the desktop bar's tree. v2 has one owner per setting.
void TestSettingsPipeline::migrationConsolidatesDuplicateKeys()
{
    const QJsonObject legacy = QJsonDocument::fromJson(R"({
        "schemaVersion": 1,
        "desktop": { "panel": { "height": 44, "position": "bottom", "autohide": true,
                                "style": "docked", "modules": ["clock"] } },
        "appearance": { "sidebar": { "mode": "compact", "width": 300, "showProfile": false } },
        "accessibility": { "cursorSize": 32 }
    })").object();

    QStringList log;
    const QJsonObject out = Migrator::stepTo2(legacy, &log);

    QCOMPARE(json::valueAt(out, QStringLiteral("appearance.sidebar.height")).toInt(), 44);
    QCOMPARE(json::valueAt(out, QStringLiteral("appearance.sidebar.position")).toString(), QStringLiteral("bottom"));
    QCOMPARE(json::valueAt(out, QStringLiteral("appearance.sidebar.autohide")).toString(), QStringLiteral("always"));
    QCOMPARE(json::valueAt(out, QStringLiteral("appearance.controlCenter.mode")).toString(), QStringLiteral("compact"));
    QCOMPARE(json::valueAt(out, QStringLiteral("appearance.controlCenter.width")).toInt(), 300);
    QCOMPARE(json::valueAt(out, QStringLiteral("appearance.cursorSize")).toInt(), 32);

    // Nothing describes the bar twice any more.
    QVERIFY(json::valueAt(out, QStringLiteral("desktop.panel")).isUndefined());
    QVERIFY(json::valueAt(out, QStringLiteral("appearance.sidebar.mode")).isUndefined());
    QVERIFY(json::valueAt(out, QStringLiteral("accessibility.cursorSize")).isUndefined());
}

/// These keys were written by the mouse, touchpad, tiling, storage and
/// removable-media pages but were missing from the schema, so every write was
/// rejected and the toggles silently did nothing.
void TestSettingsPipeline::everyKeyTheDevicePagesWriteIsAccepted()
{
    const QVariantMap writes = {
        { QStringLiteral("input.mouse.sensitivity"), 0.4 },
        { QStringLiteral("input.mouse.middleEmulation"), true },
        { QStringLiteral("input.touchpad.tapAndDrag"), false },
        { QStringLiteral("input.touchpad.clickfinger"), false },
        { QStringLiteral("input.touchpad.sensitivity"), -0.2 },
        { QStringLiteral("windowManager.tiling.followMouse"), 2 },
        { QStringLiteral("windowManager.tiling.preserveSplit"), false },
        { QStringLiteral("windowManager.tiling.smartSplit"), true },
        { QStringLiteral("windowManager.tiling.floatOnTop"), false },
        { QStringLiteral("system.storage.sense.enabled"), true },
        { QStringLiteral("system.storage.sense.threshold"), 80 },
        { QStringLiteral("system.removableMedia.automount"), false },
    };

    for (auto it = writes.constBegin(); it != writes.constEnd(); ++it) {
        QString error;
        QVERIFY2(m_store->setValue(it.key(), it.value(), gf::SettingsStore::Origin::Ui, &error),
                 qPrintable(QStringLiteral("%1 rejected: %2").arg(it.key(), error)));
        QCOMPARE(m_store->value(it.key()), it.value());
        m_store->reset(it.key());
    }
}

/// Searching used to match page titles only; a query like "autohide" now has
/// to land on the exact setting and name the page that owns it.
void TestSettingsPipeline::settingLevelSearchFindsTheOwningPage()
{
    SettingsSearchModel model;

    model.setQuery(QStringLiteral("autohide"));
    QVERIFY(model.rowCount() > 0);
    QCOMPARE(model.keyAt(0), QStringLiteral("appearance.sidebar.autohide"));
    QCOMPARE(model.pageIdAt(0), QStringLiteral("personalization/taskbar/layout"));

    model.setQuery(QStringLiteral("blur"));
    QVERIFY(model.rowCount() > 0);
    QVERIFY(model.keyAt(0).startsWith(QStringLiteral("appearance.effects.blur"))
            || model.keyAt(0).startsWith(QStringLiteral("desktop.lockScreen.blur")));

    // A keyword hit counts too, even when the title does not contain the word.
    model.setQuery(QStringLiteral("dark mode"));
    QVERIFY(model.rowCount() > 0);
    QCOMPARE(model.keyAt(0), QStringLiteral("appearance.colorScheme"));

    // The lock screen keys have to be reachable too, on the page that owns them.
    model.setQuery(QStringLiteral("aurora"));
    QVERIFY(model.rowCount() > 0);
    QCOMPARE(model.pageIdAt(0), QStringLiteral("personalization/lockscreen"));

    model.setQuery(QStringLiteral("caps lock"));
    QVERIFY(model.rowCount() > 0);
    QCOMPARE(model.keyAt(0), QStringLiteral("lockscreen.showCapsLockWarning"));

    model.setQuery(QStringLiteral("zzzz-no-such-setting"));
    QCOMPARE(model.rowCount(), 0);
}

/// Profiles used to be three hardcoded presets that flipped a couple of keys.
/// A profile is now a real snapshot: save, change something, apply, get it back.
void TestSettingsPipeline::profilesRoundTripThroughDisk()
{
    m_store->setValue(QStringLiteral("appearance.cornerRadius"), 20);
    QCOMPARE(m_store->value(QStringLiteral("appearance.cornerRadius")).toInt(), 20);

    ProfilesModel profiles;
    QVERIFY(profiles.saveCurrentAs(QStringLiteral("Round trip")));
    QCOMPARE(profiles.profiles().size(), 1);

    m_store->setValue(QStringLiteral("appearance.cornerRadius"), 4);
    QCOMPARE(m_store->value(QStringLiteral("appearance.cornerRadius")).toInt(), 4);

    QVERIFY(profiles.switchProfile(QStringLiteral("round-trip")));
    QCOMPARE(m_store->value(QStringLiteral("appearance.cornerRadius")).toInt(), 20);
    QCOMPARE(profiles.activeProfileId(), QStringLiteral("round-trip"));

    QVERIFY(profiles.deleteProfile(QStringLiteral("round-trip")));
    QCOMPARE(profiles.profiles().size(), 0);
    m_store->reset(QStringLiteral("appearance.cornerRadius"));
}

/// The Quickshell lock surface reads a top-level "lockscreen" object straight
/// out of settings.json. If the control centre wrote anywhere else, every
/// setting on that page would be inert -- so assert the file shape, not just
/// the model state.
void TestSettingsPipeline::lockScreenSettingsLandWhereTheShellReadsThem()
{
    HyprlockConfigModel lock;
    // The store keeps overrides only, so assert on values that differ from the
    // defaults; anything left at its default is served by the shell's own.
    lock.setEngine(QStringLiteral("hyprlock"));
    lock.setWallpaperType(QStringLiteral("video"));
    lock.setWallpaperBlur(30);
    lock.setWallpaperDim(55);
    lock.setClockStyle(QStringLiteral("stacked"));
    lock.setClockFontSize(96);
    lock.setShowPowerButtons(false);

    // Force the debounced write out to disk, then read the file back.
    m_store->flush();

    const QString file = gf::paths::userSettingsFile();
    QString error;
    const QJsonObject onDisk = gf::json::readFile(file, &error);
    QVERIFY2(!onDisk.isEmpty(), qPrintable(error));

    const QJsonObject ls = onDisk.value(QStringLiteral("lockscreen")).toObject();
    QVERIFY2(!ls.isEmpty(), "settings.json has no top-level lockscreen object");
    QCOMPARE(ls.value(QStringLiteral("engine")).toString(), QStringLiteral("hyprlock"));
    QCOMPARE(ls.value(QStringLiteral("wallpaperType")).toString(), QStringLiteral("video"));
    QCOMPARE(ls.value(QStringLiteral("wallpaperBlur")).toInt(), 30);
    QCOMPARE(ls.value(QStringLiteral("wallpaperDim")).toInt(), 55);
    QCOMPARE(ls.value(QStringLiteral("clockStyle")).toString(), QStringLiteral("stacked"));
    QCOMPARE(ls.value(QStringLiteral("clockFontSize")).toInt(), 96);
    QCOMPARE(ls.value(QStringLiteral("showPowerButtons")).toBool(), false);

    // Nothing describes the lock screen a second time.
    QVERIFY(gf::json::valueAt(onDisk, QStringLiteral("desktop.lockScreen")).isUndefined());

    lock.resetToDefaults();
}

/// v2 kept the lock screen under desktop.lockScreen with three spellings of the
/// blur radius; v3 collapses it into the tree the shell reads.
void TestSettingsPipeline::migrationMovesTheLockScreenToTheShellTree()
{
    const QJsonObject legacy = QJsonDocument::fromJson(R"({
        "schemaVersion": 2,
        "desktop": { "lockScreen": {
            "engine": "hyprlock", "backgroundMode": "custom",
            "customImagePath": "/tmp/lock.png",
            "blur": 12, "blurRadius": 40,
            "showCapsLock": false, "showMedia": false,
            "idleTimeout": 25
        } }
    })").object();

    QStringList log;
    const QJsonObject out = Migrator::stepTo3(legacy, &log);

    QCOMPARE(json::valueAt(out, QStringLiteral("lockscreen.engine")).toString(), QStringLiteral("hyprlock"));
    QCOMPARE(json::valueAt(out, QStringLiteral("lockscreen.wallpaperType")).toString(), QStringLiteral("image"));
    QCOMPARE(json::valueAt(out, QStringLiteral("lockscreen.wallpaperPath")).toString(), QStringLiteral("/tmp/lock.png"));
    // The first spelling the user actually set wins; the others disappear.
    QCOMPARE(json::valueAt(out, QStringLiteral("lockscreen.wallpaperBlur")).toInt(), 12);
    QCOMPARE(json::valueAt(out, QStringLiteral("lockscreen.showCapsLockWarning")).toBool(), false);
    QCOMPARE(json::valueAt(out, QStringLiteral("lockscreen.showMedia")).toBool(), false);
    QCOMPARE(json::valueAt(out, QStringLiteral("lockscreen.idleLockMinutes")).toInt(), 25);
    QVERIFY(json::valueAt(out, QStringLiteral("desktop.lockScreen")).isUndefined());

    // A solid backdrop has no still image to fall back on, so it becomes the
    // generated one rather than a black screen.
    const QJsonObject solid = QJsonDocument::fromJson(
        R"({"schemaVersion": 2, "desktop": {"lockScreen": {"backgroundMode": "solid"}}})").object();
    const QJsonObject converted = Migrator::stepTo3(solid, nullptr);
    QCOMPARE(json::valueAt(converted, QStringLiteral("lockscreen.wallpaperType")).toString(),
             QStringLiteral("aurora"));
}

/// v4 drops the per-island colour modes. A colour the user actually chose is
/// salvaged as the single island colour instead of being discarded.
void TestSettingsPipeline::migrationRetiresPerIslandColours()
{
    const QJsonObject withMap = QJsonDocument::fromJson(R"({
        "schemaVersion": 3,
        "appearance": { "sidebar": {
            "widgetColorMode": "per-widget",
            "perWidgetColors": { "clock": "#8da877", "media": "#4ade80" }
        } }
    })").object();

    QStringList log;
    const QJsonObject out = Migrator::stepTo4(withMap, &log);
    QCOMPARE(json::valueAt(out, QStringLiteral("appearance.sidebar.widgetColorMode")).toString(),
             QStringLiteral("custom"));
    QVERIFY(!json::valueAt(out, QStringLiteral("appearance.sidebar.widgetColor")).toString().isEmpty());
    QVERIFY(json::valueAt(out, QStringLiteral("appearance.sidebar.perWidgetColors")).isUndefined());

    // A random-mode config has no chosen colour to keep, so it falls back to
    // the bar's own material rather than inventing one.
    const QJsonObject randomOnly = QJsonDocument::fromJson(
        R"({"schemaVersion": 3, "appearance": {"sidebar": {"widgetColorMode": "random"}}})").object();
    const QJsonObject plain = Migrator::stepTo4(randomOnly, nullptr);
    QVERIFY(json::valueAt(plain, QStringLiteral("appearance.sidebar.widgetColorMode")).isUndefined());
}

/// v5 clears the pure-black island colour the retired studio persisted just by
/// being opened, but leaves a colour the user actually picked alone.
void TestSettingsPipeline::migrationDropsTheBlackIslandColour()
{
    const QJsonObject residue = QJsonDocument::fromJson(R"({
        "schemaVersion": 4,
        "appearance": { "sidebar": { "widgetColorMode": "custom", "widgetColor": "#000000" } }
    })").object();

    const QJsonObject cleared = Migrator::stepTo5(residue, nullptr);
    QCOMPARE(json::valueAt(cleared, QStringLiteral("appearance.sidebar.widgetColorMode")).toString(),
             QStringLiteral("default"));
    QVERIFY(json::valueAt(cleared, QStringLiteral("appearance.sidebar.widgetColor")).isUndefined());

    const QJsonObject chosen = QJsonDocument::fromJson(R"({
        "schemaVersion": 4,
        "appearance": { "sidebar": { "widgetColorMode": "custom", "widgetColor": "#8da877" } }
    })").object();

    const QJsonObject kept = Migrator::stepTo5(chosen, nullptr);
    QCOMPARE(json::valueAt(kept, QStringLiteral("appearance.sidebar.widgetColor")).toString(),
             QStringLiteral("#8da877"));
}

/// v6 collapses the flat-grid and ribbon switcher styles into one Windows-style
/// switcher. A config naming a style that no longer exists has to be rewritten,
/// or the user silently lands on the isometric fallback.
void TestSettingsPipeline::migrationRetiresTheGridAndRibbonStyles()
{
    const QJsonObject onRibbon = QJsonDocument::fromJson(R"({
        "schemaVersion": 5,
        "windowManager": { "switcher": {
            "style": "ribbon",
            "styles": {
                "ribbon": { "itemHeight": 150, "peek": 0.35 },
                "flatGrid": { "columns": 6, "cellWidth": 300 }
            }
        } }
    })").object();

    QStringList log;
    const QJsonObject out = Migrator::stepTo6(onRibbon, &log);

    QCOMPARE(json::valueAt(out, QStringLiteral("windowManager.switcher.style")).toString(),
             QStringLiteral("windows"));

    // The two knobs that still mean something carry over rather than resetting.
    QCOMPARE(json::valueAt(out, QStringLiteral("windowManager.switcher.styles.windows.columns")).toInt(), 6);
    QCOMPARE(json::valueAt(out, QStringLiteral("windowManager.switcher.styles.windows.tileWidth")).toInt(), 300);

    // The geometry that has no counterpart goes, instead of lingering forever.
    QVERIFY(json::valueAt(out, QStringLiteral("windowManager.switcher.styles.ribbon")).isUndefined());
    QVERIFY(json::valueAt(out, QStringLiteral("windowManager.switcher.styles.flatGrid")).isUndefined());
    QVERIFY(!log.isEmpty());

    // A config already on the isometric style keeps it.
    const QJsonObject onIsometric = QJsonDocument::fromJson(R"({
        "schemaVersion": 5,
        "windowManager": { "switcher": { "style": "isometric3d" } }
    })").object();

    QCOMPARE(json::valueAt(Migrator::stepTo6(onIsometric, nullptr),
                           QStringLiteral("windowManager.switcher.style")).toString(),
             QStringLiteral("isometric3d"));
}

/// v7 keeps the switcher style and throws away the rest: those controls moved
/// the settings page's preview and nothing on the desktop.
void TestSettingsPipeline::migrationDropsSwitcherKnobsThatMovedNothing()
{
    const QJsonObject before = QJsonDocument::fromJson(R"({
        "schemaVersion": 6,
        "windowManager": { "switcher": {
            "style": "gnome",
            "behavior": { "scope": "allWorkspaces", "backgroundDim": 0.45 },
            "styles": { "windows": { "columns": 6 } },
            "trigger": { "modifier": "ALT", "key": "TAB", "delayMs": 230 }
        } }
    })").object();

    QStringList log;
    const QJsonObject out = Migrator::stepTo7(before, &log);

    QCOMPARE(json::valueAt(out, QStringLiteral("windowManager.switcher.style")).toString(),
             QStringLiteral("gnome"));
    QVERIFY(json::valueAt(out, QStringLiteral("windowManager.switcher.behavior")).isUndefined());
    QVERIFY(json::valueAt(out, QStringLiteral("windowManager.switcher.styles")).isUndefined());
    QVERIFY(json::valueAt(out, QStringLiteral("windowManager.switcher.trigger.delayMs")).isUndefined());

    // The keybinding itself is not a knob on that page and stays.
    QCOMPARE(json::valueAt(out, QStringLiteral("windowManager.switcher.trigger.key")).toString(),
             QStringLiteral("TAB"));
    QVERIFY(!log.isEmpty());
}


/// The style tiles are the only control left on the switcher page, and the
/// store validates writes against the schema's enum. While that enum still
/// named the retired flat-grid and ribbon styles, clicking either of the two
/// new tiles was rejected and the page snapped back to isometric -- a page that
/// looked right and switched nothing.
void TestSettingsPipeline::everySwitcherStyleThePageOffersIsAccepted()
{
    const QString path = QStringLiteral("windowManager.switcher.style");
    const QStringList offered = { QStringLiteral("isometric3d"), QStringLiteral("gnome"),
                                  QStringLiteral("windows") };

    for (const QString &style : offered) {
        QString error;
        QVERIFY2(m_store->setValue(path, style, gf::SettingsStore::Origin::Ui, &error),
                 qPrintable(QStringLiteral("style %1 rejected: %2").arg(style, error)));
        QCOMPARE(m_store->value(path).toString(), style);
    }
    m_store->reset(path);

    // And a style nobody ships still gets turned away.
    QString error;
    QVERIFY(!m_store->setValue(path, QStringLiteral("ribbon"), gf::SettingsStore::Origin::Ui, &error));
}



/// The generated Hyprland fragment is Lua now, and Lua has no patience for a
/// key like `tap-to-click`: it parses as a subtraction and takes the whole
/// config file down with it, silently, at the next login. Every mapped option
/// is therefore rendered and the result handed to luac.
void TestSettingsPipeline::generatedHyprlandConfigParsesAsLua()
{
    const SettingsSchema &schema = SettingsSchema::instance();
    QStringList touched;

    // Only non-default keys render, so every one of them has to be moved off
    // its default first -- otherwise this test would check an empty file.
    for (const auto &pair : HyprlandBackend::optionMap()) {
        const QString key = pair.first;
        const auto entry = schema.entry(key);
        if (!entry)
            continue;
        const QVariant current = m_store->value(key);
        QVariant probe;
        if (!entry->allowed.isEmpty()) {
            for (const QString &candidate : entry->allowed) {
                if (candidate != current.toString()) {
                    probe = candidate;
                    break;
                }
            }
        } else if (current.typeId() == QMetaType::Bool) {
            probe = !current.toBool();
        } else if (current.typeId() == QMetaType::Double) {
            probe = current.toDouble() + 0.25;
        } else {
            probe = current.toInt() + 1;
        }
        if (!probe.isValid())
            continue;
        QString error;
        if (m_store->setValue(key, probe, gf::SettingsStore::Origin::Ui, &error))
            touched << key;
    }
    QVERIFY2(touched.size() > 10, "almost nothing rendered; the option map is not reaching the store");

    HyprlandBackend backend(m_store);
    const QString lua = backend.renderConfig();

    // Every bare key has to be a Lua identifier.
    static const QRegularExpression assignment(QStringLiteral("^\\s*([^\\s=]+)\\s*=\\s*"),
                                               QRegularExpression::MultilineOption);
    auto it = assignment.globalMatch(lua);
    while (it.hasNext()) {
        const QString name = it.next().captured(1);
        if (name.startsWith(QLatin1String("--")))
            continue;
        QVERIFY2(QRegularExpression(QStringLiteral("^[A-Za-z_][A-Za-z0-9_]*$")).match(name).hasMatch(),
                 qPrintable(QStringLiteral("not a Lua identifier: %1").arg(name)));
    }

    // And the chunk as a whole has to parse.
    QTemporaryDir dir;
    const QString path = dir.filePath(QStringLiteral("generated.lua"));
    QFile file(path);
    QVERIFY(file.open(QIODevice::WriteOnly | QIODevice::Text));
    file.write(lua.toUtf8());
    file.close();

    QProcess luac;
    luac.start(QStringLiteral("luac"), {QStringLiteral("-p"), path});
    if (!luac.waitForFinished(5000) || luac.error() == QProcess::FailedToStart)
        QSKIP("luac is not installed");
    QVERIFY2(luac.exitCode() == 0,
             qPrintable(QStringLiteral("luac rejected the generated config:\n%1\n--- config ---\n%2")
                            .arg(QString::fromUtf8(luac.readAllStandardError()), lua)));

    for (const QString &key : std::as_const(touched))
        m_store->reset(key);
}


int main(int argc, char *argv[])
{
    // Never touch the developer's real settings.json.
    QTemporaryDir sandbox;
    qputenv("HOME", sandbox.path().toUtf8());
    qputenv("XDG_CONFIG_HOME", sandbox.path().toUtf8());
    qputenv("XDG_DATA_HOME", sandbox.path().toUtf8());

    QGuiApplication app(argc, argv);
    TestSettingsPipeline tc;
    return QTest::qExec(&tc, argc, argv);
}

#include "test_settings_pipeline.moc"
