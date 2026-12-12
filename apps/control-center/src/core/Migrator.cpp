#include "Migrator.h"

#include "JsonUtils.h"
#include "Paths.h"

#include <QFile>
#include <QLoggingCategory>
#include <QtMath>

#include <utility>

Q_LOGGING_CATEGORY(lcMigrate, "quasar.migrate")

namespace gf {

Migrator::Result Migrator::run(const QJsonObject &userTree, quint32 targetVersion, const QString &sourceFile)
{
    Result result;
    result.tree = userTree;

    if (userTree.isEmpty())
        return result;   // fresh install, nothing to migrate

    const quint32 current = static_cast<quint32>(userTree.value(QStringLiteral("schemaVersion")).toInt(1));

    if (current > targetVersion) {
        result.fromFuture = true;
        result.log << QStringLiteral("config is schemaVersion %1 but this build understands %2")
                          .arg(current).arg(targetVersion);
        qCWarning(lcMigrate) << result.log.constLast();
        return result;
    }

    if (current == targetVersion)
        return result;

    // --- back up before touching anything -------------------------------
    if (QFile::exists(sourceFile)) {
        result.backupPath = paths::backupFileFor(sourceFile);
        if (QFile::copy(sourceFile, result.backupPath)) {
            result.log << QStringLiteral("backup written to %1").arg(result.backupPath);
        } else {
            result.log << QStringLiteral("could not back up %1 -- aborting migration").arg(sourceFile);
            qCCritical(lcMigrate) << result.log.constLast();
            return result;
        }
    }

    QJsonObject tree = userTree;
    for (quint32 version = current; version < targetVersion; ++version) {
        switch (version) {
        case 1:
            tree = stepTo2(tree, &result.log);
            break;
        case 2:
            tree = stepTo3(tree, &result.log);
            break;
        case 3:
            tree = stepTo4(tree, &result.log);
            break;
        case 4:
            tree = stepTo5(tree, &result.log);
            break;
        case 5:
            tree = stepTo6(tree, &result.log);
            break;
        case 6:
            tree = stepTo7(tree, &result.log);
            break;
        default:
            result.log << QStringLiteral("no migration registered for v%1 -- stopping").arg(version);
            qCWarning(lcMigrate) << result.log.constLast();
            tree.insert(QStringLiteral("schemaVersion"), static_cast<int>(version));
            result.tree = tree;
            result.migrated = true;
            return result;
        }
        tree.insert(QStringLiteral("schemaVersion"), static_cast<int>(version + 1));
        result.log << QStringLiteral("migrated v%1 -> v%2").arg(version).arg(version + 1);
    }

    result.tree = tree;
    result.migrated = true;
    qCInfo(lcMigrate) << result.log;
    return result;
}

/// v1 -> v2 consolidates the keys that used to describe the same thing twice.
///
///  * the desktop bar had two trees: `desktop.panel.*` (written by the old
///    "Shell surfaces" page but almost entirely ignored by the shell) and
///    `appearance.sidebar.*` (what the shell actually reads). Only the values
///    the user could really change survive, in the tree that has an effect;
///  * the control centre's own navigation preferences moved out of the desktop
///    bar's tree, where they never belonged;
///  * accessibility duplicated the cursor size that Personalization owns.
QJsonObject Migrator::stepTo2(const QJsonObject &in, QStringList *log)
{
    QJsonObject out = in;

    const auto move = [&out, log](const QString &from, const QString &to) {
        const QJsonValue value = json::valueAt(out, from);
        if (value.isUndefined())
            return;
        if (json::valueAt(out, to).isUndefined()) {
            json::setValueAt(out, to, value);
            if (log)
                *log << QStringLiteral("moved %1 -> %2").arg(from, to);
        } else if (log) {
            *log << QStringLiteral("dropped %1 (%2 already set)").arg(from, to);
        }
        json::removeAt(out, from);
    };

    const auto drop = [&out, log](const QString &path, const QString &why) {
        if (json::valueAt(out, path).isUndefined())
            return;
        json::removeAt(out, path);
        if (log)
            *log << QStringLiteral("removed %1 (%2)").arg(path, why);
    };

    // The one panel value the shell honoured becomes the bar's thickness.
    move(QStringLiteral("desktop.panel.height"), QStringLiteral("appearance.sidebar.height"));
    move(QStringLiteral("desktop.panel.position"), QStringLiteral("appearance.sidebar.position"));

    // Autohide changed shape: a bool that could not express "dodge" becomes the
    // three-way mode the shell already understood.
    const QJsonValue legacyAutohide = json::valueAt(out, QStringLiteral("desktop.panel.autohide"));
    const QJsonValue legacyAutoHide = json::valueAt(out, QStringLiteral("desktop.panel.autoHide"));
    const QJsonValue autohide = legacyAutohide.isUndefined() ? legacyAutoHide : legacyAutohide;
    if (!autohide.isUndefined()
        && json::valueAt(out, QStringLiteral("appearance.sidebar.autohide")).isUndefined()) {
        json::setValueAt(out, QStringLiteral("appearance.sidebar.autohide"),
                         autohide.toBool() ? QStringLiteral("always") : QStringLiteral("none"));
        if (log)
            *log << QStringLiteral("converted desktop.panel.autohide -> appearance.sidebar.autohide");
    }

    drop(QStringLiteral("desktop.panel.autohide"), QStringLiteral("superseded"));
    drop(QStringLiteral("desktop.panel.autoHide"), QStringLiteral("duplicate spelling"));
    drop(QStringLiteral("desktop.panel.style"), QStringLiteral("the shell never read it"));
    drop(QStringLiteral("desktop.panel.floating"), QStringLiteral("duplicate of style"));
    drop(QStringLiteral("desktop.panel.modules"), QStringLiteral("appearance.sidebar.modules is authoritative"));
    drop(QStringLiteral("desktop.panel"), QStringLiteral("empty after the merge"));

    // The control centre's own chrome, out of the desktop bar's tree.
    move(QStringLiteral("appearance.sidebar.mode"), QStringLiteral("appearance.controlCenter.mode"));
    move(QStringLiteral("appearance.sidebar.width"), QStringLiteral("appearance.controlCenter.width"));
    move(QStringLiteral("appearance.sidebar.showProfile"), QStringLiteral("appearance.controlCenter.showProfile"));
    move(QStringLiteral("appearance.sidebar.showSearch"), QStringLiteral("appearance.controlCenter.showSearch"));

    // Cursor size has a single owner again.
    move(QStringLiteral("accessibility.cursorSize"), QStringLiteral("appearance.cursorSize"));

    // `compositor.*` described gaps, blur, opacity and animations a second
    // time, in different units. The trees that the backends read win.
    move(QStringLiteral("compositor.gaps.inner"), QStringLiteral("windowManager.gapsIn"));
    move(QStringLiteral("compositor.gaps.outer"), QStringLiteral("windowManager.gapsOut"));
    move(QStringLiteral("compositor.blur.enabled"), QStringLiteral("appearance.effects.blurEnabled"));
    move(QStringLiteral("compositor.blur.passes"), QStringLiteral("appearance.effects.blurPasses"));
    move(QStringLiteral("compositor.animations.curve"), QStringLiteral("windowManager.animations.curve"));
    move(QStringLiteral("compositor.animations.speed"), QStringLiteral("windowManager.animations.speedMultiplier"));

    // Opacity changed unit as well as owner: percent becomes a fraction.
    for (const auto &pair : { std::pair<const char *, const char *>{ "compositor.opacity.active", "appearance.effects.opacityActive" },
                              std::pair<const char *, const char *>{ "compositor.opacity.inactive", "appearance.effects.opacityInactive" } }) {
        const QString from = QString::fromLatin1(pair.first);
        const QString to = QString::fromLatin1(pair.second);
        const QJsonValue percent = json::valueAt(out, from);
        if (percent.isUndefined())
            continue;
        if (json::valueAt(out, to).isUndefined()) {
            json::setValueAt(out, to, qBound(0.0, percent.toDouble() / 100.0, 1.0));
            if (log)
                *log << QStringLiteral("converted %1 (percent) -> %2 (fraction)").arg(from, to);
        }
        json::removeAt(out, from);
    }

    drop(QStringLiteral("compositor"), QStringLiteral("every value now has a single owner"));

    return out;
}

/// v2 -> v3 moves the lock screen out of `desktop.lockScreen`.
///
/// The Quickshell lock surface reads a top-level `lockscreen` object straight
/// out of settings.json, so that is the tree with an actual consumer. The old
/// one also carried three spellings of the blur radius and two of the idle
/// timer; each collapses into one key here.
QJsonObject Migrator::stepTo3(const QJsonObject &in, QStringList *log)
{
    QJsonObject out = in;

    const QJsonValue legacy = json::valueAt(out, QStringLiteral("desktop.lockScreen"));
    if (!legacy.isObject()) {
        json::removeAt(out, QStringLiteral("desktop.lockScreen"));
        return out;
    }
    const QJsonObject old = legacy.toObject();

    const auto put = [&out, log](const QString &key, const QJsonValue &value) {
        const QString path = QStringLiteral("lockscreen.") + key;
        if (value.isUndefined() || !json::valueAt(out, path).isUndefined())
            return;
        json::setValueAt(out, path, value);
        if (log)
            *log << QStringLiteral("moved desktop.lockScreen -> %1").arg(path);
    };

    put(QStringLiteral("engine"), old.value(QStringLiteral("engine")));
    put(QStringLiteral("showMedia"), old.value(QStringLiteral("showMedia")));
    put(QStringLiteral("showClock"), old.value(QStringLiteral("showClock")));
    put(QStringLiteral("showCapsLockWarning"), old.value(QStringLiteral("showCapsLock")));

    // Three names for the same radius; the first one the user actually set wins.
    for (const QString &name : { QStringLiteral("blur"), QStringLiteral("blurRadius"),
                                 QStringLiteral("blurAmount") }) {
        const QJsonValue v = old.value(name);
        if (!v.isUndefined()) {
            put(QStringLiteral("wallpaperBlur"), v);
            break;
        }
    }
    if (old.value(QStringLiteral("blurWallpaper")).isBool()
        && !old.value(QStringLiteral("blurWallpaper")).toBool()) {
        json::setValueAt(out, QStringLiteral("lockscreen.wallpaperBlur"), 0);
        if (log)
            *log << QStringLiteral("blurWallpaper was off -> lockscreen.wallpaperBlur = 0");
    }

    // Two names for the idle timer.
    for (const QString &name : { QStringLiteral("idleLockMinutes"), QStringLiteral("idleTimeout") }) {
        const QJsonValue v = old.value(name);
        if (!v.isUndefined()) {
            put(QStringLiteral("idleLockMinutes"), v);
            break;
        }
    }

    // backgroundMode described the backdrop in hyprlock's vocabulary; the lock
    // surface speaks of a type plus a file.
    const QString mode = old.value(QStringLiteral("backgroundMode")).toString();
    QString customPath = old.value(QStringLiteral("customImagePath")).toString();
    if (customPath.isEmpty())
        customPath = old.value(QStringLiteral("customWallpaperPath")).toString();

    if (mode == QLatin1String("solid")) {
        put(QStringLiteral("wallpaperType"), QStringLiteral("aurora"));
        if (log)
            *log << QStringLiteral("solid backdrop -> generated aurora backdrop");
    } else {
        put(QStringLiteral("wallpaperType"), QStringLiteral("image"));
        if (mode == QLatin1String("custom") && !customPath.isEmpty())
            put(QStringLiteral("wallpaperPath"), customPath);
    }

    json::removeAt(out, QStringLiteral("desktop.lockScreen"));
    if (log)
        *log << QStringLiteral("removed desktop.lockScreen (lockscreen.* is authoritative)");

    return out;
}

/// v3 -> v4 retires the per-island colours.
///
/// The bar draws its islands as one material, so a hue per widget has nothing
/// to apply to; the modes that produced them are gone and the saved map with
/// them. A custom colour the user had picked is kept as the single island
/// colour rather than being thrown away.
QJsonObject Migrator::stepTo4(const QJsonObject &in, QStringList *log)
{
    QJsonObject out = in;

    const QString mode = json::valueAt(out, QStringLiteral("appearance.sidebar.widgetColorMode")).toString();
    if (mode == QLatin1String("per-widget") || mode == QLatin1String("random")) {
        // Salvage one colour out of the map so the bar does not silently change
        // appearance more than it has to.
        const QJsonValue map = json::valueAt(out, QStringLiteral("appearance.sidebar.perWidgetColors"));
        QString salvaged;
        if (map.isObject()) {
            const QJsonObject colours = map.toObject();
            if (!colours.isEmpty())
                salvaged = colours.begin().value().toString();
        }

        if (!salvaged.isEmpty()) {
            json::setValueAt(out, QStringLiteral("appearance.sidebar.widgetColorMode"), QStringLiteral("custom"));
            json::setValueAt(out, QStringLiteral("appearance.sidebar.widgetColor"), salvaged);
            if (log)
                *log << QStringLiteral("kept %1 as the single island colour").arg(salvaged);
        } else {
            json::removeAt(out, QStringLiteral("appearance.sidebar.widgetColorMode"));
            if (log)
                *log << QStringLiteral("dropped the %1 island colour mode").arg(mode);
        }
    }

    if (!json::valueAt(out, QStringLiteral("appearance.sidebar.perWidgetColors")).isUndefined()) {
        json::removeAt(out, QStringLiteral("appearance.sidebar.perWidgetColors"));
        if (log)
            *log << QStringLiteral("removed appearance.sidebar.perWidgetColors");
    }

    return out;
}

/// v4 -> v5 clears the black island colour the retired per-widget studio left.
///
/// That studio seeded its picker with pure black and persisted it the moment it
/// was opened, so a user who only looked at the page ends up with islands the
/// same colour as the void: invisible against a dark bar, and indistinguishable
/// from "no colour picked". Nobody chooses #000000 for a surface that has to
/// read as lifted, so a pure-black custom colour is treated as the residue it
/// is and the island colour goes back to being derived from the bar.
QJsonObject Migrator::stepTo5(const QJsonObject &in, QStringList *log)
{
    QJsonObject out = in;

    const QString mode = json::valueAt(out, QStringLiteral("appearance.sidebar.widgetColorMode")).toString();
    const QString colour = json::valueAt(out, QStringLiteral("appearance.sidebar.widgetColor")).toString();
    const QString normalised = colour.trimmed().toLower();

    if (mode == QLatin1String("custom")
        && (normalised == QLatin1String("#000000") || normalised == QLatin1String("#ff000000"))) {
        json::setValueAt(out, QStringLiteral("appearance.sidebar.widgetColorMode"), QStringLiteral("default"));
        json::removeAt(out, QStringLiteral("appearance.sidebar.widgetColor"));
        if (log)
            *log << QStringLiteral("dropped the black island colour left by the per-widget studio");
    }

    return out;
}

/// v5 -> v6 retires the flat-grid and ribbon switcher styles.
///
/// One Windows-style switcher replaces both of them. A config still naming a
/// style this build has never heard of would silently fall back to the
/// isometric look with no hint why, so the style is rewritten -- and the two
/// knobs that mean the same thing in the new style, how many windows fit in a
/// row and how wide a thumbnail is, come across with it instead of resetting.
QJsonObject Migrator::stepTo6(const QJsonObject &in, QStringList *log)
{
    QJsonObject out = in;

    const QString style = json::valueAt(out, QStringLiteral("windowManager.switcher.style")).toString();
    if (style == QLatin1String("flatGrid") || style == QLatin1String("ribbon")) {
        json::setValueAt(out, QStringLiteral("windowManager.switcher.style"), QStringLiteral("windows"));
        if (log)
            *log << QStringLiteral("switcher style %1 no longer exists -- moved to windows").arg(style);
    }

    const auto carry = [&out, log](const QString &from, const QString &to) {
        const QJsonValue value = json::valueAt(out, from);
        if (value.isUndefined() || !json::valueAt(out, to).isUndefined())
            return;
        json::setValueAt(out, to, value);
        if (log)
            *log << QStringLiteral("carried %1 -> %2").arg(from, to);
    };

    carry(QStringLiteral("windowManager.switcher.styles.flatGrid.columns"),
          QStringLiteral("windowManager.switcher.styles.windows.columns"));
    carry(QStringLiteral("windowManager.switcher.styles.flatGrid.cellWidth"),
          QStringLiteral("windowManager.switcher.styles.windows.tileWidth"));
    carry(QStringLiteral("windowManager.switcher.styles.flatGrid.aspect"),
          QStringLiteral("windowManager.switcher.styles.windows.aspect"));
    carry(QStringLiteral("windowManager.switcher.styles.flatGrid.gap"),
          QStringLiteral("windowManager.switcher.styles.windows.gap"));

    // The rest described geometry the new style does not have -- ribbon anchors,
    // edge peek, selection modes. Leaving them behind would keep dead keys in
    // every config forever.
    json::removeAt(out, QStringLiteral("windowManager.switcher.styles.flatGrid"));
    json::removeAt(out, QStringLiteral("windowManager.switcher.styles.ribbon"));

    return out;
}

/// v6 -> v7 drops every switcher setting except the style.
///
/// The three remaining styles are distinct layouts, not one grid with knobs:
/// the isometric field has no thumbnail width, the Activities overview has no
/// column count. The keys that survived from the retired flat-grid and ribbon
/// styles moved nothing on screen -- the shell never read them -- so they were
/// controls that lied about having an effect.
QJsonObject Migrator::stepTo7(const QJsonObject &in, QStringList *log)
{
    QJsonObject out = in;

    static const char *dead[] = {
        "windowManager.switcher.behavior",
        "windowManager.switcher.styles",
        "windowManager.switcher.trigger.delayMs",
        "windowManager.switcher.trigger.holdToPreview",
        "windowManager.switcher.trigger.releaseSelects",
    };

    int removed = 0;
    for (const char *path : dead) {
        const QString key = QString::fromLatin1(path);
        if (json::valueAt(out, key).isUndefined())
            continue;
        json::removeAt(out, key);
        ++removed;
    }

    if (removed > 0 && log)
        *log << QStringLiteral("dropped %1 switcher settings the shell never read").arg(removed);

    return out;
}

} // namespace gf
