#include "HyprlandRuntime.h"

#include "SettingsController.h"

#include <QLoggingCategory>
#include <QProcess>
#include <QProcessEnvironment>
#include <QStandardPaths>

#include <utility>

Q_LOGGING_CATEGORY(lcHyprRuntime, "quasar.hyprland.runtime")

namespace gf {

bool HyprlandRuntime::available()
{
    if (QStandardPaths::findExecutable(QStringLiteral("hyprctl")).isEmpty())
        return false;
    return QProcessEnvironment::systemEnvironment()
        .contains(QStringLiteral("HYPRLAND_INSTANCE_SIGNATURE"));
}

QString HyprlandRuntime::luaLiteral(const QVariant &value)
{
    switch (value.typeId()) {
    case QMetaType::Bool:
        return value.toBool() ? QStringLiteral("true") : QStringLiteral("false");
    case QMetaType::Int:
    case QMetaType::UInt:
    case QMetaType::LongLong:
    case QMetaType::ULongLong:
        return QString::number(value.toLongLong());
    case QMetaType::Double:
    case QMetaType::Float: {
        QString number = QString::number(value.toDouble(), 'f', 3);
        while (number.contains(QLatin1Char('.')) && number.endsWith(QLatin1Char('0')))
            number.chop(1);
        if (number.endsWith(QLatin1Char('.')))
            number.chop(1);
        return number;
    }
    default:
        break;
    }

    QString text = value.toString();
    text.replace(QLatin1Char('\\'), QLatin1String("\\\\"));
    text.replace(QLatin1Char('\''), QLatin1String("\\'"));
    return QLatin1Char('\'') + text + QLatin1Char('\'');
}

void HyprlandRuntime::applyOption(QObject *context, const QString &section, const QString &key,
                                  const QVariant &value, RevertFn revert)
{
    applyLua(context,
             QStringLiteral("hl.config({ %1 = { %2 = %3 } })")
                 .arg(section, key, luaLiteral(value)),
             std::move(revert));
}

void HyprlandRuntime::applyDeviceOption(QObject *context, const QString &device, const QString &key,
                                        const QVariant &value, RevertFn revert)
{
    if (device.isEmpty()) {
        qCWarning(lcHyprRuntime) << "refusing to apply" << key << "without a device name";
        return;
    }
    applyLua(context,
             QStringLiteral("hl.device({ name = %1, %2 = %3 })")
                 .arg(luaLiteral(device), key, luaLiteral(value)),
             std::move(revert));
}

void HyprlandRuntime::applyLua(QObject *context, const QString &code, RevertFn revert)
{
    run(context, {QStringLiteral("eval"), code}, std::move(revert));
}

void HyprlandRuntime::run(QObject *context, const QStringList &args, RevertFn revert)
{
    const QStringList code = args;
    const auto fail = [code, revert](const QString &reason) {
        qCWarning(lcHyprRuntime) << "hyprctl" << code << "->" << reason;
        if (revert)
            revert();
        if (auto *settings = SettingsController::global())
            settings->showMessage(QObject::tr("The compositor rejected the change: %1").arg(reason), true);
    };

    if (!available()) {
        fail(QObject::tr("Hyprland is not running"));
        return;
    }

    auto *proc = new QProcess(context);
    QObject::connect(proc, &QProcess::finished, proc,
                     [proc, fail](int exitCode, QProcess::ExitStatus status) {
                         const QString out = QString::fromUtf8(proc->readAllStandardOutput()).trimmed();
                         const QString err = QString::fromUtf8(proc->readAllStandardError()).trimmed();
                         proc->deleteLater();

                         // `hyprctl eval` exits 0 even when the compositor refuses
                         // the code, so the reply body is the only real signal.
                         if (exitCode != 0 || status != QProcess::NormalExit) {
                             fail(err.isEmpty() ? QObject::tr("hyprctl exited with %1").arg(exitCode) : err);
                             return;
                         }
                         if (out.compare(QStringLiteral("ok"), Qt::CaseInsensitive) != 0)
                             fail(out.isEmpty() ? QObject::tr("no reply from the compositor") : out);
                     });
    QObject::connect(proc, &QProcess::errorOccurred, proc, [proc, fail](QProcess::ProcessError) {
        fail(QObject::tr("could not run hyprctl"));
        proc->deleteLater();
    });

    proc->start(QStringLiteral("hyprctl"), args);
}

} // namespace gf
