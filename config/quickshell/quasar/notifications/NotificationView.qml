pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import "../services"
import "../widgets"

/**
 * NotificationView.qml — Aurora Glass Notification Toast Card
 *
 * Floating glass toast: vertical gradient fill, top specular highlight,
 * hairline outline. Critical urgency tints the outline red. Hover pauses
 * the timeout, click invokes the "default" action.
 */
Item {
    id: root

    required property var modelData
    property int index: 0

    // =========================================================================
    // Properties & Normalization
    // =========================================================================
    readonly property int notifId: (modelData && (modelData.id !== undefined ? modelData.id : (modelData.notificationId !== undefined ? modelData.notificationId : 0))) || 0
    readonly property string appName: (modelData && modelData.appName) || "System"
    readonly property string summary: (modelData && modelData.summary) || ""
    readonly property string body: (modelData && modelData.body) || ""
    readonly property var actionsList: (modelData && modelData.actions) || []
    readonly property double timestamp: (modelData && modelData.time) || Date.now()
    readonly property bool isCritical: root.urgencyLevel === "critical"

    // Urgency level: "low" | "normal" | "critical"
    readonly property string urgencyLevel: {
        if (!modelData) return "normal";
        const u = modelData.urgency;
        if (u === 2 || u === "critical" || u === "Critical" || u === "urgent") return "critical";
        if (u === 0 || u === "low" || u === "Low") return "low";
        return "normal";
    }

    // =========================================================================
    // Aurora Glass Tokens
    // =========================================================================
    readonly property color colTextPrimary: typeof AppearanceService !== "undefined" ? AppearanceService.colOnSurface : "#f3f4f6"
    readonly property color colTextSecondary: typeof AppearanceService !== "undefined" ? AppearanceService.colOnSurfaceVariant : "#9ca3af"

    implicitHeight: cardBackground.implicitHeight

    // Time formatting
    function formatTime(ms: double): string {
        const diffSeconds = Math.floor((Date.now() - ms) / 1000);
        if (diffSeconds < 60) return "now";
        if (diffSeconds < 3600) return `${Math.floor(diffSeconds / 60)}m`;
        const d = new Date(ms);
        return d.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' });
    }

    function handleDefaultClick(): void {
        if (root.actionsList && Array.isArray(root.actionsList)) {
            for (let i = 0; i < root.actionsList.length; ++i) {
                const act = root.actionsList[i];
                if (act && act.identifier === "default") {
                    if (typeof NotificationService !== "undefined" && NotificationService.invokeAction) {
                        NotificationService.invokeAction(root.notifId, "default");
                    }
                    return;
                }
            }
        }
    }

    // =========================================================================
    // Card Surface
    // =========================================================================
    Rectangle {
        id: cardBackground
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top

        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: AppearanceService.isLiquidGlass ? AppearanceService.glassFillDeep : Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.97) }
            GradientStop { position: 0.5; color: AppearanceService.isLiquidGlass ? AppearanceService.glassFill : Qt.alpha(AppearanceService.colSurfaceContainer, 0.97) }
            GradientStop { position: 1.0; color: AppearanceService.isLiquidGlass ? AppearanceService.glassFillDeep : Qt.alpha(AppearanceService.colSurfaceContainerLow, 0.98) }
        }
        border.color: root.isCritical
            ? Qt.alpha(AppearanceService.colError, AppearanceService.isLiquidGlass ? 0.75 : 0.55)
            : (AppearanceService.isLiquidGlass
                ? AppearanceService.glassRim
                : (cardHoverArea.containsMouse ? Qt.alpha(AppearanceService.colOutline, 0.9) : Qt.alpha(AppearanceService.colOutlineVariant, 0.22)))
        border.width: 1
        radius: AppearanceService.isLiquidGlass ? 20 : 14
        clip: true

        LiquidGlassOverlay {
            radius: cardBackground.radius
            sheenOpacity: 0.16
            showBorder: false
        }

        Behavior on border.color { ColorAnimation { duration: AppearanceService.anim.fast } }

        implicitHeight: layoutColumn.implicitHeight + 16

        // Hover Detection
        MouseArea {
            id: cardHoverArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.ArrowCursor

            onEntered: {
                if (typeof NotificationService !== "undefined" && NotificationService.pauseTimeout) {
                    NotificationService.pauseTimeout(root.notifId);
                }
            }

            onExited: {
                if (typeof NotificationService !== "undefined" && NotificationService.resumeTimeout) {
                    NotificationService.resumeTimeout(root.notifId);
                }
            }

            onClicked: {
                root.handleDefaultClick();
            }
        }

        // DotGrid subtle texture
        DotGridTexture {
            anchors.fill: parent
            visible: !AppearanceService.isLiquidGlass
            dotSpacing: 18
            dotOpacity: 0.02
        }

        // Card Content Column
        ColumnLayout {
            id: layoutColumn
            anchors {
                left: parent.left
                right: parent.right
                top: parent.top
                leftMargin: 12
                rightMargin: 12
                topMargin: 8
                bottomMargin: 8
            }
            spacing: 4

            // 1. Header: App Badge, Timestamp, Close Button
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                // App Badge (accent-tinted pill)
                Rectangle {
                    Layout.preferredHeight: 18
                    Layout.preferredWidth: badgeRow.implicitWidth + 12
                    radius: 9
                    color: root.isCritical
                        ? Qt.alpha(AppearanceService.colErrorContainer, 0.85)
                        : Qt.alpha(AppearanceService.colPrimary, 0.14)

                    RowLayout {
                        id: badgeRow
                        anchors.centerIn: parent
                        spacing: 4

                        // The app's own icon, or nothing.
                        //
                        // There used to be a bell emoji behind it for anything
                        // that shipped no icon -- so a notification whose app
                        // had no icon was announced by a picture of a bell,
                        // which says only "this is a notification". The badge
                        // already says that by existing; the name says the rest.
                        // Sized through Layout, not through width/height: in a
                        // layout those two are overwritten, and an Image falls
                        // back to its implicit size -- the source's own pixels.
                        // An app shipping a 512 px icon therefore got a 512 px
                        // badge, drawn straight over the title and the body.
                        // sourceSize caps the decode too; nothing here needs
                        // more than twelve pixels' worth.
                        Image {
                            id: badgeIcon
                            Layout.preferredWidth: 12
                            Layout.preferredHeight: 12
                            sourceSize.width: 12
                            sourceSize.height: 12
                            source: (root.modelData && (root.modelData.appIcon || root.modelData.image_path)) || ""
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                            visible: status === Image.Ready
                        }

                        Text {
                            text: root.appName.toUpperCase()
                            font.family: AppearanceService.fontFamily
                            color: root.isCritical ? AppearanceService.colOnErrorContainer : AppearanceService.colPrimary
                            font.pixelSize: 9
                            font.bold: true
                            font.letterSpacing: 0.5
                            elide: Text.ElideRight
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                // Timestamp
                Text {
                    text: root.formatTime(root.timestamp)
                    color: root.colTextSecondary
                    font.family: AppearanceService.fontFamilyMono
                    font.pixelSize: 10
                    opacity: 0.8
                }

                // Compact Close Button
                Rectangle {
                    Layout.preferredWidth: 20
                    Layout.preferredHeight: 20
                    radius: 10
                    color: closeHoverArea.containsMouse ? Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.9) : "transparent"

                    Text {
                        anchors.centerIn: parent
                        text: "✕"
                        color: closeHoverArea.containsMouse ? AppearanceService.colOnSurface : root.colTextSecondary
                        font.pixelSize: 10
                    }

                    MouseArea {
                        id: closeHoverArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (typeof NotificationService !== "undefined" && NotificationService.dismiss) {
                                NotificationService.dismiss(root.notifId);
                            }
                        }
                    }
                }
            }

            // 2. Summary / Title
            Text {
                Layout.fillWidth: true
                text: root.summary
                color: root.colTextPrimary
                // Named, not inherited. With no family set these two fell back
                // to Qt's default face, which on this machine is a narrow
                // condensed one -- so every banner was set in a typeface that
                // appears nowhere else in the shell.
                font.family: AppearanceService.fontFamily
                font.pixelSize: 13
                font.weight: Font.DemiBold
                elide: Text.ElideRight
                maximumLineCount: 2
                wrapMode: Text.WordWrap
                visible: root.summary.length > 0
            }

            // 3. Body Text
            Text {
                Layout.fillWidth: true
                text: root.body
                color: root.colTextSecondary
                font.family: AppearanceService.fontFamily
                font.pixelSize: 12
                textFormat: Text.StyledText
                wrapMode: Text.WordWrap
                maximumLineCount: 6
                elide: Text.ElideRight
                lineHeight: 1.25
                visible: root.body.length > 0
            }

            // 4. Action Buttons (if any)
            RowLayout {
                Layout.fillWidth: true
                Layout.topMargin: 4
                spacing: 6
                visible: actionsRepeater.count > 0

                Repeater {
                    id: actionsRepeater
                    model: {
                        if (!root.actionsList || !Array.isArray(root.actionsList)) return [];
                        return root.actionsList.filter(a => a && a.identifier !== "default");
                    }

                    delegate: Rectangle {
                        id: actionButton
                        required property var modelData
                        Layout.fillWidth: true
                        Layout.preferredHeight: 24
                        radius: 8
                        color: actBtnArea.containsMouse ? Qt.alpha(AppearanceService.colSurfaceContainerHighest, 0.95) : Qt.alpha(AppearanceService.colSurfaceContainerHigh, 0.8)
                        border.color: Qt.alpha(AppearanceService.colOutlineVariant, 0.30)
                        border.width: 1

                        Behavior on color { ColorAnimation { duration: AppearanceService.anim.fast } }

                        Text {
                            anchors.centerIn: parent
                            text: parent.modelData.label || parent.modelData.text || "Action"
                            color: AppearanceService.colOnSurface
                            font.pixelSize: 10
                            font.weight: Font.DemiBold
                        }

                        MouseArea {
                            id: actBtnArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (typeof NotificationService !== "undefined" && NotificationService.invokeAction) {
                                    NotificationService.invokeAction(root.notifId, parent.modelData.identifier);
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
