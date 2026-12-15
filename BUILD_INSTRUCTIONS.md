# Guía de Compilación y Deploy — Oculus Go (Godot 3.2.2)

Esta guía cubre el entorno, la exportación (editor y línea de comandos), el deploy a las gafas, los fallos habituales y cómo capturar pantallas / logs para depurar.

**Versión fija:** Godot **3.2.2.stable** + GLES2 + Custom Build. No usar Godot 4.

Rutas usadas en esta máquina (ajusta si tu usuario/disco difiere):

| Herramienta | Ruta típica |
|---|---|
| Godot 3.2.2 | `F:\Godot 3.2.2\Godot_v3.2.2-stable_win64.exe` |
| JDK 8 | `C:\Program Files\Eclipse Adoptium\jdk-8.0.492.9-hotspot` |
| Android SDK | `C:\Users\gense\AppData\Local\Android\Sdk` |
| adb (SDK) | `C:\Users\gense\AppData\Local\Android\Sdk\platform-tools\adb.exe` |
| APK de salida | `bin\oculusgodotlauncher.apk` |
| Package name | `aaa.oculusgodotlauncher.app` |

---

## 1. Requisitos del sistema

### A. Android SDK y Build-Tools
1. Abre **Android Studio** → **Tools → SDK Manager**.
2. **SDK Platforms:** instala **Android 10.0 (Q)** (API 29).
3. **SDK Tools** (con *Show Package Details*):
   - **Android SDK Build-Tools 29.0.3**
   - **NDK** (p. ej. 23.2.x) si Gradle lo pide
   - **Platform-Tools** (incluye `adb`)

### B. JDK 8 (obligatorio)
Gradle 5.6.4 de Godot 3.2.2 **no funciona** con JDK 9+.

```powershell
winget install --id EclipseAdoptium.Temurin.8.JDK --exact
```

Instalación típica: `C:\Program Files\Eclipse Adoptium\jdk-8.0.492.9-hotspot`

Para export por CLI, fuerza siempre:

```powershell
$env:JAVA_HOME = "C:\Program Files\Eclipse Adoptium\jdk-8.0.492.9-hotspot"
$env:PATH = "$env:JAVA_HOME\bin;$env:PATH"
java -version   # debe decir 1.8.x
```

---

## 2. Configuración en el Editor de Godot

**Editor → Editor Settings → Export → Android:**

| Setting | Valor |
|---|---|
| Android Sdk Path | `C:/Users/gense/AppData/Local/Android/Sdk` |
| Custom Build Sdk Path | *igual que arriba* (obligatorio en 3.2.2) |
| Java Sdk Path | `C:/Program Files/Eclipse Adoptium/jdk-8.0.492.9-hotspot` |
| Adb | `C:/Users/gense/AppData/Local/Android/Sdk/platform-tools/adb.exe` |
| Jarsigner | `.../jdk-8.../bin/jarsigner.exe` |
| Debug Keystore | `C:/Users/gense/.android/debug.keystore` |

También descarga la plantilla de exportación **3.2.2.stable** si Godot la pide la primera vez.

---

## 3. Plantilla Android del proyecto (`android/build/`)

Si es la primera vez o la carpeta está corrupta:

1. Borra `android/build/` (solo esa carpeta).
2. En Godot: **Proyecto → Instalar plantilla de compilación de Android...**
3. Vuelve a copiar/restaurar los plugins Java del repo si hace falta:
   - `android/build/src/com/godot/game/AppManagerPlugin.java`
   - `android/build/src/com/godot/game/VolumeKeyPlugin.java`
   - `android/build/src/com/godot/game/GodotApp.java`
   - etc.
4. Revisa `android/build/AndroidManifest.xml` (plugins, permisos, `vr_only`).

> **No borres** la carpeta `android/` entera a la ligera: ahí viven los plugins custom.

---

## 4. NDK: error "No toolchains found"

NDK 23+ ya no trae GCC. Crea junctions (ajusta la versión de NDK):

