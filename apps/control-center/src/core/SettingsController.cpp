#include "SettingsController.h"

#include "SettingsSchema.h"
#include "SettingsStore.h"

#include <QLoggingCategory>
#include <QJSValue>
#include <QUndoCommand>

#include <utility>

Q_LOGGING_CATEGORY(lcSettings, "quasar.settings")

namespace {
constexpr int kSnackbarMs = 6000;
SettingsController *s_instance = nullptr;
} // namespace

/// One undoable edit. Holds the previous values so undo restores exactly what
/// was there, including "there was no user override" (an invalid QVariant, which
/// maps back onto a reset).
class SetValueCommand : public QUndoCommand
{
public:
    SetValueCommand(SettingsController *controller, QVariantMap after, const QString &label)
        : m_controller(controller)
        , m_after(std::move(after))
    {
        setText(label);
        gf::SettingsStore *store = gf::SettingsStore::instance();
        for (auto it = m_after.constBegin(); it != m_after.constEnd(); ++it) {
            m_before.insert(it.key(), store->value(it.key()));
            m_wasDefault.insert(it.key(), store->isDefault(it.key()));
        }
    }

    /// For a change the store has already performed (a domain model wrote
    /// straight through it). The first redo() is a no-op because the values are
    /// already in place; undo() still restores the captured "before" state.
    SetValueCommand(SettingsController *controller, QVariantMap after, QVariantMap before,
                    QVariantMap wasDefault, const QString &label)
        : m_controller(controller)
        , m_after(std::move(after))
        , m_before(std::move(before))
        , m_wasDefault(std::move(wasDefault))
    {
        setText(label);
    }

    void redo() override
    {
        apply(m_after, false);
    }

    void undo() override
    {
        apply(m_before, true);
    }

private:
    void apply(const QVariantMap &values, bool restoringDefaults)
    {
        gf::SettingsStore *store = gf::SettingsStore::instance();
        const bool wasApplying = m_controller && m_controller->m_applying;
        if (m_controller)
            m_controller->m_applying = true;

        QVariantMap toSet;
        for (auto it = values.constBegin(); it != values.constEnd(); ++it) {
            if (restoringDefaults && m_wasDefault.value(it.key()).toBool()) {
                store->reset(it.key());
                continue;
            }
            toSet.insert(it.key(), it.value());
        }

        QString error;
        if (!toSet.isEmpty() && !store->setMany(toSet, gf::SettingsStore::Origin::Ui, &error))
            qCWarning(lcSettings) << "undo/redo step failed:" << error;

        if (m_controller)
            m_controller->m_applying = wasApplying;
    }

    SettingsController *m_controller = nullptr;
    QVariantMap m_after;
    QVariantMap m_before;
    QVariantMap m_wasDefault;
};

SettingsController *SettingsController::create(QQmlEngine *, QJSEngine *)
{
    if (!s_instance)
        s_instance = new SettingsController(gf::SettingsStore::instance());
    QQmlEngine::setObjectOwnership(s_instance, QQmlEngine::CppOwnership);
    return s_instance;
}

SettingsController *SettingsController::global()
{
    if (!s_instance)
        s_instance = new SettingsController(gf::SettingsStore::instance());
    return s_instance;
}

SettingsController::SettingsController(gf::SettingsStore *store, QObject *parent)
    : QObject(parent)
    , m_store(store)
{
    m_undoStack.setUndoLimit(100);

    m_snackbarTimer.setSingleShot(true);
    m_snackbarTimer.setInterval(kSnackbarMs);
    connect(&m_snackbarTimer, &QTimer::timeout, this, &SettingsController::dismissSnackbar);

    connect(&m_undoStack, &QUndoStack::canUndoChanged, this, &SettingsController::undoStateChanged);
    connect(&m_undoStack, &QUndoStack::canRedoChanged, this, &SettingsController::undoStateChanged);
    connect(&m_undoStack, &QUndoStack::undoTextChanged, this, &SettingsController::undoStateChanged);

    m_adoptTimer.setSingleShot(true);
    m_adoptTimer.setInterval(200);
    connect(&m_adoptTimer, &QTimer::timeout, this, &SettingsController::flushAdopted);

    connect(m_store, &gf::SettingsStore::changed, this,
            [this](const QString &path, const QVariant &oldValue, const QVariant &newValue,
                   gf::SettingsStore::Origin origin) {
                emit valueChanged(path, newValue);
                if (origin == gf::SettingsStore::Origin::Ui)
                    adoptExternalChange(path, oldValue, newValue);
            });

    connect(m_store, &gf::SettingsStore::persisted, this,
            [this](const QString &, const QVariantMap &, quint64, const QString &) {
                emit revisionChanged();
            });

    connect(m_store, &gf::SettingsStore::reloadedFromDisk, this,
            [this](const QVariantMap &patch, quint64) {
                emit revisionChanged();
                // A hand edit invalidates the undo history: the baseline moved.
                m_undoStack.clear();
                showMessage(tr("settings.json changed on disk (%n key(s) reloaded)", nullptr, patch.size()));
            });

    connect(m_store, &gf::SettingsStore::writeFailed, this,
            [this](const QString &error) { showMessage(error, true); });
}

quint64 SettingsController::revision() const
{
    return m_store->revision();
}

QVariant SettingsController::value(const QString &path) const
{
    return m_store->value(path);
}

QVariant SettingsController::defaultValue(const QString &path) const
{
    return m_store->defaultValue(path);
}

bool SettingsController::isDefault(const QString &path) const
{
    return m_store->isDefault(path);
}

