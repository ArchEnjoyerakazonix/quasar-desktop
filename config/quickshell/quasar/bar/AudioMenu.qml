pragma ComponentBehavior: Bound

import QtQuick
import "../services"
import "../widgets"

BarTextButton {
    id: root

    required property string screenName

    title: {
        if (!AudiobookService.isPlaying) {
            return LocaleService.t("audiobook.bar_audio", "Audio");
        }
        const pat = LocaleService.t("audiobook.bar_chapter", "Ch. %1");
        return pat.indexOf("%1") !== -1 ? pat.replace("%1", AudiobookService.currentChapter) : (pat + AudiobookService.currentChapter);
    }
    icon: AudiobookService.isPlaying ? "" : "headphones"
    showVisualizer: AudiobookService.isPlaying
    visualizerActive: AudiobookService.isPlaying
    widgetKey: "menu_audiobook"
    active: AudiobookService.panelOpen

    onClicked: {
        MenuBarService.closeAll();
        root.publishAnchor();
        AudiobookService.togglePanel();
    }

    function publishAnchor(): void {
        if (AudiobookService.panelOpen) return;
        const p = root.mapToItem(null, 0, 0);
        if (p)
            AudiobookService.anchorX = p.x;
    }

    onXChanged: root.publishAnchor()
    onWidthChanged: root.publishAnchor()
    Component.onCompleted: root.publishAnchor()
}
