# Neon Wallpaper

A lightweight Windows 11 live wallpaper application powered by **MPV** and **PowerShell**. Set MP4 videos as your desktop wallpaper while keeping desktop icons and normal application windows fully accessible.

Designed around the Windows 11 raised-desktop window architecture, inspired by the desktop integration approach used by [Lively Wallpaper](https://github.com/rocksdanister/lively).

## ✨ Features

- **MP4 Live Wallpapers** — Use MP4 videos as your desktop background.
- **MPV Playback Engine** — Hardware-accelerated video playback through MPV.
- **Automatic Looping** — Videos loop continuously.
- **System Tray Controls** — Manage the wallpaper without opening a separate application window.
- **Single Monitor** — Designed to display the wallpaper on the primary monitor.
- **Persistent Configuration** — Remembers the selected wallpaper between launches.
- **Lightweight Interface** — Runs in the background without a conventional application window.

**Available controls:**

- Change wallpaper
- Pause / Resume playback
- View currently playing wallpaper
- Open log file
- Exit Neon Wallpaper

## ⚙️ Requirements

| Component        | Requirement             |
| ---------------- | ----------------------- |
| Operating System | Windows 11              |
| PowerShell       | Windows PowerShell 5.1  |
| Video Engine     | MPV                     |
| Video Format     | MP4                     |
| Architecture     | Windows desktop / Win32 |

### MPV

Neon Wallpaper uses MPV as its external video playback engine.

Install MPV and ensure the executable is available at:

```text
C:\Program Files\MPV Player\mpv.exe
```

Keep the MPV executable alongside its required DLLs and supporting files.

Download: [MPV](https://mpv.io/installation/)

## 🚀 Installation

1. Clone or download this repository.
2. Install MPV at the path specified above.
3. Run `Neon-Wallpaper.ps1` using Windows PowerShell 5.1.
4. Select an MP4 video when prompted.
5. Neon Wallpaper will start playing your video behind the desktop icons.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -File ".\Neon-Wallpaper.ps1"
```

## 🔄 Run Automatically at Startup

Neon Wallpaper can be launched automatically using Windows Task Scheduler without displaying a console window.

1. Open **Task Scheduler**.
2. Select **Create Task**.
3. Under **Triggers**, add an `At log on` trigger.
4. Under **Actions**, select `Start a program`.
5. Set **Program/script** to:

```text
conhost.exe
```

6. Set **Add arguments** to:

```text
--headless powershell.exe -NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File "C:\Path\To\Neon-Wallpaper.ps1"
```
**Don't forget to change the path to the actual location of your powershell script**

7. Save the task.

Neon Wallpaper will launch in the background when you sign in, without an interactive terminal window.

## 🎮 System Tray

Neon Wallpaper provides a system tray interface for controlling playback.

| Action           | Description                             |
| ---------------- | --------------------------------------- |
| Change wallpaper | Select another MP4 video                |
| Pause playback   | Pause the current wallpaper             |
| Resume playback  | Resume the current wallpaper            |
| Open log file    | View application logs                   |
| Exit             | Stop playback and close the application |

Left-click the tray icon to open the menu.

## 📁 Configuration & Logs

Application data is stored in:

```text
%APPDATA%\Neon-Wallpaper\
```

Files:

| File                 | Purpose                            |
| -------------------- | ---------------------------------- |
| `settings.json`      | Stores the selected wallpaper path |
| `Neon-Wallpaper.log` | Application logs                   |
| `mpv.log`            | MPV playback logs                  |

## 🛠️ Technical Implementation

Neon Wallpaper uses a combination of PowerShell, Win32 APIs, Windows Forms, and MPV.

### Desktop Window Integration

The application uses the Windows 11 raised-desktop approach:

- Locates the `Progman` desktop window.
- Detects `SHELLDLL_DefView` and the wallpaper `WorkerW`.
- Creates a layered child window under `Progman`.
- Positions the renderer between the desktop icon view and the wallpaper layer.

This allows the live wallpaper to remain behind desktop icons while normal application windows appear above it.

### Video Playback

MPV handles video decoding and rendering independently of the PowerShell interface.

The application communicates with MPV through its IPC mechanism to control playback, including pause and resume.

Videos are configured to loop indefinitely.

### Application Components

| Component              | Technology     |
| ---------------------- | -------------- |
| Application logic      | PowerShell 5.1 |
| Desktop integration    | Win32 API      |
| Tray interface         | Windows Forms  |
| Video rendering        | MPV            |
| Playback communication | MPV IPC        |
| Configuration          | JSON           |

## 🤝 Contributing

Contributions are welcome!
For major changes, consider opening an issue first to discuss your proposed implementation.

## 📜 License

Neon Wallpaper is open-source software licensed under the [**MIT License**](LICENSE).
