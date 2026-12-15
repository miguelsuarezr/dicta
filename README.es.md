# Dicta

[English](README.md)

Dictado por voz en cualquier app, para iPhone y Mac. Hablas, y aparece el texto limpio
(sin muletillas, con puntuación y con tus autocorrecciones aplicadas).

- **iPhone:** app + teclado personalizado.
- **Mac:** app en la barra de menú. Mantén presionada una tecla (Fn por defecto), habla y suelta.
- **Motor:** Whisper en Groq para transcribir. La limpieza se hace con Groq (gratis) o con Claude Haiku (opcional).

<!-- TODO: agregar capturas o un GIF aquí, p. ej. docs/demo.gif -->
<p align="center">
  <img src="docs/demo.gif" alt="Demo de Dicta" width="320">
</p>

## Cómo funciona en iPhone

Los teclados de iOS **no pueden usar el micrófono**, así que el trabajo se divide en dos:

1. En el teclado Dicta tocas 🎤. La primera vez se abre la app Dicta y se activa una
   *sesión de micrófono* (verás el punto naranja).
2. Vuelves a tu app con **◀** (arriba a la izquierda).
3. Mientras la sesión siga activa, tocas 🎤 en el teclado, hablas y tocas ⏹. La app
   transcribe en segundo plano y el teclado escribe el texto donde está el cursor.
4. La sesión se cierra sola tras 10 minutos sin dictar. Puedes cambiar el tiempo en la app.

## Estructura

```
Shared/          Código común: audio, Groq, Claude, ajustes, estado compartido
iOS/App/         App de iPhone (sesión de micrófono, ajustes, prueba)
iOS/Keyboard/    Extensión de teclado
iOS/Common/      Interfaz común de la app de iPhone y el teclado
macOS/           App de Mac (barra de menú, atajo, pegado)
Config/          Ajustes de firma (xcconfig)
scripts/         Scripts de ayuda
project.yml      Definición del proyecto (XcodeGen)
```

## Puesta en marcha

### 1. Herramientas (solo una vez)

```bash
sudo xcodebuild -license accept
```

```bash
brew install xcodegen
```

### 2. Clonar el repo

```bash
git clone https://github.com/miguelsuarezr/dicta.git && cd dicta
```

### 3. Firma: tu Team y tu prefijo de bundle ID

El repo no trae el equipo de firma de nadie. Cada persona usa el suyo.

**Team.** Copia el archivo de ejemplo y pon ahí tu Team ID. Git ignora este archivo:

```bash
cp Config/Signing.local.example.xcconfig Config/Signing.local.xcconfig
```

Tu Team ID está en Xcode › Settings › Accounts (elige tu Apple ID; sirve también con una
cuenta gratis) o en https://developer.apple.com/account › Membership.

**Prefijo del bundle ID.** Los bundle ID no se pueden repetir, así que cambia `com.miguelsuarez`
por un prefijo tuyo (por ejemplo `com.tunombre`) en:

- `project.yml`: `bundleIdPrefix`, cada `PRODUCT_BUNDLE_IDENTIFIER`, `CFBundleURLName` y las dos
  entradas de `com.apple.security.application-groups`;
- `Shared/AppConstants.swift`: `appGroup` y `keychainService`.

El App Group tiene que coincidir en los dos archivos, o el teclado y la app no podrán
comunicarse.

### 4. Generar y abrir el proyecto

```bash
xcodegen generate && open Dicta.xcodeproj
```

`Dicta.xcodeproj` se genera y no está en git: edita `project.yml` y vuelve a ejecutar
`xcodegen generate`.

> Con un Apple ID gratis, las apps instaladas en el iPhone caducan a los 7 días y hay que
> volver a instalarlas. Para renovarla, conecta y desbloquea el iPhone y ejecuta
> `./scripts/renovar-iphone.sh`: compila, firma, instala encima (sin perder ajustes ni historial)
> y dice hasta qué fecha funciona. Si Xcode no permite el *App Group* con la cuenta gratis,
> hace falta la cuenta de desarrollador (99 USD al año).

### 5. iPhone

1. Conecta el iPhone, elígelo arriba en Xcode con el esquema **Dicta** y presiona ▶.
2. En el iPhone ve a Ajustes › General › VPN y gestión de dispositivos y marca tu certificado
   como de confianza.
3. Abre Dicta y pega tu clave de Groq.
4. Ve a Ajustes › General › Teclado › Teclados › Agregar teclado › **Dicta**, y activa
   **Permitir acceso total**.

### 6. Mac

1. Elige el esquema **DictaMac** y presiona ▶. Aparece un 🎤 en la barra de menú.
2. Concede los permisos de **Micrófono** y **Accesibilidad**. Después de conceder
   Accesibilidad, cierra y vuelve a abrir Dicta.
3. En 🎤 › Ajustes…, pega tu clave de Groq.
4. Si usas Fn/🌐: ve a Ajustes del Sistema › Teclado y en «Al presionar la tecla 🌐»
   elige «No hacer nada».

## Claves de API

| Servicio | Para qué | Dónde se consigue |
|---|---|---|
| Groq (obligatoria) | Transcripción y limpieza gratis | https://console.groq.com/keys |
| Anthropic (opcional) | Limpieza con Claude Haiku | https://platform.claude.com (los créditos van aparte de la suscripción de Claude) |

Las claves se guardan en el Llavero del dispositivo. Nunca quedan en el código.

## Notas

- **Modelo de limpieza en Groq:** por defecto es `llama-3.3-70b-versatile`. Si Groq lo retira,
  cambia el nombre en Ajustes por otro de https://console.groq.com/docs/models.
- **Si la limpieza falla,** se pega el texto literal para que no pierdas el dictado.
- **No es para la App Store:** el teclado usa APIs privadas de iOS para devolverte a la app
  en la que escribías. Dicta está pensada para compilarse e instalarse desde Xcode.
- **Pendiente para próximas versiones:**
  - teclado QWERTY completo;
  - borrar manteniendo presionado;
  - modo sin internet (WhisperKit);
  - estilos de limpieza según la app.

## Licencia

[MIT](LICENSE) © Miguel Suarez