```powershell
$ndkPath = "C:\Users\gense\AppData\Local\Android\Sdk\ndk\23.2.8568313\toolchains"
New-Item -ItemType Junction -Path "$ndkPath\arm-linux-androideabi-4.9" -Value "$ndkPath\llvm"
New-Item -ItemType Junction -Path "$ndkPath\aarch64-linux-android-4.9" -Value "$ndkPath\llvm"
New-Item -ItemType Junction -Path "$ndkPath\x86-4.9" -Value "$ndkPath\llvm"
New-Item -ItemType Junction -Path "$ndkPath\x86_64-4.9" -Value "$ndkPath\llvm"
```

En `android/build/build.gradle`, dentro de `packagingOptions`:

```groovy
packagingOptions {
    exclude 'META-INF/LICENSE'
    exclude 'META-INF/NOTICE'
    doNotStrip '**/*.so'
}
```

---

## 5. Parámetros del preset `Android Oculus Go`

En **Proyecto → Exportar…** (o en `export_presets.cfg`):

1. **Use Custom Build** = `true` (imprescindible para los plugins Java).
2. **Plugins** activados (también en el `.cfg`):
   ```
   plugins/AppManagerPlugin=true
   plugins/VolumeKeyPlugin=true
   plugins/OVRMobile=true
   ```
3. **XR Mode** = `Oculus Mobile VR`
4. **Degrees of Freedom** = `3DOF and 6DOF`
5. **Arquitectura** = solo `arm64-v8a`
6. **Keystore debug**: `~/.android/debug.keystore` / `androiddebugkey` / `android`
7. **Export path** = `bin/oculusgodotlauncher.apk`

### Plugins Java en el `AndroidManifest.xml`

Godot 3.2.2 separa los plugins habilitados con **`|` (pipe), no comas**:

```xml
<meta-data
    android:name="plugins"
    android:value="AppManagerPlugin|VolumeKeyPlugin"/>
```

Si usas comas, verás en logcat:

```text
GodotPluginRegistry: Plugin AppManagerPlugin is listed in the dependencies but is not enabled.
```

y `Engine.has_singleton("AppManagerPlugin")` fallará.

Cada plugin también necesita su meta-data `org.godotengine.plugin.v1.<Nombre>`.

---

## 6. Compilar / exportar

### A. Desde el editor
1. Abre el proyecto con **Godot 3.2.2** (no otra versión).
2. **Proyecto → Exportar… → Android Oculus Go → Export Project**.
3. Destino: `bin/oculusgodotlauncher.apk`.

### B. Desde PowerShell (recomendado para iterar)

```powershell
cd F:\Clouds\Github\OculusGo-dot-Launcher

$godot = "F:\Godot 3.2.2\Godot_v3.2.2-stable_win64.exe"
$env:JAVA_HOME = "C:\Program Files\Eclipse Adoptium\jdk-8.0.492.9-hotspot"
$env:PATH = "$env:JAVA_HOME\bin;$env:PATH"

& $godot --path "$PWD" --export-debug "Android Oculus Go" "$PWD\bin\oculusgodotlauncher.apk"
```

Notas:

- El nombre del preset debe coincidir exactamente: `"Android Oculus Go"`.
- Es normal ver avisos tipo `ERROR: initialize: No library set for this platform` (GDNative en PC).
- Tras cambiar **código Java**, hace falta reexportar con Custom Build (no basta con solo redeploy del APK viejo).

---

## 7. Post-proceso obligatorio: `.so` duplicados + firma

En este proyecto el APK exportado suele fallar al firmar por entradas ZIP duplicadas:

```text
jarsigner: unable to sign jar: java.util.zip.ZipException: duplicate entry: lib/arm64-v8a/libgodot_ovrmobile.so
```

Solución: regenerar el APK sin duplicados, firmar con JDK 8 y alinear:

