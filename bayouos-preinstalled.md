# BayouOS — What's Preinstalled

BayouOS is a mutable Arch-based Linux with a native Debian layer
(Bedrock), KDE Plasma, and one image that runs on
both a desktop PC and the MSI Claw handheld. Everything below comes
installed out of the box — gaming tools are free only, no
subscriptions.

## Everyday defaults
- **Chromium** — web browser
- **Thunderbird** — email
- **Konsole** — terminal (the only one)
- **1Password** + **1Password CLI** (`op`) — password manager
- **Cider** — music, with the **Free Radio** plugin (internet radio:
  TuneIn + Radio Browser)
- **KolourPaint** — paint / quick image edits
- **NoMachine** — remote desktop
- **Grok Bot** — official desktop app
- **Tailscale** — private networking between your machines

## Desktop (KDE Plasma)
- Dolphin (files), Kate (text editor), Ark (archives),
  Spectacle (screenshots)
- Gwenview (images), Okular (PDFs & documents)
- KDE Connect (phone pairing), Bluedevil (Bluetooth)
- ChromeOS-dark theme, Tela-dark icons, swamp wallpaper
- Sign-in chosen at install: **Password**, **PIN** (4–12 digits for
  login, lock screen and admin prompts; password still works), or
  **Password and PIN** (PIN for login + lock screen, full password for
  sudo/admin). Wrong PINs lock the PIN for 5 min after 5 tries.
  KDE Wallet opens silently at login, never asks for a password
  (in PIN modes its key is held by the machine, not your PIN)
- GParted (disk partitions), Btrfs Assistant (home snapshots)

## Media tools
- **K3b** — CD ripping & burning (GUI)
- **abcde** — CD ripping (terminal), with cdparanoia / flac / lame
- **yt-dlp + ffmpeg** — video downloader (terminal)
- **xtool** — iOS app development (terminal; builds Lumen Voice without a Mac)

## Gaming (all free — no subscriptions)
- **Steam, Lutris, Heroic, Faugus, Bottles**
- **Battle.net** — one-click installer via Lutris
- **Greenlight** — Xbox cloud gaming & console streaming
- **GeForce NOW** — web app in Chromium
- Wine + Winetricks, ProtonUp-Qt, ProtonPlus (Proton-GE manager)
- MangoHud + GOverlay (performance overlay), GameMode
- vkBasalt (graphics sharpening), scx gaming schedulers
- CoreCtrl (AMD GPU control), Gamescope gaming session
- **Waydroid** — Android apps, preinstalled and ready

## App stores
- **Bazaar** and **KDE Discover**, with Flathub ready out of the box
- yay for Arch/AUR packages

## Under the hood
- Arch Linux, linux-zen kernel (linux + linux-lts fallbacks)
- Mutable Btrfs system — normal pacman/apt updates, no read-only root
- Bedrock Linux with a native Debian (sid) layer — apt works too
- Snapper snapshots for your home folder
- Firewall on, PipeWire audio, Secure Boot via sbctl (in progress)
- On the MSI Claw: HHD controller support, plasma-keyboard
  on-screen keyboard with a panel toggle button (tap to show or
  hide — works in games that never ask for a keyboard, like
  PokeMMO), Gamescope as the default session
- Calamares graphical installer, password sign-in at setup
