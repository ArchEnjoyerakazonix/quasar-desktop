#pragma once

#include <QAbstractListModel>
#include <QString>
#include <QStringList>
#include <QVector>
#include <QProcess>

struct ActionItem {
    QString name;
    QString command;
    QString iconName;
    QString description;
    // Command — executed directly on selection (default)
    // Pipe — dmenu/rofi script mode: first call (no arguments) prints the
    //        menu lines; selecting a line re-invokes the same command with
    //        the line as $1 — it may either print a follow-up menu (multi-step)
    //        or perform the action and print nothing (launcher closes).
    enum ActionType { Command, Pipe } type = Command;
    // "query" — pass the query remainder after the action name as $1 to the
    // first invocation too (e.g. "/calc 2+2" → calc.sh "2+2"); list filtering
    // by the remainder is disabled for such actions.
    QString input;
};

class ActionModel : public QAbstractListModel {
    Q_OBJECT
    Q_PROPERTY(bool pipeActive READ isPipeActive NOTIFY pipeStateChanged)
public:
    // The role numbering every other model in the launcher uses. FuzzyMatcher
    // publishes these names against these numbers, so a model that numbers its
    // roles differently gets silently rewired: this model's icons used to come
    // out as its category and its exec as its comment, which is why an action's
    // icon was never its icon and a pipe row could not be selected at all.
    enum Roles {
        NameRole = Qt::UserRole + 1,
        GenericNameRole = Qt::UserRole + 2,
        CommentRole = Qt::UserRole + 3,
        ExecRole = Qt::UserRole + 4,
        IconNameRole = Qt::UserRole + 5,
        CategoryRole = Qt::UserRole + 6,
        KeywordsRole = Qt::UserRole + 7,
        DesktopFileRole = Qt::UserRole + 8
    };

    explicit ActionModel(QObject *parent = nullptr);
    ~ActionModel() override = default;

    int rowCount(const QModelIndex &parent = QModelIndex()) const override;
    QVariant data(const QModelIndex &index, int role = Qt::DisplayRole) const override;
    QHash<int, QByteArray> roleNames() const override;

    Q_INVOKABLE void execute(const QString &command);

    // Pipe plugin support (dmenu/rofi script mode compatibility).
    Q_INVOKABLE bool isPipeAction(const QString &actionName) const;
    Q_INVOKABLE QStringList pipeActionNames() const;
    // Starts the script. `remainder` is passed as $1 for "input": "query"
    // actions (e.g. the calculator expression).
    Q_INVOKABLE void triggerPipeAction(const QString &actionName, const QString &remainder = QString());
    // Round-trip: re-invokes the active pipe script with `line` as $1.
    // A non-empty stdout replaces the menu (multi-step); empty stdout means
    // the script performed the action — pipeActionDone() is emitted.
    Q_INVOKABLE void selectPipeItem(const QString &line);
    // False when the active action uses "input": "query" — the script already
    // consumed the remainder, so list filtering must be disabled.
    Q_INVOKABLE bool pipeFiltersByRemainder() const { return m_pipeFilterByRemainder; }

    bool isPipeActive() const { return m_pipeActive; }
    QAbstractListModel *pipeResultModel() { return &m_pipeModel; }

    // Resolves the "@scripts/<name>" prefix in commands to a real path:
    // ~/.config/quasar/scripts/, then the installed share/quasar/scripts/,
    // then the build-tree assets/scripts/.
    static QString resolveScriptPath(const QString &scriptName);

signals:
    void pipeStateChanged();
    // A round-trip call produced a new menu; the current list is replaced.
    void pipeMenuUpdated();
    // The script consumed the selection and printed nothing — close.
    void pipeActionDone();

private:
    void loadFromConfig();
    void loadDefaults();
    QVector<ActionItem> loadActionsJson(const QString &path, bool *ok) const;
    void startPipeProcess(const QString &argument);

    QVector<ActionItem> m_actions;

    bool m_pipeActive = false;
    bool m_pipeSelectionRound = false;
    bool m_pipeFilterByRemainder = true;
    ActionItem m_activePipeAction;
    QProcess m_pipeProcess;

