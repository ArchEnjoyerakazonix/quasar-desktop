#include "AppModel.h"
#include <QFileInfo>

namespace gf {

AppModel::AppModel(QObject *parent)
    : QObject(parent)
{
    // Find some browsers
    QDir dir("/usr/share/applications");
    QStringList filters;
    filters << "*browser*.desktop" << "firefox.desktop" << "chromium.desktop" << "zen.desktop" << "vivaldi*.desktop";
    dir.setNameFilters(filters);
    
    for (const QFileInfo &info : dir.entryInfoList()) {
        m_availableBrowsers << info.fileName();
    }
    m_availableBrowsers.removeDuplicates();
    
    refresh();
}

void AppModel::setDefaultWebBrowser(const QString &browser)
{
    if (m_defaultWebBrowser == browser) return;
    
    QProcess::startDetached("xdg-settings", {"set", "default-web-browser", browser});
    m_defaultWebBrowser = browser;
    emit defaultWebBrowserChanged();
}

void AppModel::refresh()
{
    QProcess *process = new QProcess(this);
    connect(process, &QProcess::finished, this, [this, process](int exitCode, QProcess::ExitStatus status) {
        if (status == QProcess::NormalExit && exitCode == 0) {
            QString out = QString::fromUtf8(process->readAllStandardOutput()).trimmed();
            if (m_defaultWebBrowser != out) {
                m_defaultWebBrowser = out;
                emit defaultWebBrowserChanged();
            }
        }
        process->deleteLater();
    });
    process->start("xdg-settings", {"get", "default-web-browser"});
}

} // namespace gf
