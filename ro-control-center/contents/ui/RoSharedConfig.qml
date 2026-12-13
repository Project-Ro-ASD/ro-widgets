/*
    SPDX-FileCopyrightText: 2026 Project Ro-ASD

    SPDX-License-Identifier: GPL-3.0-or-later
*/

// Widget'ların ortak ayarlarını ~/.config/rorc üzerinden okur/yazar (tools/sync-shared-config ile kopyalanır).
import QtQuick
import org.kde.plasma.plasma5support as P5Support

Item {
    id: shared

    // Grubu ve anahtar->tür eşlemesini kullanan widget verir; configuration Plasmoid.configuration'dır.
    property string group
    property var keys: ({})
    property var configuration: null

    // Okunan değerler configuration'a yazılırken valueChanged'in tekrar rorc'a yazmasını engeller.
    property bool _applying: false
    property string _readSource: ""

    function shellQuote(value) {
        return "'" + String(value).replace(/'/g, "'\\''") + "'";
    }

    // Tüm anahtarları tek komutta okur: her satır "anahtar<TAB>değer".
    function readCommand() {
        const parts = [];
        const keyList = Object.keys(shared.keys);
        for (let i = 0; i < keyList.length; ++i) {
            const key = keyList[i];
            parts.push("printf '%s\\t' " + shared.shellQuote(key));
            parts.push("kreadconfig6 --file rorc --group " + shared.shellQuote(shared.group)
                + " --key " + shared.shellQuote(key) + " --default __RO_UNSET__");
        }
        return parts.join("; ");
    }

    function parseList(text) {
        if (text === "") {
            return [];
        }
        const result = [];
        let item = "";
        for (let i = 0; i < text.length; ++i) {
            const ch = text.charAt(i);
            if (ch === "\\" && text.charAt(i + 1) === ",") {
                item += ",";
                ++i;
            } else if (ch === ",") {
                result.push(item);
                item = "";
            } else {
                item += ch;
            }
        }
        result.push(item);
        return result;
    }

    function serializeValue(type, value) {
        if (type === "bool") {
            return value ? "true" : "false";
        }
        if (type === "list") {
            return (value || []).map(function (item) {
                return String(item).replace(/,/g, "\\,");
            }).join(",");
        }
        return value === undefined || value === null ? "" : String(value);
    }

    function convertValue(type, raw) {
        if (type === "bool") {
            return String(raw).toLowerCase() === "true";
        }
        if (type === "int") {
            const number = parseInt(raw, 10);
            return isNaN(number) ? 0 : number;
        }
        if (type === "list") {
            return shared.parseList(String(raw));
        }
        return String(raw);
    }

    function valuesEqual(type, current, next) {
        if (type === "list") {
            const a = current || [];
            const b = next || [];
            if (a.length !== b.length) {
                return false;
            }
            for (let i = 0; i < a.length; ++i) {
                if (String(a[i]) !== String(b[i])) {
                    return false;
                }
            }
            return true;
        }
        if (type === "bool") {
            return Boolean(current) === Boolean(next);
        }
        if (type === "int") {
            return Number(current) === Number(next);
        }
        return String(current === undefined || current === null ? "" : current) === String(next);
    }

    function writeCommand(key) {
        const type = shared.keys[key];
        let command = "kwriteconfig6 --file rorc --group " + shared.shellQuote(shared.group)
            + " --key " + shared.shellQuote(key);
        if (type === "bool") {
            command += " --type bool";
        }
        command += " -- " + shared.shellQuote(shared.serializeValue(type, shared.configuration[key]));
        return command;
    }

    // Birden çok anahtarı tek komutta yazar.
    function writeKeys(keyList) {
        const commands = [];
        for (let i = 0; i < keyList.length; ++i) {
            commands.push(shared.writeCommand(keyList[i]));
        }
        if (commands.length > 0) {
            executable.connectSource(commands.join(" && "));
        }
    }

    function applyRead(stdout) {
        const found = {};
        let foundCount = 0;
        const lines = stdout.split("\n");
        for (let i = 0; i < lines.length; ++i) {
            const tab = lines[i].indexOf("\t");
            if (tab < 0) {
                continue;
            }
            const key = lines[i].substring(0, tab);
            if (!(key in shared.keys)) {
                continue;
            }
            found[key] = lines[i].substring(tab + 1);
            ++foundCount;
        }
        // Komut hiç çalışmadıysa (ör. araç yok) mevcut ayarları ezme.
        if (foundCount === 0) {
            return;
        }

        const unset = [];
        const allKeys = Object.keys(shared.keys);
        shared._applying = true;
        for (let i = 0; i < allKeys.length; ++i) {
            const key = allKeys[i];
            const raw = found[key];
            if (raw === undefined || raw === "__RO_UNSET__") {
                unset.push(key);
                continue;
            }
            const value = shared.convertValue(shared.keys[key], raw);
            if (!shared.valuesEqual(shared.keys[key], shared.configuration[key], value)) {
                shared.configuration[key] = value;
            }
        }
        shared._applying = false;

        // rorc'ta olmayan anahtarlar mevcut kurulumdan taşınır.
        if (unset.length > 0) {
            shared.writeKeys(unset);
        }
    }

    // rorc'taki değer değişince widget ayarına yaz.
    Connections {
        target: shared.configuration
        ignoreUnknownSignals: true
        function onValueChanged(key, value) {
            if (shared._applying || !(key in shared.keys)) {
                return;
            }
            shared.writeKeys([key]);
        }
    }

    // QtCore Settings virgüllü değerleri bozduğu için kreadconfig6/kwriteconfig6 executable motoru kullanılır.
    P5Support.DataSource {
        id: executable
        engine: "executable"
        onNewData: (sourceName, data) => {
            executable.disconnectSource(sourceName);
            if (sourceName === shared._readSource) {
                shared._readSource = "";
                shared.applyRead(String(data["stdout"] || ""));
            }
        }
    }

    Component.onCompleted: {
        shared._readSource = shared.readCommand();
        executable.connectSource(shared._readSource);
    }
}
