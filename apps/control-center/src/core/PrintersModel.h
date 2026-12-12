#pragma once

#include <QObject>
#include <QQmlEngine>
#include <QString>
#include <QVariantList>
#include <QVariantMap>

namespace gf {

/**
 * PrintersModel — CUPS Printer & Scanner Manager singleton.
 */
class PrintersModel : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(QVariantList printers READ printers NOTIFY printersChanged)
    Q_PROPERTY(QString defaultPrinter READ defaultPrinter NOTIFY defaultPrinterChanged)
    Q_PROPERTY(bool cupsRunning READ cupsRunning NOTIFY cupsRunningChanged)

public:
    explicit PrintersModel(QObject *parent = nullptr);

    static PrintersModel *create(QQmlEngine *, QJSEngine *);
    static PrintersModel *global();

    QVariantList printers() const;
    QString defaultPrinter() const;
    bool cupsRunning() const;

    Q_INVOKABLE void refresh();
    Q_INVOKABLE void setDefaultPrinter(const QString &name);
    Q_INVOKABLE void printTestPage(const QString &name);
    Q_INVOKABLE void cancelJobs(const QString &name);

signals:
    void printersChanged();
    void defaultPrinterChanged();
    void cupsRunningChanged();

private:
    void queryPrinters();

    QVariantList m_printers;
    QString m_defaultPrinter;
    bool m_cupsRunning = false;
};

} // namespace gf
