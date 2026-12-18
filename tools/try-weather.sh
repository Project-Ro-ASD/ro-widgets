#!/usr/bin/env bash
# Open-Meteo yardımcı işlevlerini ve fixture ayrıştırmasını konteynerde QML ile dener.
set -uo pipefail

REPO="$(cd "$(dirname "$0")/.." && pwd)"
OUTPUT="$(podman run --rm --timeout 60 -v "$REPO:/r:z" localhost/ro-qmltest:2 sh -c 'QML_XHR_ALLOW_FILE_READ=1 QT_FORCE_STDERR_LOGGING=1 QT_QPA_PLATFORM=offscreen /usr/lib64/qt6/bin/qml /r/tests/weather/TestOpenMeteo.qml' 2>&1)"
STATUS=$?
printf '%s\n' "$OUTPUT"

if [[ "$STATUS" -ne 0 ]]; then
  echo "try-weather: QML testi başarısız (çıkış $STATUS)" >&2
  exit 1
fi

if printf '%s\n' "$OUTPUT" | grep -Eq '(TypeError|ReferenceError|Error)'; then
  echo "try-weather: QML uyarısı/hatası var" >&2
  exit 1
fi

if ! printf '%s\n' "$OUTPUT" | grep -q 'WEATHER OK'; then
  echo "try-weather: başarı işareti yok" >&2
  exit 1
fi

# Aynı özelliğe iki kez değer verme widget'ın hiç yüklenmemesine yol açar ('data' varsayılan özellik, sayılmaz).
LINT="$(podman run --rm --timeout 60 -v "$REPO:/r:z" localhost/ro-qmltest:2 sh -c 'for f in /r/ro-weather/contents/ui/*.qml; do /usr/lib64/qt6/bin/qmllint --max-warnings -1 "$f"; done' 2>&1)"
if printf '%s\n' "$LINT" | grep 'duplicate-property-binding' | grep -v "property 'data'" | grep -q 'Duplicate binding'; then
  printf '%s\n' "$LINT" | grep 'Duplicate binding' | grep -v "property 'data'" >&2
  echo "try-weather: aynı özelliğe iki kez değer veriliyor" >&2
  exit 1
fi

exit 0
