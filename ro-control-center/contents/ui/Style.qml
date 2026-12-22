/*
    SPDX-FileCopyrightText: 2026 Hasan OKSUZ

    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQuick
import org.kde.kirigami as Kirigami

// Launcher'ın görsel token'ları: tek kaynak.
// Renkler yalnızca Kirigami.Theme'den türetilir; renk şeması değişince hepsi kendiliğinden güncellenir.
// Kural: hover nötr tondur, vurgu rengi (accent) sadece seçili öğe / klavye odağı / odaklı arama çubuğu içindir.
//
// ÖNEMLİ: Her bileşen kendi örneğini popup'ın görsel ağacı içinde oluşturmalı:
//     Style { id: styleItem }  +  readonly property Style st: styleItem
// Kirigami.Theme renkleri bulunduğu yerden kalıtılır; panel bağlamında (main.qml) oluşturulursa
// panelin renk setini alır ve popup'ta yanlış (ör. simsiyah) görünür.
Item {
    id: root

    visible: false

    function tint(amount) {
        return Kirigami.ColorUtils.linearInterpolation(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor, amount)
    }

    function withAlpha(c, alpha) {
        return Qt.rgba(c.r, c.g, c.b, alpha)
    }

    // WCAG göreli parlaklık ve karşıtlık oranı (1-21)
    function luminance(c) {
        const linear = v => v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
        return 0.2126 * linear(c.r) + 0.7152 * linear(c.g) + 0.0722 * linear(c.b)
    }

    function contrast(a, b) {
        const la = luminance(a)
        const lb = luminance(b)
        return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05)
    }

    // Dolgu üstünde temanın kendi yazı rengi; kullanıcının seçtiği vurguda 4.5:1'in altında kalırsa siyah ya da
    // beyazdan karşıtlığı yüksek olan (ikisinden biri her dolguda en az 4.5:1 verir).
    function readableOn(fill, preferred) {
        if (contrast(fill, preferred) >= 4.5) {
            return preferred
        }
        const black = Qt.rgba(0, 0, 0, 1)
        const white = Qt.rgba(1, 1, 1, 1)
        return contrast(fill, black) >= contrast(fill, white) ? black : white
    }

    //BEGIN Cam yüzeyler: ikinci renk (arduvaz). Gri zeminden bir ton açık, tonu vurguya doğru kaydırılmış;
    // vurgu değişince kartlar da ona uyar (RoTokens.secondary). Hafif saydam: tema şeffafsa KWin bulanıklığı
    // biraz görünür. Gradyan yok.
    function secondary(amount, alpha) {
        return withAlpha(RoTokens.secondary(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor,
                                            Kirigami.Theme.highlightColor, amount), alpha)
    }
    readonly property color glass: secondary(0.045, RoTokens.opacityGlassStrong)        // ana kart
    readonly property color glassRaised: secondary(0.075, RoTokens.opacityGlassStrong)  // arama çubuğu, kapsüller
    readonly property color glassBorder: RoTokens.tinted(withAlpha(Kirigami.Theme.textColor, 0.10), Kirigami.Theme.highlightColor)
    readonly property color glassShadow: withAlpha(Qt.darker(Kirigami.Theme.backgroundColor, 2.5), 0.35)
    //END

    //BEGIN Durumlar (vurgu tonlu hover; glassHover opak kart zemini üstünde griye dönmesin)
    readonly property color hover: withAlpha(Kirigami.Theme.highlightColor, 0.14)
    readonly property color glassHover: withAlpha(Kirigami.ColorUtils.linearInterpolation(
        RoTokens.secondary(Kirigami.Theme.backgroundColor, Kirigami.Theme.textColor,
                           Kirigami.Theme.highlightColor, 0.075),
        Kirigami.Theme.highlightColor, 0.18), RoTokens.opacityGlassStrong)
    readonly property color pressed: withAlpha(Kirigami.Theme.highlightColor, 0.26)
    readonly property color border: withAlpha(Kirigami.Theme.textColor, 0.12)
    readonly property color borderStrong: withAlpha(Kirigami.Theme.textColor, 0.20)
    readonly property color divider: withAlpha(Kirigami.Theme.textColor, 0.10)
    readonly property color textMuted: withAlpha(Kirigami.Theme.textColor, 0.65)
    //END

    //BEGIN Opak yüzeyler (kararma katmanının üstünde okunaklı kalması gerekenler)
    readonly property color surfaceSolid: Kirigami.Theme.backgroundColor
    // Karartma siyah değil: temanın kendi arka planının koyu hali
    readonly property color scrim: withAlpha(Qt.darker(Kirigami.Theme.backgroundColor, 1.9), 0.55)
    //END

    //BEGIN Vurgu
    readonly property color accent: Kirigami.Theme.highlightColor
    readonly property color accentSoft: withAlpha(Kirigami.Theme.highlightColor, 0.22)
    readonly property color accentBorder: withAlpha(Kirigami.Theme.highlightColor, 0.60)
    // Vurgu / tehlike dolgusunun üstündeki yazı. Adı "onAccent" OLMASIN: QML, aynı nesnede "accent" özelliği varken
    // "onAccent"i ona ait işleyici sanıyor, ifade bağlanmıyor ve renk siyah kalıyor (check-widgets.py denetler).
    readonly property color accentText: readableOn(accent, Kirigami.Theme.highlightedTextColor)
    readonly property color danger: Kirigami.Theme.negativeBackgroundColor
    readonly property color dangerText: readableOn(danger, Kirigami.Theme.negativeTextColor)
    //END

    //BEGIN Şekil
    // Popup'ın dış köşesi Plasma stilinden gelir (Ro: radius.popup 18, iç boşluk 12). İç köşeler Ro token'larından
    // (Ro-Theme-Docs 21 · WGT-05): popup'a doğrudan oturan kart 12, kartın içindeki öğe 8.
    readonly property real radiusCard: RoTokens.radiusMd
    readonly property real radiusItem: RoTokens.radiusSm
    readonly property real borderWidth: RoTokens.borderWidth
    //END

    //BEGIN Tipografi (kullanıcının font ayarı/ölçeklemesiyle birlikte büyür)
    // WGT-09: küçük yazı genel yazı tipinin %80'i (varsayılan 10 pt'ta 8 pt, bugünkü görünüm). smallFont ("en küçük
    // okunabilir yazı") genel yazı tipi büyütülünce değişmediği için kutucuk etiketleri 8 pt'ta kalıyordu. Alt sınır smallFont.
    readonly property real fontSmall: Math.max(Kirigami.Theme.smallFont.pointSize, Kirigami.Theme.defaultFont.pointSize * 0.8)
    readonly property real fontNormal: Kirigami.Theme.defaultFont.pointSize
    //END

    //BEGIN Hareket
    readonly property int durationShort: Kirigami.Units.shortDuration
    readonly property int durationLong: Kirigami.Units.longDuration
    //END
}
