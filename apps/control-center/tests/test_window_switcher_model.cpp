#include <QSignalSpy>
#include <QTest>

#include "WindowSwitcherModel.h"

using gf::WindowSwitcherModel;

namespace {

// Shaped like real `hyprctl -j clients` output. Three of these windows belong
// to the same application on purpose: that is the case an application switcher
// collapses into one entry and a window switcher must not.
QByteArray clientsJson()
{
    return R"([
      {"address":"0xaaa1","class":"kitty","title":"~/src/quasar",
       "workspace":{"id":1,"name":"1"},"monitor":0,"floating":false,
       "hidden":false,"mapped":true,"focusHistoryID":1},
      {"address":"0xaaa2","class":"kitty","title":"~/notes",
       "workspace":{"id":1,"name":"1"},"monitor":0,"floating":false,
       "hidden":false,"mapped":true,"focusHistoryID":0},
      {"address":"0xaaa3","class":"kitty","title":"htop",
       "workspace":{"id":2,"name":"2"},"monitor":0,"floating":true,
       "hidden":false,"mapped":true,"focusHistoryID":3},
      {"address":"0xbbb1","class":"firefox","title":"Hyprland Wiki",
       "workspace":{"id":1,"name":"1"},"monitor":0,"floating":false,
       "hidden":false,"mapped":true,"focusHistoryID":2},
      {"address":"0xccc1","class":"signal","title":"Signal",
       "workspace":{"id":-99,"name":"special:magic"},"monitor":0,"floating":false,
       "hidden":true,"mapped":true,"focusHistoryID":4}
    ])";
}

QByteArray activeJson()
{
    return R"({"address":"0xaaa2","class":"kitty","title":"~/notes",
               "workspace":{"id":1,"name":"1"},"monitor":"eDP-1"})";
}

QStringList titlesOf(const WindowSwitcherModel &model)
{
    QStringList titles;
    for (int row = 0; row < model.rowCount(); ++row)
        titles << model.data(model.index(row, 0), WindowSwitcherModel::TitleRole).toString();
    return titles;
}

} // namespace

class TestWindowSwitcherModel : public QObject
{
    Q_OBJECT

private slots:
    void siblingWindowsEachGetTheirOwnRow();
    void rowsCarryTheWindowAddress();
    void currentWorkspaceScopeFiltersByWorkspace();
    void allWorkspacesScopeKeepsEverything();
    void minimizedCanBeExcluded();
    void mostRecentlyFocusedComesFirst();
    void activeRowPointsAtTheFocusedWindow();
    void malformedJsonEmptiesTheModel();
    void dispatchCallsUseTheCompositorsLuaSyntax();
};

void TestWindowSwitcherModel::siblingWindowsEachGetTheirOwnRow()
{
    // The whole point: three kitty windows are three rows with three titles,
    // not one row saying "kitty".
    WindowSwitcherModel model;
    model.setScope(QStringLiteral("allWorkspaces"));
    model.setFromJson(clientsJson(), activeJson());

    const QStringList titles = titlesOf(model);
    QCOMPARE(titles.count(QStringLiteral("~/src/quasar")), 1);
    QCOMPARE(titles.count(QStringLiteral("~/notes")), 1);
    QCOMPARE(titles.count(QStringLiteral("htop")), 1);

    int kitties = 0;
    for (int row = 0; row < model.rowCount(); ++row) {
        if (model.data(model.index(row, 0), WindowSwitcherModel::AppIdRole).toString()
            == QStringLiteral("kitty")) {
            ++kitties;
        }
    }
    QCOMPARE(kitties, 3);
}

void TestWindowSwitcherModel::rowsCarryTheWindowAddress()
{
    // Activation targets an address; a class would let the compositor choose
    // which of the sibling windows to focus.
    WindowSwitcherModel model;
    model.setScope(QStringLiteral("allWorkspaces"));
    model.setFromJson(clientsJson(), activeJson());

    QSet<QString> addresses;
    for (int row = 0; row < model.rowCount(); ++row) {
        const QString address =
            model.data(model.index(row, 0), WindowSwitcherModel::AddressRole).toString();
        QVERIFY(!address.isEmpty());
        addresses.insert(address);
    }
    QCOMPARE(addresses.size(), model.rowCount());
}

