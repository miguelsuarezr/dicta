# Dicta

Dictado por voz en cualquier app, para iPhone y Mac. Hablas, y aparece el texto limpio
(sin muletillas, con puntuación y con tus autocorrecciones aplicadas).

- **iPhone:** app + teclado personalizado.
- **Mac:** app en la barra de menú. Mantén presionada una tecla (Fn por defecto), habla y suelta.
- **Motor:** Whisper en Groq para transcribir. La limpieza se hace con Groq (gratis) o con Claude Haiku (opcional).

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
macOS/           App de Mac (barra de menú, atajo, pegado)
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

### 2. Generar y abrir el proyecto

```bash
cd ~/whisper-proyecto && xcodegen generate && open Dicta.xcodeproj
```

### 3. Firma

En Xcode, entra a cada target (**Dicta**, **DictaKeyboard** y **DictaMac**) y abre la pestaña
**Signing & Capabilities**. Ahí:

- En **Team**, elige tu Apple ID. Si no aparece, agrégalo en Xcode › Settings › Accounts.
- Si Xcode dice que el bundle ID ya existe, cambia `com.miguelsuarez` por otro prefijo en
  `project.yml` y también en `Shared/AppConstants.swift` (el App Group). Después vuelve a
  ejecutar `xcodegen generate`.

> Con un Apple ID gratis, las apps instaladas en el iPhone caducan a los 7 días y hay que
> volver a instalarlas. Para renovarla, conecta y desbloquea el iPhone y ejecuta
> `./scripts/renovar-iphone.sh`: compila, firma, instala encima (sin perder ajustes ni historial)
> y dice hasta qué fecha funciona. Si Xcode no permite el *App Group* con la cuenta gratis,
> hace falta la cuenta de desarrollador (99 USD al año).

### 4. iPhone

1. Conecta el iPhone, elígelo arriba en Xcode con el esquema **Dicta** y presiona ▶.
2. En el iPhone ve a Ajustes › General › VPN y gestión de dispositivos y marca tu certificado
   como de confianza.
3. Abre Dicta y pega tu clave de Groq.
4. Ve a Ajustes › General › Teclado › Teclados › Agregar teclado › **Dicta**, y activa
   **Permitir acceso total**.

### 5. Mac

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
- **Pendiente para próximas versiones:**
  - teclado QWERTY completo;
  - borrar manteniendo presionado;
  - modo sin internet (WhisperKit);
  - estilos de limpieza según la app.
