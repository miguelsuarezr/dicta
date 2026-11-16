#!/bin/zsh
# Vuelve a compilar Dicta, la firma por otros 7 días (cuenta gratuita de Apple) y la instala
# en el iPhone. Se conservan los ajustes, el historial y el teclado.
#
# Uso:   ./scripts/renovar-iphone.sh
#        IPHONE_ID=<identificador> ./scripts/renovar-iphone.sh   (para elegir otro iPhone)
set -euo pipefail

cd "$(dirname "$0")/.."
APP=build.noindex/Build/Products/Debug-iphoneos/Dicta.app
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT

# 1. Buscar el iPhone conectado (cable o misma red Wi-Fi).
if [[ -z "${IPHONE_ID:-}" ]]; then
    echo "→ Buscando tu iPhone…"
    xcrun devicectl list devices --json-output "$TMP/devices.json" >/dev/null 2>&1 || true
    IPHONE_ID=$(python3 -I -c '
import json, sys
try:
    devices = json.load(open(sys.argv[1]))["result"]["devices"]
except Exception:
    sys.exit()
for d in devices:
    hw, conn = d.get("hardwareProperties", {}), d.get("connectionProperties", {})
    if hw.get("platform") == "iOS" and hw.get("reality") == "physical" \
            and conn.get("tunnelState") != "unavailable":
        print(hw.get("udid", "")); break
' "$TMP/devices.json")
fi
if [[ -z "$IPHONE_ID" ]]; then
    echo "✗ No encontré ningún iPhone. Conéctalo con cable (o a la misma Wi-Fi), desbloquéalo y vuelve a intentar."
    exit 1
fi

# 2. Generar el proyecto de Xcode (no está en git) y compilar con una firma nueva.
echo "→ Generando el proyecto…"
xcodegen generate --quiet
echo "→ Compilando y firmando (tarda un par de minutos)…"
if ! xcodebuild -project Dicta.xcodeproj -scheme Dicta \
        -destination "id=$IPHONE_ID" -derivedDataPath build.noindex \
        -allowProvisioningUpdates -quiet build >"$TMP/build.log" 2>&1; then
    grep -E "error:" "$TMP/build.log" | head -20
    echo "✗ La compilación falló. Abre Dicta.xcodeproj en Xcode para ver el error."
    exit 1
fi

# 3. Instalar encima de la versión actual.
echo "→ Instalando en el iPhone…"
if ! xcrun devicectl device install app --device "$IPHONE_ID" "$APP" >"$TMP/install.log" 2>&1; then
    cat "$TMP/install.log"
    echo "✗ No se pudo instalar. Revisa que el iPhone esté desbloqueado y vuelve a intentar."
    exit 1
fi

# 4. Mostrar hasta cuándo funciona.
EXPIRA=$(security cms -D -i "$APP/embedded.mobileprovision" 2>/dev/null | plutil -extract ExpirationDate raw - 2>/dev/null || true)
if [[ -n "$EXPIRA" ]]; then
    FECHA=$(date -j -u -f "%Y-%m-%dT%H:%M:%SZ" "$EXPIRA" "+%d/%m/%Y" 2>/dev/null || echo "$EXPIRA")
    echo "✓ Listo. Dicta funciona en tu iPhone hasta el $FECHA."
else
    echo "✓ Listo. Dicta quedó instalada por otros 7 días."
fi
