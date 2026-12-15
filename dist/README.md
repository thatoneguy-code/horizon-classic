# Install on Oculus Go

English first, Spanish below.

---

## English

Installers in this folder + the APK `oculusgodotlauncher.apk`.

### Requirements

1. **Oculus Go** with **Developer Mode** enabled
2. USB cable (or ADB over Wi‑Fi already paired)
3. **adb** on your PATH, or Android SDK Platform-Tools installed  
   https://developer.android.com/tools/releases/platform-tools

### Windows

```powershell
cd dist
.\install_oculus_go.ps1
```

### macOS / Linux

```bash
cd dist
chmod +x install_oculus_go.sh
./install_oculus_go.sh
```

### Actions

| Action | What it does |
|--------|----------------|
| `install` (default) | Install APK and launch |
| `home` | Install + set as Android HOME (boot launcher) |
| `status` | Show device / current HOME |
| `restore-home` | Restore Oculus system Home |

Examples:

```powershell
.\install_oculus_go.ps1 -Action home
.\install_oculus_go.ps1 -Action restore-home
```

```bash
./install_oculus_go.sh home
./install_oculus_go.sh restore-home
REBOOT=1 ./install_oculus_go.sh home
```

### Where is the APK?

The file is **~125 MB**. GitHub **cannot** store it inside the git repo (100 MB limit).

1. **GitHub Release** (recommended): attach `oculusgodotlauncher.apk` as a release asset. The scripts download it automatically if it is missing locally.
2. **Local copy**: place `oculusgodotlauncher.apk` next to these scripts in `dist/`.

If `adb` is missing, the installer stops and tells you how to install Platform-Tools.

See the [main README](../README.md) to build from Godot.

---

## Español

Instaladores en esta carpeta + el APK `oculusgodotlauncher.apk`.

### Requisitos

1. **Oculus Go** con **modo desarrollador** activo
2. Cable USB (o ADB por Wi‑Fi ya emparejado)
3. **adb** en el PATH, o Android SDK Platform-Tools  
   https://developer.android.com/tools/releases/platform-tools

### Windows

```powershell
cd dist
.\install_oculus_go.ps1
```

### macOS / Linux

```bash
cd dist
chmod +x install_oculus_go.sh
./install_oculus_go.sh
```

### Acciones

| Acción | Qué hace |
|--------|----------|
| `install` (por defecto) | Instala el APK y lo abre |
| `home` | Instala + lo deja como HOME (inicio) |
| `status` | Muestra dispositivo / HOME actual |
| `restore-home` | Restaura el Home de Oculus |

### ¿Dónde está el APK?

Pesa **~125 MB**. GitHub **no** permite subirlo dentro del repo (límite 100 MB).

1. **GitHub Release** (recomendado): adjuntá `oculusgodotlauncher.apk` al release. Los scripts lo descargan solos si no está en `dist/`.
2. **Copia local**: poné el APK junto a estos scripts en `dist/`.

Si no tenés `adb`, el instalador se detiene y explica cómo instalar Platform-Tools.

Ver el [README principal](../README.md) para compilar con Godot.