```powershell
$apk = "F:\Clouds\Github\OculusGo-dot-Launcher\bin\oculusgodotlauncher.apk"
$fixed = "F:\Clouds\Github\OculusGo-dot-Launcher\bin\_fixed.apk"
$aligned = "F:\Clouds\Github\OculusGo-dot-Launcher\bin\_aligned.apk"
$jdk8 = "C:\Program Files\Eclipse Adoptium\jdk-8.0.492.9-hotspot"
$jarsigner = "$jdk8\bin\jarsigner.exe"
$zipalign = (Get-ChildItem "$env:LOCALAPPDATA\Android\Sdk\build-tools" -Recurse -Filter "zipalign.exe" |
    Sort-Object FullName -Descending | Select-Object -First 1).FullName
$keystore = "$env:USERPROFILE\.android\debug.keystore"

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
Remove-Item $fixed, $aligned -Force -ErrorAction SilentlyContinue

$src = [System.IO.Compression.ZipFile]::OpenRead($apk)
$dstFs = [System.IO.File]::Open($fixed, [System.IO.FileMode]::Create)
$dst = New-Object System.IO.Compression.ZipArchive($dstFs, [System.IO.Compression.ZipArchiveMode]::Create)
$seen = @{}
foreach ($entry in $src.Entries) {
    if ($seen.ContainsKey($entry.FullName)) { continue }
    $seen[$entry.FullName] = $true
    $newEntry = $dst.CreateEntry($entry.FullName, [System.IO.Compression.CompressionLevel]::Optimal)
    $inStream = $entry.Open(); $outStream = $newEntry.Open()
    $inStream.CopyTo($outStream); $outStream.Dispose(); $inStream.Dispose()
}
$dst.Dispose(); $dstFs.Dispose(); $src.Dispose()

& $jarsigner -sigalg SHA1withRSA -digestalg SHA1 `
    -keystore $keystore -storepass android -keypass android `
    $fixed androiddebugkey

& $zipalign -f 4 $fixed $aligned
Copy-Item $aligned $apk -Force
Remove-Item $fixed, $aligned -Force -ErrorAction SilentlyContinue
```

Sin este paso, `adb install` puede fallar o instalar un APK mal firmado.

---

## 8. Conectar las gafas y desplegar

### A. Preparar el Oculus Go
1. Activa **Developer Mode** (app móvil Oculus / Meta).
2. Conecta USB y acepta la depuración ADB en el visor.
3. Comprueba dispositivo:

```powershell
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
& $adb devices -l
# Debe aparecer algo como: 1KWPH... device product:vr_pacific model:Pacific
```

### B. Instalar y lanzar (manual)

```powershell
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
$apk = "F:\Clouds\Github\OculusGo-dot-Launcher\bin\oculusgodotlauncher.apk"
$pkg = "aaa.oculusgodotlauncher.app"

& $adb shell am force-stop $pkg
& $adb install -r $apk
& $adb shell monkey -p $pkg -c android.intent.category.LAUNCHER 1
```

Alternativa VR:

```powershell
& $adb shell am start -a android.intent.action.MAIN `
  -c com.oculus.intent.category.VR `
  -n aaa.oculusgodotlauncher.app/com.godot.game.GodotApp
```

Si ADB dice *“Activity not started because the current activity is being kept for the user”*, usa `monkey` o `force-stop` antes.

### C. Script del repo
También existe `deploy_to_oculus_go.ps1` (ajusta `$adbPath` si no usas la ruta `J:\Oculus\...`).

---

## 9. Flujo rápido “export → fix → install” (copiar/pegar)

```powershell
cd F:\Clouds\Github\OculusGo-dot-Launcher

$godot = "F:\Godot 3.2.2\Godot_v3.2.2-stable_win64.exe"
$env:JAVA_HOME = "C:\Program Files\Eclipse Adoptium\jdk-8.0.492.9-hotspot"
$env:PATH = "$env:JAVA_HOME\bin;$env:PATH"
$apk = "$PWD\bin\oculusgodotlauncher.apk"
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"

& $godot --path "$PWD" --export-debug "Android Oculus Go" $apk

# (pegar aquí el bloque de dedupe + jarsigner + zipalign de la sección 7)

& $adb shell am force-stop aaa.oculusgodotlauncher.app
& $adb install -r $apk
& $adb shell monkey -p aaa.oculusgodotlauncher.app -c android.intent.category.LAUNCHER 1
```

---

## 10. Capturas de pantalla (depuración visual)

