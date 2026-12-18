// SPDX-FileCopyrightText: 2026 Mirilindo
// SPDX-License-Identifier: GPL-3.0-or-later

// Widget configuration page: edit the cheat sheet JSON. Empty means the built-in
// micro/nvim lists; the text is stored as-is and main.qml falls back to the built-ins
// (showing a warning) if it is not valid.
import QtQuick
import QtQuick.Controls as QQC2
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM
import "../chinese.js" as Chinese
import "../cheatsheets.js" as Cheatsheets

KCM.SimpleKCM {
    id: root

    property string cfg_cheatsheets: ""
    readonly property bool chinese: Chinese.simplified(Qt.uiLanguage || Qt.locale().name)
    property bool syncing: false
    property string validationError: ""

    function validate() {
        validationError = Cheatsheets.parse(editor.text, chinese).error
    }

    function loadText() {
        const custom = (cfg_cheatsheets || "").trim()
        syncing = true
        editor.text = custom !== "" ? cfg_cheatsheets : Cheatsheets.defaultConfigText(chinese)
        syncing = false
        validate()
    }

    Component.onCompleted: loadText()

    Kirigami.FormLayout {
        QQC2.ScrollView {
            id: scroll
            Layout.fillWidth: true
            Layout.preferredWidth: Kirigami.Units.gridUnit * 42
            Layout.preferredHeight: Kirigami.Units.gridUnit * 24

            QQC2.TextArea {
                id: editor
                width: scroll.availableWidth
                wrapMode: TextEdit.Wrap
                selectByMouse: true
                font.family: "monospace"
                padding: Kirigami.Units.smallSpacing
                onTextChanged: {
                    if (root.syncing) return
                    root.cfg_cheatsheets = editor.text
                    root.validate()
                }
            }
        }

        QQC2.Label {
            visible: root.validationError !== ""
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 42
            wrapMode: Text.Wrap
            color: Kirigami.Theme.negativeTextColor
            text: i18n("Invalid configuration: %1", root.validationError)
        }

        QQC2.Label {
            Layout.fillWidth: true
            Layout.maximumWidth: Kirigami.Units.gridUnit * 42
            wrapMode: Text.Wrap
            opacity: 0.8
            text: i18n("JSON groups: each needs \"app\", \"group\" and \"entries\"; each entry needs \"name\" and \"keys\". Keys use + between modifiers and \", \" between successive keys. Leave empty or restore the built-in sheets to use the default micro and nvim lists. Changes are saved with the widget settings.")
        }

        QQC2.Button {
            text: i18n("Restore Built-in Cheat Sheets")
            icon.name: "edit-reset"
            onClicked: {
                root.syncing = true
                root.cfg_cheatsheets = ""
                editor.text = Cheatsheets.defaultConfigText(root.chinese)
                root.syncing = false
                root.validate()
            }
        }
    }
}