bool SettingsController::setValue(const QString &path, const QVariant &value, const QString &label,
                                  bool silent)
{
    QVariant val = value;
    if (val.userType() == qMetaTypeId<QJSValue>() || QString::fromLatin1(val.typeName()) == QLatin1String("QJSValue")) {
        val = val.value<QJSValue>().toVariant();
    }
    return setMany(QVariantMap{ { path, val } }, label, silent);
}

bool SettingsController::setMany(const QVariantMap &patch, const QString &label, bool silent)
{
    if (patch.isEmpty())
        return true;

    // Drop no-ops so a binding write-back never pollutes the undo history.
    QVariantMap effective;
    for (auto it = patch.constBegin(); it != patch.constEnd(); ++it) {
        QVariant val = it.value();
        if (val.userType() == qMetaTypeId<QJSValue>() || QString::fromLatin1(val.typeName()) == QLatin1String("QJSValue")) {
            val = val.value<QJSValue>().toVariant();
        }
        if (m_store->value(it.key()) != val)
            effective.insert(it.key(), val);
    }
    if (effective.isEmpty())
        return true;

    const QString text = !label.isEmpty()
                             ? label
                             : (m_inTransaction ? m_transactionLabel
                                                : labelFor(effective.firstKey(), effective.first()));

    // Anything still queued for adoption belongs to an earlier interaction.
    flushAdopted();

    auto *command = new SetValueCommand(this, effective, text);
    m_undoStack.push(command);   // push() calls redo(), which performs the write

    if (!m_inTransaction && !silent)
        offerUndo(text);
    return true;
}

void SettingsController::remember(const QVariantMap &patch)
{
    if (patch.isEmpty())
        return;

    QVariantMap effective;
    for (auto it = patch.constBegin(); it != patch.constEnd(); ++it) {
        QVariant val = it.value();
        if (val.userType() == qMetaTypeId<QJSValue>()
            || QString::fromLatin1(val.typeName()) == QLatin1String("QJSValue")) {
            val = val.value<QJSValue>().toVariant();
        }
        if (m_store->value(it.key()) != val)
            effective.insert(it.key(), val);
    }
    if (effective.isEmpty())
        return;

    // Internal, so the adoption path leaves it alone as well: it is the
    // application writing its own bookkeeping, not a control being used.
    m_store->setMany(effective, gf::SettingsStore::Origin::Internal);
}

bool SettingsController::reset(const QString &path)
{
    const bool ok = m_store->reset(path);
    if (ok) {
        m_undoStack.clear();   // reset is deliberately a hard boundary
        offerUndo(tr("Reset %1 to default").arg(path.section(QLatin1Char('.'), -1)));
        emit undoStateChanged();
    }
    return ok;
}

void SettingsController::beginTransaction(const QString &label)
{
    m_transactionLabel = label;
    m_inTransaction = true;
    m_undoStack.beginMacro(label);
}

void SettingsController::commitTransaction()
{
    if (!m_inTransaction)
        return;
    m_undoStack.endMacro();
    m_inTransaction = false;
    offerUndo(m_transactionLabel);
    m_transactionLabel.clear();
}

void SettingsController::undo()
{
    if (!m_undoStack.canUndo())
        return;
    const QString text = m_undoStack.undoText();
    m_undoStack.undo();
    showMessage(tr("Undone: %1").arg(text));
}

void SettingsController::redo()
{
    if (m_undoStack.canRedo())
        m_undoStack.redo();
}

void SettingsController::adoptExternalChange(const QString &path, const QVariant &oldValue,
                                             const QVariant &newValue)
{
    if (m_applying)
        return;   // our own undo stack performed this write

    if (!m_adoptBefore.contains(path)) {
        m_adoptBefore.insert(path, oldValue);
        // The store reports values, not whether an override existed. Treating
        // "was the default value" as "had no override" makes undo restore the
        // same effective state, which is what the user sees.
        m_adoptWasDefault.insert(path, oldValue == m_store->defaultValue(path));
    }
    m_adoptAfter.insert(path, newValue);
    m_adoptTimer.start();
}

void SettingsController::flushAdopted()
{
    m_adoptTimer.stop();
    if (m_adoptAfter.isEmpty())
        return;

    const QVariantMap after = std::exchange(m_adoptAfter, {});
    const QVariantMap before = std::exchange(m_adoptBefore, {});
    const QVariantMap wasDefault = std::exchange(m_adoptWasDefault, {});

    const QString text = m_inTransaction ? m_transactionLabel
                                         : labelFor(after.firstKey(), after.first());

    m_applying = true;
    m_undoStack.push(new SetValueCommand(this, after, before, wasDefault, text));
    m_applying = false;

    if (!m_inTransaction)
        offerUndo(text);
}

QString SettingsController::labelFor(const QString &path, const QVariant &value) const
{
    const gf::SchemaEntry *entry = gf::SettingsSchema::instance().entry(path);
    const QString name = entry && !entry->title.isEmpty() ? entry->title : path.section(QLatin1Char('.'), -1);

    if (value.typeId() == QMetaType::Bool)
        return value.toBool() ? tr("%1 enabled").arg(name) : tr("%1 disabled").arg(name);
    return tr("%1 changed").arg(name);
}

void SettingsController::offerUndo(const QString &label)
{
    m_snackbarText = label;
    m_snackbarIsError = false;
    m_snackbarVisible = true;
    m_snackbarTimer.start();
    emit snackbarChanged();
}

void SettingsController::showMessage(const QString &text, bool isError)
{
    m_snackbarText = text;
    m_snackbarIsError = isError;
    m_snackbarVisible = true;
    m_snackbarTimer.start();
    emit snackbarChanged();
}

void SettingsController::dismissSnackbar()
{
    if (!m_snackbarVisible)
        return;
    m_snackbarVisible = false;
    emit snackbarChanged();
}