    // Result rows for the active pipe action: one row per stdout line.
    // ExecRole is "__pipe__:<line>" so QML can route selection through
    // selectPipeItem() instead of executing the line directly.
    class PipeResultModel : public QAbstractListModel {
    public:
        // Same numbering as ActionModel::Roles, for the same reason.
        enum Roles {
            NameRole = Qt::UserRole + 1,
            GenericNameRole = Qt::UserRole + 2,
            CommentRole = Qt::UserRole + 3,
            ExecRole = Qt::UserRole + 4,
            IconNameRole = Qt::UserRole + 5,
            CategoryRole = Qt::UserRole + 6,
            KeywordsRole = Qt::UserRole + 7,
            DesktopFileRole = Qt::UserRole + 8
        };
        explicit PipeResultModel(QObject *parent = nullptr)
            : QAbstractListModel(parent) {}

        int rowCount(const QModelIndex &parent = QModelIndex()) const override {
            return parent.isValid() ? 0 : m_rows.size();
        }
        QVariant data(const QModelIndex &idx, int role = Qt::DisplayRole) const override {
            if (!idx.isValid() || idx.row() < 0 || idx.row() >= m_rows.size())
                return QVariant();
            const PipeRow &row = m_rows.at(idx.row());
            // What the script gets back: its own info payload when it gave one,
            // otherwise the text the user is looking at.
            const QString selection = row.info.isEmpty() ? row.display : row.info;
            switch (role) {
            case NameRole:
            case Qt::DisplayRole:
                return row.display;
            case ExecRole:
                return QStringLiteral("__pipe__:") + selection;
            case DesktopFileRole:
                return QStringLiteral("pipe:%1:%2").arg(m_actionName, selection);
            case CommentRole:
                return row.comment.isEmpty() ? m_comment : row.comment;
            case IconNameRole:
                return row.icon.isEmpty() ? m_iconName : row.icon;
            case CategoryRole:
                return QStringLiteral("Action");
            }
            return QVariant();
        }
        QHash<int, QByteArray> roleNames() const override {
            return {
                {NameRole, "name"},
                {GenericNameRole, "genericName"},
                {CommentRole, "comment"},
                {ExecRole, "exec"},
                {IconNameRole, "iconName"},
                {CategoryRole, "categories"},
                {KeywordsRole, "keywords"},
                {DesktopFileRole, "desktopFile"}
            };
        }

        void setLines(const QString &actionName, const QString &iconName,
                      const QString &comment, const QStringList &lines) {
            beginResetModel();
            m_actionName = actionName;
            m_iconName = iconName;
            m_comment = comment;
            m_rows.clear();
            m_rows.reserve(lines.size());
            for (const QString &line : lines)
                m_rows.append(parseRow(line));
            endResetModel();
        }
        void clear() {
            beginResetModel();
            m_rows.clear();
            endResetModel();
        }

    private:
        // One row of a script's output, after the rofi row protocol has been
        // stripped off it.
        struct PipeRow {
            QString display;
            QString icon;      // empty: the action's own icon is used
            QString comment;   // empty: the action's own description is used
            QString info;      // empty: the display text is sent back instead
        };

        /**
         * Parses rofi's script-mode row extensions.
         *
         * A row may carry per-row data after a NUL: `text\0icon\x1f/path.png`,
         * and several fields may be joined with \x1f. This is the format rofi
         * scripts already emit, so they work here unchanged -- and it is what
         * lets a menu of wallpapers show the wallpapers.
         *
         * `info` is what gets sent back to the script on selection, so a row
         * can show a readable name and return a path.
         */
        static PipeRow parseRow(const QString &line) {
            PipeRow row;
            const int nul = line.indexOf(QChar(u'\0'));
            if (nul < 0) {
                row.display = line;
                return row;
            }

            row.display = line.left(nul);
            const QStringList fields = line.mid(nul + 1).split(QChar(u'\x1f'), Qt::SkipEmptyParts);
            // Fields alternate key, value: "icon", "/path", "info", "payload".
            for (int i = 0; i + 1 < fields.size(); i += 2) {
                const QString &key = fields.at(i);
                const QString &value = fields.at(i + 1);
                if (key == QLatin1String("icon"))
                    row.icon = value;
                else if (key == QLatin1String("info"))
                    row.info = value;
                else if (key == QLatin1String("comment") || key == QLatin1String("meta"))
                    row.comment = value;
            }
            return row;
        }

        QString m_actionName;
        QString m_iconName;
        QString m_comment;
        QVector<PipeRow> m_rows;
    };

    PipeResultModel m_pipeModel;
};
