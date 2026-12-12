#include <QtTest>
#include <QStandardPaths>
#include <QDir>
#include <QFile>
#include <QJsonArray>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSignalSpy>

#include "../src/actionmodel.h"

class TestActionModel : public QObject {
    Q_OBJECT

private slots:
    void initTestCase() {
        QStandardPaths::setTestModeEnabled(true);
        writeActionsJson();
    }

    void cleanupTestCase() {
        QFile::remove(configPath());
    }

    void loadsActionsFromConfig() {
        ActionModel model;
        // /hello is a plain command; /menu, /submenu, /echo and /rows are pipes.
        QCOMPARE(model.rowCount(), 6);
        QCOMPARE(model.data(model.index(0, 0), ActionModel::NameRole).toString(),
                 QStringLiteral("/hello"));
        QCOMPARE(model.data(model.index(0, 0), ActionModel::CommentRole).toString(),
                 QStringLiteral("Say hello"));
    }

    void pipeActionDetection() {
        ActionModel model;
        QVERIFY(model.isPipeAction("/menu"));
        QVERIFY(model.isPipeAction("/submenu"));
        QVERIFY(!model.isPipeAction("/hello"));
        QVERIFY(!model.isPipeAction("/nonexistent"));
        QCOMPARE(model.pipeActionNames(),
                 QStringList({QStringLiteral("/menu"), QStringLiteral("/submenu"),
                              QStringLiteral("/echo"), QStringLiteral("/rows"),
                              QStringLiteral("/script")}));
    }

    /// Roles are looked up by name: pinning the numbers is what let the model
    /// drift out of step with the rest of the launcher unnoticed.
    static QString roleValue(QAbstractItemModel *model, int row, const QByteArray &roleName) {
        const QHash<int, QByteArray> names = model->roleNames();
        for (auto it = names.cbegin(); it != names.cend(); ++it) {
            if (it.value() == roleName)
                return model->data(model->index(row, 0), it.key()).toString();
        }
        return {};
    }

    void pipeFirstRoundListsStdoutLines() {
        ActionModel model;

        model.triggerPipeAction("/menu");
        QTRY_COMPARE_WITH_TIMEOUT(model.pipeResultModel()->rowCount(), 3, 5000);

        QAbstractListModel *pipe = model.pipeResultModel();
        QCOMPARE(roleValue(pipe, 1, "name"), QStringLiteral("Two"));
        // ExecRole carries the selection marker for QML routing.
        QCOMPARE(roleValue(pipe, 0, "exec"), QStringLiteral("__pipe__:One"));
        QVERIFY(model.isPipeActive());
    }

    /// A script-file action must be able to receive the selection. The
    /// positional parameters belong to the `bash -c` that runs the command
    /// string, so the action has to pass them on explicitly.
    void scriptActionsForwardTheirArgument() {
        const QString script = QDir::tempPath() + QStringLiteral("/quasar-test-echo.sh");
        QFile f(script);
        QVERIFY(f.open(QIODevice::WriteOnly));
        f.write("#!/bin/sh\nprintf 'got:%s\\n' \"$1\"\n");
        f.close();
        QFile::setPermissions(script, QFile::ReadOwner | QFile::WriteOwner | QFile::ExeOwner);

        ActionModel model;
        model.triggerPipeAction("/script", QStringLiteral("hello"));
        QTRY_COMPARE_WITH_TIMEOUT(model.pipeResultModel()->rowCount(), 1, 5000);
        QCOMPARE(roleValue(model.pipeResultModel(), 0, "name"),
                 QStringLiteral("got:hello"));

        QFile::remove(script);
    }

    /// Rows may carry their own icon and a payload to send back, in the format
    /// rofi scripts already emit.
    void pipeRowsCarryIconAndInfo() {
        ActionModel model;

        model.triggerPipeAction("/rows");
        QTRY_COMPARE_WITH_TIMEOUT(model.pipeResultModel()->rowCount(), 2, 5000);

        QAbstractListModel *pipe = model.pipeResultModel();
        QCOMPARE(roleValue(pipe, 0, "name"), QStringLiteral("Pretty name"));
        QCOMPARE(roleValue(pipe, 0, "iconName"), QStringLiteral("/tmp/thumb.png"));
        // The script gets its own payload back, not the text on screen.
        QCOMPARE(roleValue(pipe, 0, "exec"), QStringLiteral("__pipe__:/real/path.mp4"));
        // A row without extras still works.
        QCOMPARE(roleValue(pipe, 1, "name"), QStringLiteral("Plain"));
        QCOMPARE(roleValue(pipe, 1, "exec"), QStringLiteral("__pipe__:Plain"));
    }

