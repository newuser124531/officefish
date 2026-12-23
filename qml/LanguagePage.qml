import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: page
    allowedOrientations: Orientation.All
    property string preferenceError

    function choose(code) {
        preferenceError = officeLanguage.select(code) ? "" : "OfficeFish could not save the language setting."
    }

    SilicaListView {
        id: list
        anchors.fill: parent
        model: officeLanguage.choices
        header: Column {
            width: list.width
            PageHeader { title: qsTranslate("OfficeFish", "Language") }
            ToolRow {
                title: qsTranslate("OfficeFish", "Follow system")
                detail: officeLanguage.preference === "" ? "✓" : ""
                onClicked: page.choose("")
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: officeLanguage.restartNeeded || !!page.preferenceError
                color: page.preferenceError ? Theme.errorColor : Theme.secondaryColor
                text: page.preferenceError || qsTranslate("OfficeFish", "Restart OfficeFish to apply")
                wrapMode: Text.WordWrap
            }
        }
        delegate: ToolRow {
            width: list.width
            title: modelData.label
            detail: officeLanguage.preference === modelData.code ? "✓" : ""
            onClicked: page.choose(modelData.code)
        }
        VerticalScrollDecorator {}
    }
}
