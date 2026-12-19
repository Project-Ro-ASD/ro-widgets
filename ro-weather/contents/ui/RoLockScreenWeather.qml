/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Son hava durumunu Ro kilit ekranı için ~/.config/ro-weather-lockscreenrc [Now] grubuna yazar.
// Kilit ekranı QSettings ile okur; QSettings virgülü liste saydığı için değerlerden virgül çıkarılır.
import QtQuick
import org.kde.plasma.plasma5support as P5Support

Item {
    id: writer

    function quote(value) {
        return "'" + String(value === undefined || value === null ? "" : value)
            .replace(/,/g, " ").replace(/'/g, "'\\''") + "'";
    }

    // show false ise yalnız show=false yazılır; kilit ekranı hava durumunu gizler.
    function publish(show, values) {
        const write = (key, value) => "kwriteconfig6 --file ro-weather-lockscreenrc --group Now --key "
            + key + " -- " + writer.quote(value);
        const commands = [write("show", show ? "true" : "false")];
        if (show) {
            for (const key of ["temperature", "icon", "condition", "place", "updated"]) {
                commands.push(write(key, values[key]));
            }
        }
        executable.connectSource(commands.join(" && "));
    }

    P5Support.DataSource {
        id: executable
        engine: "executable"
        onNewData: (sourceName, data) => executable.disconnectSource(sourceName)
    }
}