    void pipeRoundTripReplacesMenu() {
        ActionModel model;
        QSignalSpy menuSpy(&model, &ActionModel::pipeMenuUpdated);

        model.triggerPipeAction("/submenu");
        QTRY_COMPARE(model.pipeResultModel()->rowCount(), 3);

        // Selecting "A" must re-invoke the script with $1=A → sub-menu X/Y.
        model.selectPipeItem("A");
        QVERIFY(menuSpy.wait(5000));
        QAbstractListModel *pipe = model.pipeResultModel();
        QCOMPARE(pipe->rowCount(), 2);
        QCOMPARE(roleValue(pipe, 0, "name"),
                 QStringLiteral("X"));
        QVERIFY(model.isPipeActive());
    }

    void pipeRoundTripEmptyStdoutCloses() {
        ActionModel model;
        QSignalSpy doneSpy(&model, &ActionModel::pipeActionDone);

        model.triggerPipeAction("/submenu");
        QTRY_COMPARE(model.pipeResultModel()->rowCount(), 3);

        // The script prints nothing for $1=X: action performed → close.
        model.selectPipeItem("X");
        QVERIFY(doneSpy.wait(5000));
        QCOMPARE(model.pipeResultModel()->rowCount(), 0);
        QVERIFY(!model.isPipeActive());
    }

    void inputQueryPipePassesRemainderAsArg() {
        ActionModel model;
        model.triggerPipeAction("/echo", QStringLiteral("payload"));
        QTRY_COMPARE_WITH_TIMEOUT(model.pipeResultModel()->rowCount(), 1, 5000);
        QCOMPARE(model.pipeResultModel()->data(model.pipeResultModel()->index(0, 0),
                                               Qt::UserRole + 1).toString(),
                 QStringLiteral("payload"));
        // "input": "query" disables remainder filtering in the matcher.
        QVERIFY(!model.pipeFiltersByRemainder());
    }

private:
    static QString configPath() {
        return QStandardPaths::writableLocation(QStandardPaths::ConfigLocation)
               + "/quasar/actions.json";
    }

    static void writeActionsJson() {
        QDir().mkpath(QFileInfo(configPath()).absolutePath());

        QJsonArray actions;
        actions.append(QJsonObject{
            {"name", "/hello"},
            {"command", "printf hello"},
            {"icon", "utilities-terminal"},
            {"description", "Say hello"},
        });
        actions.append(QJsonObject{
            {"name", "/menu"},
            {"type", "pipe"},
            {"command", "printf 'One\\nTwo\\nThree'"},
            {"icon", "list-view"},
            {"description", "Simple menu"},
        });
        // Multi-step script: no args → menu; $1=A → sub-menu; $1=X → done.
        actions.append(QJsonObject{
            {"name", "/submenu"},
            {"type", "pipe"},
            {"command",
             "if [ \"$1\" = \"A\" ]; then printf 'X\\nY'; "
             "elif [ -z \"$1\" ]; then printf 'A\\nB\\nC'; fi"},
            {"icon", "view-list-tree"},
            {"description", "Multi-step menu"},
        });
        actions.append(QJsonObject{
            {"name", "/echo"},
            {"type", "pipe"},
            {"input", "query"},
            {"command", "printf '%s\\n' \"$1\""},
            {"icon", "edit-copy"},
            {"description", "Echoes the query"},
        });

        // Rows with rofi's per-row extensions: a display name, its own icon,
        // and a payload that differs from the text.
        actions.append(QJsonObject{
            {"name", "/rows"},
            {"type", "pipe"},
            {"command",
             "printf 'Pretty name\\0icon\\037/tmp/thumb.png\\037info\\037/real/path.mp4\\nPlain\\n'"},
            {"icon", "image-x-generic"},
            {"description", "Rows with icons"},
        });

        // A pipe action naming a script file, with the selection forwarded.
        actions.append(QJsonObject{
            {"name", "/script"},
            {"type", "pipe"},
            {"input", "query"},
            {"command", QDir::tempPath() + "/quasar-test-echo.sh \"$1\""},
            {"icon", "utilities-terminal"},
            {"description", "Script file action"},
        });

        QFile f(configPath());
        f.open(QIODevice::WriteOnly);
        f.write(QJsonDocument(actions).toJson());
        f.close();
    }
};

QTEST_MAIN(TestActionModel)
#include "test_actionmodel.moc"
