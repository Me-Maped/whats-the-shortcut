// SPDX-FileCopyrightText: 2026 Mirilindo
// SPDX-License-Identifier: GPL-3.0-or-later

import QtQuick
import org.kde.plasma.configuration

ConfigModel {
    ConfigCategory {
        name: i18n("Cheat Sheets")
        icon: "document-edit"
        source: "config/ConfigCheatsheets.qml"
    }
}
