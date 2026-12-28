pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.sdk
import "Planner.js" as Planner

ColumnLayout {
    id: agenda
    required property var m
    required property int limit
    readonly property var api: m.plugin
    readonly property var book: m.notebook
    readonly property date selected: book.selected
    readonly property var upcoming: Planner.eventsFor(book.events, book.day)
    readonly property var days: Planner.days(selected.getFullYear(), selected.getMonth())
    readonly property int cell: Math.max(u(19), Math.min(u(30), Math.floor((limit - u(175)) / 6)))
    readonly property var locale: Qt.locale(api.t("languageCode"))
    property string deleting: ""
    property bool invalid: false
    function u(n) { return Math.round(api.s(n)); }
    function offset(delta) {
        book.selected = new Date(selected.getFullYear(), selected.getMonth() + delta, 1, 12);
    }
    function create() {
        invalid = !book.addEvent(when.text.trim(), title.text.trim());
        if (!invalid) { when.clear(); title.clear(); }
    }
    onSelectedChanged: { invalid = false; deleting = ""; when.clear(); title.clear(); }
    spacing: u(7)
    RowLayout {
        Layout.fillWidth: true
        IconAction {
            id: prevMonth
            plugin: agenda.api
            label: agenda.api.t("previousMonth")
            icon: "󰅁"
            size: agenda.u(28)
            onClicked: agenda.offset(-1)
        }
        PluginText {
            Layout.fillWidth: true
            text: agenda.locale.standaloneMonthName(agenda.selected.getMonth()) + " " + agenda.selected.getFullYear()
            font.weight: Font.DemiBold
            font.capitalization: Font.Capitalize
            color: agenda.m.foreground
            horizontalAlignment: Text.AlignHCenter
        }
        IconAction {
            id: nextMonth
            plugin: agenda.api
            label: agenda.api.t("nextMonth")
            icon: "󰅂"
            size: agenda.u(28)
            onClicked: agenda.offset(1)
        }
        PluginButton {
            id: today
            text: agenda.api.t("today")
            implicitHeight: agenda.u(28)
            accentColor: agenda.api.theme.surface0
            textColor: agenda.api.theme.text
            onClicked: agenda.book.selected = new Date()
        }
    }
    GridLayout {
        Layout.fillWidth: true
        opacity: monthShift.alpha
        transform: PageSlide {
            id: monthShift
            position: agenda.selected.getFullYear() * 12 + agenda.selected.getMonth()
            ms: agenda.m.motionMs
            distance: agenda.u(22)
        }
        columns: 7
        rowSpacing: 0
        columnSpacing: 0
        Repeater {
            model: 7
            PluginText {
                required property int index
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                horizontalAlignment: Text.AlignHCenter
                font.pixelSize: agenda.u(11)
                color: agenda.m.secondary
                text: agenda.locale.standaloneDayName((index + 1) % 7, Locale.ShortFormat)
            }
        }
        Repeater {
            model: agenda.days
            AbstractButton {
                id: dayButton
                required property var modelData
                readonly property bool selected: modelData.key === agenda.book.day
                readonly property bool hasEvents: agenda.book.events.some(event => event.day === modelData.key)
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.preferredHeight: agenda.cell
                padding: 0
                hoverEnabled: true
                Accessible.name: modelData.key
                Accessible.selected: selected
                background: Rectangle {
                    radius: height / 2
                    color: dayButton.selected ? agenda.m.accent : dayButton.hovered ? agenda.api.theme.surface0 : "transparent"
                    Behavior on color {
                        ColorAnimation { duration: Math.round(agenda.m.motionMs * 0.46) }
                    }
                    Rectangle {
                        visible: dayButton.hasEvents
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: agenda.u(1)
                        width: agenda.u(4)
                        height: width
                        radius: width / 2
                        color: dayButton.selected ? agenda.api.theme.crust : agenda.m.tint
                    }
                }
                contentItem: PluginText {
                    text: dayButton.modelData.number
                    opacity: dayButton.modelData.inside ? 1 : 0.42
                    verticalAlignment: Text.AlignVCenter
                    horizontalAlignment: Text.AlignHCenter
                    color: dayButton.selected ? agenda.api.theme.crust : dayButton.hovered ? agenda.api.theme.text : agenda.m.foreground
                    font.pixelSize: agenda.u(12)
                    font.weight: dayButton.selected ? Font.Bold : Font.Normal
                }
                onClicked: agenda.book.selected = modelData.date
                HoverHandler { cursorShape: Qt.PointingHandCursor }
            }
        }
    }
    PluginText {
        text: agenda.invalid ? agenda.api.t("timeHint") :
            agenda.locale.toString(agenda.selected, "d MMMM") + " · " +
            (agenda.upcoming.length ? agenda.api.t("events") + " " + agenda.upcoming.length : agenda.api.t("freeDay"))
        font.pixelSize: agenda.u(12)
        color: agenda.invalid ? agenda.api.theme.red : agenda.m.secondary
    }
    ListView {
        id: eventList
        Layout.fillWidth: true
        visible: count > 0
        implicitHeight: Math.min(agenda.limit < agenda.u(400) ? 1 : 3, count) * agenda.u(33)
        model: agenda.upcoming
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        delegate: RowLayout {
            id: eventRow
            required property var modelData
            width: eventList.width - agenda.u(8)
            height: agenda.u(33)
            PluginText {
                text: eventRow.modelData.time || "—"
                font.pixelSize: agenda.u(12)
                color: agenda.m.tint
            }
            PluginText {
                Layout.fillWidth: true
                text: eventRow.modelData.title
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: agenda.m.foreground
            }
            IconAction {
                id: removeEvent
                property bool confirming: agenda.deleting === eventRow.modelData.id
                plugin: agenda.api
                size: agenda.u(25)
                icon: confirming ? "󰄬" : "󰅖"
                label: agenda.api.t(confirming ? "deleteYes" : "delete")
                textColor: confirming ? agenda.api.theme.red : agenda.api.theme.text
                onClicked: {
                    if (confirming) agenda.book.removeEvent(eventRow.modelData.id);
                    else { agenda.deleting = eventRow.modelData.id; confirmTimer.restart(); }
                }
            }
        }
    }
    Timer { id: confirmTimer; interval: 3000; onTriggered: agenda.deleting = "" }
    component Field: TextField {
        implicitHeight: agenda.u(34)
        leftPadding: agenda.u(10)
        rightPadding: leftPadding
        color: agenda.api.theme.text
        placeholderTextColor: agenda.api.theme.subtext0
        selectionColor: agenda.m.accent
        selectedTextColor: agenda.api.theme.crust
        font.family: agenda.api.theme.fontFamily
        font.pixelSize: agenda.u(12)
        selectByMouse: true
        background: Rectangle { radius: agenda.u(12); color: agenda.api.theme.surface0 }
        onAccepted: agenda.create()
        onTextEdited: agenda.invalid = false
    }
    RowLayout {
        Layout.fillWidth: true
        Field {
            id: when
            Layout.preferredWidth: agenda.u(70)
            maximumLength: 5
            placeholderText: "12:00"
            Component.onCompleted: text = agenda.book.eventTime
            onTextChanged: if (activeFocus) agenda.book.eventTime = text
        }
        Field {
            id: title
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            placeholderText: agenda.api.t("newEvent")
            maximumLength: 200
            Component.onCompleted: text = agenda.book.eventDraft
            onTextChanged: if (activeFocus) agenda.book.eventDraft = text
        }
        IconAction {
            id: addEvent
            plugin: agenda.api
            label: agenda.api.t("newEvent")
            enabled: !!title.text.trim()
            icon: "󰐕"
            primary: true
            onClicked: agenda.create()
        }
    }
}
