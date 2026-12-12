#pragma once

#include <QObject>
#include <QQmlEngine>
#include <QVariant>

/// Two-way binding helper between one settings key and one QML control.
///
///     SwitchRow {
///         id: row
///         heading: qsTr("Live previews")
///         checked: live.value
///         onToggled: live.value = checked
///         SettingsValue { id: live; path: "windowManager.switcher.behavior.liveThumbnails" }
///     }
///
/// Reads are instant, writes go through SettingsController, so they are
/// validated, undoable and debounced. External changes (hand edit, D-Bus, undo)
/// flow back into `value` automatically.
class SettingsValue : public QObject
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(QString path READ path WRITE setPath NOTIFY pathChanged)
    Q_PROPERTY(QVariant value READ value WRITE setValue NOTIFY valueChanged)
    Q_PROPERTY(QVariant defaultValue READ defaultValue NOTIFY valueChanged)
    Q_PROPERTY(bool isDefault READ isDefault NOTIFY valueChanged)
    /// Optional human label used by the Undo snackbar.
    Q_PROPERTY(QString label READ label WRITE setLabel NOTIFY labelChanged)
    /// Write without popping the Undo snackbar. Ctrl+Z still works; this is for
    /// controls the user clicks again and again while watching a live preview,
    /// where a toast per click is noise covering the thing being judged.
    Q_PROPERTY(bool silent READ silent WRITE setSilent NOTIFY silentChanged)

public:
    explicit SettingsValue(QObject *parent = nullptr);

    QString path() const { return m_path; }
    void setPath(const QString &path);

    QVariant value() const;
    void setValue(const QVariant &value);

    QVariant defaultValue() const;
    bool isDefault() const;

    QString label() const { return m_label; }
    void setLabel(const QString &label);

    bool silent() const { return m_silent; }
    void setSilent(bool silent);

    Q_INVOKABLE void reset();

signals:
    void pathChanged();
    void valueChanged();
    void labelChanged();
    void silentChanged();

private:
    QString m_path;
    QString m_label;
    bool m_silent = false;
};
