import QtQuick 2.6
import Sailfish.Silica 1.0

Dialog {
    id: dialog
    allowedOrientations: Orientation.All
    property string title
    property string firstLabel
    property string secondLabel
    property real initialFirst: 0
    property real initialSecond: 0
    property real minimum: 0
    property real maximum: 1000
    property bool integers: false
    signal applied(real first, real second)

    function number(text) {
        return /^[+-]?(?:[0-9]+(?:[.,][0-9]+)?|[.,][0-9]+)$/.test(text.trim())
            ? Number(text.replace(",", ".")) : NaN
    }

    function valid(value) {
        return isFinite(value) && value >= minimum && value <= maximum && (!integers || Math.floor(value) === value)
    }

    readonly property real firstValue: number(first.text)
    readonly property real secondValue: number(second.text)
    canAccept: !office.busy && valid(firstValue) && (!secondLabel || valid(secondValue))
    onAccepted: applied(firstValue, secondLabel ? secondValue : 0)

    Column {
        width: parent.width
        DialogHeader { title: dialog.title; acceptText: "Apply" }
        TextField {
            id: first
            width: parent.width
            label: dialog.firstLabel
            text: String(Math.round(dialog.initialFirst * 100) / 100)
            inputMethodHints: dialog.integers ? Qt.ImhDigitsOnly : Qt.ImhFormattedNumbersOnly
        }
        TextField {
            id: second
            width: parent.width
            visible: !!dialog.secondLabel
            label: dialog.secondLabel
            text: String(Math.round(dialog.initialSecond * 100) / 100)
            inputMethodHints: dialog.integers ? Qt.ImhDigitsOnly : Qt.ImhFormattedNumbersOnly
        }
    }
}