En Oculus Go, `adb shell screencap` suele capturar el framebuffer del sistema (a veces negro / activity 2D). Aun así es útil para UI no-VR o para confirmar que la app está viva. Flujo fiable:

### A. Captura rápida a PNG en el PC

```powershell
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
$out = "F:\Clouds\Github\OculusGo-dot-Launcher\bin\oculus_go_capture.png"

# Captura en el dispositivo y la baja
& $adb shell screencap -p /sdcard/oculus_go_capture.png
& $adb pull /sdcard/oculus_go_capture.png $out
& $adb shell rm /sdcard/oculus_go_capture.png

Write-Host "Guardado en $out"
```

Variante en un solo pipe (PowerShell):

```powershell
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
$out = "F:\Clouds\Github\OculusGo-dot-Launcher\bin\oculus_go_capture.png"
& $adb exec-out screencap -p | Set-Content -Path $out -Encoding Byte
```

> Si el PNG sale negro o corrupto: es limitación habitual del compositor VR del Go. Usa entonces logs (sección 11) o captura desde la app móvil Companion si está disponible.

### B. Buenas prácticas al depurar UI VR
1. Reproduce el bug en el visor.
2. Toma captura + guarda logcat del mismo momento (sección 11).
3. Anota qué pestaña / acción estabas haciendo (Apps, Settings, menú flotante, etc.).
4. Guarda los PNG en `bin/` con nombre claro: `oculus_go_capture_apps.png`, etc.

### C. Grabación corta de pantalla (si el dispositivo lo permite)

```powershell
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
& $adb shell screenrecord --time-limit 10 /sdcard/oculus_go_clip.mp4
& $adb pull /sdcard/oculus_go_clip.mp4 F:\Clouds\Github\OculusGo-dot-Launcher\bin\
```

En muchos Go `screenrecord` no captura la capa VR; si falla, quédate con captura + logcat.

---

## 11. Logs (logcat) para depurar crashes

```powershell
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"
$pkg = "aaa.oculusgodotlauncher.app"

# Limpiar, relanzar y filtrar
& $adb logcat -c
& $adb shell monkey -p $pkg -c android.intent.category.LAUNCHER 1
Start-Sleep -Seconds 12

& $adb logcat -d | Select-String -Pattern `
  "godot|AppManager|GodotPluginRegistry|FATAL|SIGSEGV|AndroidRuntime|AppMgr"
```

Comprobar si la app sigue viva:

```powershell
& $adb shell pidof aaa.oculusgodotlauncher.app
```

Mensajes útiles:

| Log | Significado |
|---|---|
| `Plugin … is listed … but is not enabled` | Separador de plugins mal (usar `\|`) o preset sin `plugins/X=true` |
| `Loaded AppManagerPlugin singleton` | Plugin OK |
| `Scanning N … Returning M apps` | Listado de apps OK |
| `Fatal signal 11 (SIGSEGV)` | Crash nativo (a menudo GL thread) |
| `jarsigner: duplicate entry … .so` | Hay que dedupe+firmar (sección 7) |

---

## 12. Checklist cuando “no arranca” o “no hay apps”

1. `adb devices` muestra `device` (no `unauthorized`).
2. APK firmado **después** del dedupe.
3. `AndroidManifest` plugins con `|` y `export_presets.cfg` con `plugins/...=true`.
4. Custom Build = true y JDK 8 en `JAVA_HOME`.
5. Logcat: ¿se inicializa `AppManagerPlugin`?
6. No llames `OS.execute("pm", …)` desde GDScript en el hilo GL del Go (puede SIGSEGV); usa el plugin Java.

---

## 13. Resumen de archivos clave

| Archivo | Rol |
|---|---|
| `export_presets.cfg` | Preset Android + flags `plugins/*` |
| `android/build/AndroidManifest.xml` | Meta-data de plugins (`\|`) |
| `android/build/src/com/godot/game/*.java` | Plugins nativos |
| `bin/oculusgodotlauncher.apk` | APK a instalar |
| `deploy_to_oculus_go.ps1` | Install + launch helper |
| `project.godot` | GLES2, autoloads, input map |
