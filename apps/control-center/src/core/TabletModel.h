#pragma once

#include <QObject>
#include <QStringList>
#include <QVariantList>
#include <QVariantMap>
#include <QtQml/qqml.h>

namespace gf {

struct TabletCapabilities {
    bool hasTablet = false;
    QString name;
    QString sysPath;
    bool supportsOutputMapping = false;
    bool supportsPressure = false;
    bool supportsButtons = false;
};

class TabletModel : public QObject
{
    Q_OBJECT
    QML_ELEMENT
    QML_SINGLETON

    Q_PROPERTY(bool hasTablet READ hasTablet NOTIFY tabletChanged)
    Q_PROPERTY(QString tabletName READ tabletName NOTIFY tabletChanged)
    Q_PROPERTY(QString mappedOutput READ mappedOutput WRITE setMappedOutput NOTIFY mappedOutputChanged)
    Q_PROPERTY(bool leftHanded READ leftHanded WRITE setLeftHanded NOTIFY leftHandedChanged)
    Q_PROPERTY(QVariantList availableOutputs READ availableOutputs NOTIFY availableOutputsChanged)

public:
    explicit TabletModel(QObject *parent = nullptr);

    static TabletModel *create(QQmlEngine *, QJSEngine *);
    static TabletModel *global();

    bool hasTablet() const { return m_caps.hasTablet; }
    QString tabletName() const { return m_caps.name; }
    QString mappedOutput() const { return m_mappedOutput; }
    bool leftHanded() const { return m_leftHanded; }
    QVariantList availableOutputs() const { return m_availableOutputs; }

    void setMappedOutput(const QString &out);
    void setLeftHanded(bool left);

    Q_INVOKABLE void refresh();

signals:
    void tabletChanged();
    void mappedOutputChanged();
    void leftHandedChanged();
    void availableOutputsChanged();

private:
    void probeDevices();

    TabletCapabilities m_caps;
    QString m_mappedOutput;
    bool m_leftHanded = false;
    QVariantList m_availableOutputs;
};

} // namespace gf
