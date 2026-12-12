#include "PrintersModel.h"

#include <QProcess>
#include <QRegularExpression>
#include <QLoggingCategory>

Q_LOGGING_CATEGORY(lcPrinters, "quasar.printers")

namespace gf {

static PrintersModel *s_printerInstance = nullptr;

PrintersModel::PrintersModel(QObject *parent)
    : QObject(parent)
{
    s_printerInstance = this;
    refresh();
}

PrintersModel *PrintersModel::create(QQmlEngine *, QJSEngine *)
{
    return global();
}

PrintersModel *PrintersModel::global()
{
    if (!s_printerInstance)
        s_printerInstance = new PrintersModel();
    return s_printerInstance;
}

QVariantList PrintersModel::printers() const
{
    return m_printers;
}

QString PrintersModel::defaultPrinter() const
{
    return m_defaultPrinter;
}

bool PrintersModel::cupsRunning() const
{
    return m_cupsRunning;
}

void PrintersModel::setDefaultPrinter(const QString &name)
{
    QProcess::execute(QStringLiteral("lpoptions"), {QStringLiteral("-d"), name});
    refresh();
}

void PrintersModel::printTestPage(const QString &name)
{
    // Print standard cups test banner if available, or text
    QProcess proc;
    proc.start(QStringLiteral("lp"), {QStringLiteral("-d"), name, QStringLiteral("/usr/share/cups/data/testprint")});
    proc.waitForFinished(2000);
}

void PrintersModel::cancelJobs(const QString &name)
{
    QProcess::execute(QStringLiteral("cancel"), {QStringLiteral("-a"), name});
}

void PrintersModel::refresh()
{
    queryPrinters();
}

void PrintersModel::queryPrinters()
{
    QProcess proc;
    proc.start(QStringLiteral("lpstat"), {QStringLiteral("-p"), QStringLiteral("-d")});
    if (!proc.waitForFinished(1500)) {
        m_cupsRunning = false;
        m_printers.clear();
        m_defaultPrinter.clear();
        emit cupsRunningChanged();
        emit printersChanged();
        emit defaultPrinterChanged();
        return;
    }

    m_cupsRunning = (proc.exitCode() == 0 || proc.exitCode() == 1);
    emit cupsRunningChanged();

    const QString output = QString::fromUtf8(proc.readAllStandardOutput());
    const QStringList lines = output.split(QLatin1Char('\n'), Qt::SkipEmptyParts);

    QString defPrint;
    QVariantList list;

    // e.g.: "system default destination: HP_LaserJet"
    // "printer HP_LaserJet is idle.  enabled since Wed Sep 2 20:00:00 2026"
    for (const QString &line : lines) {
        if (line.startsWith(QLatin1String("system default destination: "))) {
            defPrint = line.mid(28).trimmed();
        } else if (line.startsWith(QLatin1String("printer "))) {
            const QString rest = line.mid(8);
            const int spaceIdx = rest.indexOf(QLatin1Char(' '));
            if (spaceIdx > 0) {
                const QString name = rest.left(spaceIdx);
                const QString status = rest.mid(spaceIdx).trimmed();

                QVariantMap m;
                m[QStringLiteral("name")] = name;
                m[QStringLiteral("status")] = status;
                m[QStringLiteral("isDefault")] = (name == defPrint);
                list.append(m);
            }
        }
    }

    m_defaultPrinter = defPrint;
    m_printers = list;
    emit defaultPrinterChanged();
    emit printersChanged();
}

} // namespace gf