void TestWindowSwitcherModel::currentWorkspaceScopeFiltersByWorkspace()
{
    WindowSwitcherModel model;
    model.setScope(QStringLiteral("currentWorkspace"));
    model.setFromJson(clientsJson(), activeJson());

    // Workspace 1 holds two kitties and firefox; htop is on 2, signal on special.
    QCOMPARE(model.rowCount(), 3);
    QVERIFY(!titlesOf(model).contains(QStringLiteral("htop")));
}

void TestWindowSwitcherModel::allWorkspacesScopeKeepsEverything()
{
    WindowSwitcherModel model;
    model.setScope(QStringLiteral("allWorkspaces"));
    model.setFromJson(clientsJson(), activeJson());

    QCOMPARE(model.rowCount(), 5);
}

void TestWindowSwitcherModel::minimizedCanBeExcluded()
{
    WindowSwitcherModel model;
    model.setScope(QStringLiteral("allWorkspaces"));
    model.setFromJson(clientsJson(), activeJson());

    // Signal sits on a special workspace and is hidden, so it counts as minimized.
    bool sawMinimized = false;
    for (int row = 0; row < model.rowCount(); ++row) {
        if (model.data(model.index(row, 0), WindowSwitcherModel::MinimizedRole).toBool())
            sawMinimized = true;
    }
    QVERIFY(sawMinimized);

    model.setIncludeMinimized(false);
    model.setFromJson(clientsJson(), activeJson());
    QCOMPARE(model.rowCount(), 4);
    QVERIFY(!titlesOf(model).contains(QStringLiteral("Signal")));
}

void TestWindowSwitcherModel::mostRecentlyFocusedComesFirst()
{
    // Tab should land on the window you were just in, the way alt-tab does.
    WindowSwitcherModel model;
    model.setScope(QStringLiteral("allWorkspaces"));
    model.setFromJson(clientsJson(), activeJson());

    const QStringList titles = titlesOf(model);
    QCOMPARE(titles.first(), QStringLiteral("~/notes"));          // focusHistoryID 0
    QCOMPARE(titles.at(1), QStringLiteral("~/src/quasar"));   // 1
    QCOMPARE(titles.at(2), QStringLiteral("Hyprland Wiki"));      // 2
}

void TestWindowSwitcherModel::activeRowPointsAtTheFocusedWindow()
{
    WindowSwitcherModel model;
    model.setScope(QStringLiteral("allWorkspaces"));
    model.setFromJson(clientsJson(), activeJson());

    QCOMPARE(model.activeRow(), 0);
    QCOMPARE(model.data(model.index(model.activeRow(), 0), WindowSwitcherModel::AddressRole)
                 .toString(),
             QStringLiteral("0xaaa2"));
}

void TestWindowSwitcherModel::malformedJsonEmptiesTheModel()
{
    WindowSwitcherModel model;
    model.setScope(QStringLiteral("allWorkspaces"));
    model.setFromJson(clientsJson(), activeJson());
    QVERIFY(model.rowCount() > 0);

    // A compositor that answers with rubbish must leave an empty switcher, not
    // a stale one pointing at windows that may no longer exist.
    model.setFromJson(QByteArray("not json at all"), QByteArray("{}"));
    QCOMPARE(model.rowCount(), 0);
}

/// This Hyprland is configured in Lua and only accepts Lua dispatch calls.
/// `hyprctl dispatch focuswindow address:0x…` answers "')' expected near
/// 'address'" and focuses nothing, which from inside the model looks like a
/// window that simply refused to come forward.
void TestWindowSwitcherModel::dispatchCallsUseTheCompositorsLuaSyntax()
{
    const QString address = QStringLiteral("0x55c4871cb140");

    QCOMPARE(WindowSwitcherModel::focusCommand(address),
             QStringLiteral("hl.dsp.focus({window = 'address:0x55c4871cb140'})"));
    QCOMPARE(WindowSwitcherModel::closeCommand(address),
             QStringLiteral("hl.dsp.window.close({ window = \"address:0x55c4871cb140\" })"));

    // The old form must not creep back in.
    QVERIFY(!WindowSwitcherModel::focusCommand(address).startsWith(QLatin1String("focuswindow")));
}

QTEST_MAIN(TestWindowSwitcherModel)
#include "test_window_switcher_model.moc"
