# P2000T M2009-WiFi Cartridge

[![Build](https://github.com/Bekkie/P2000T-M2009-cartridge/actions/workflows/compile.yml/badge.svg?branch=main)](https://github.com/Bekkie/P2000T-M2009-cartridge/actions/workflows/compile.yml)
[![Latest release](https://img.shields.io/github/v/release/Bekkie/P2000T-M2009-cartridge)](https://github.com/Bekkie/P2000T-M2009-cartridge/releases/latest)
[![License: GPL-3.0](https://img.shields.io/github/license/Bekkie/P2000T-M2009-cartridge)](LICENSE)
[![Install Viditel](https://img.shields.io/badge/ESP32-Install%20in%20browser-blue)](https://bekkie.github.io/P2000T-M2009-cartridge/)
[![Download Pico W firmware](https://img.shields.io/badge/Pico%20W-Download%20UF2-green)](https://github.com/Bekkie/P2000T-M2009-cartridge/releases/latest/download/m2009-emulator.uf2)
[![Download Pico2 W firmware](https://img.shields.io/badge/Pico2%20W-Download%20UF2-green)](https://github.com/Bekkie/P2000T-M2009-cartridge/releases/latest/download/m2009-emulator-pico2.uf2)

Use the old M2009 Auto dial/answer-modem over WiFi

Wi-Fi modem hardware and firmware for the Philips P2000T home computer. This repository contains an M2009 modem cartridge emulator, a serial Viditel modem emulator, and software for connecting the P2000T to network services.

| M2009 Wi-Fi modem cartridge | Viditel modem emulator |
| --- | --- |
| ![M2009 Wi-Fi modem cartridge](img/M2009WifiMOdem.jpeg) | ![Viditel modem enclosure and PCB](img/viditelmodem.jpeg) |
| RP2040/Pico W replacement for the Miniware M2009. | ESP32-based V.24 modem replacement. |

## Start here

- [Hardware designs](docs/hardware.md) - case files, schematic previews and sources, PCB files, and fabrication PDFs.
- [M2009 modem emulator](docs/m2009-modem-emulator.md) - setup, dialing, network services, and P2000T I/O behavior.
- [Viditel modem emulator](docs/viditel-modem-emulator.md) - serial settings, configuration, and supported services.
- [FTP client and server](docs/ftp-client-and-server.md) - using the P2000T FTP client and its server. (works only with M2009-WiFi)
- [Viewdata server](docs/viewdata-server.md) - running and connecting to a local Viewdata host.
- [Firmware build notes](src/README.md) - PlatformIO environments, build commands, and repository layout.
- [Vdrive server](docs/vvirtual-floppy-drive.md) - JWS WiFi - Vdrive server.

## Install firmware

### M2009 Wi-Fi modem (Pico W)

1. Download [`m2009-emulator.uf2`](https://github.com/Bekkie/P2000T-M2009-cartridge/releases/latest/download/m2009-emulator.uf2) from the latest GitHub Release. It is listed under **Assets**. The release workflow creates it as `release_files/m2009-emulator.uf2`.
2. Disconnect the Pico W from the P2000T. Hold **BOOTSEL** while connecting it to your computer by USB.
3. Open the `RPI-RP2` drive that appears and copy `m2009-emulator.uf2` to it. The Pico W reboots automatically when the copy finishes.
4. For first-time Wi-Fi setup, connect to `M2009-Config-Portal` and follow the [M2009 setup instructions](docs/m2009-modem-emulator.md#captive-portal-for-wi-fi-and-phonebook-configuration).

### Viditel modem (ESP32)

1. Open the [Viditel browser installer](https://bekkie.github.io/P2000T-M2009-cartridge/) in desktop Chrome, Edge, or Opera.
2. Connect the ESP32 to your computer by USB, click **Install Firmware**, and select its serial/COM port.
3. Confirm flash erasure if prompted. If it stays on **Connecting**, hold the ESP32 **BOOT** button until writing starts.

The installer erases and writes the firmware from the latest release. After installation, configure Wi-Fi and serial settings through the [Viditel setup instructions](docs/viditel-modem-emulator.md#captive-portal-for-initial-wi-fi-and-phonebook-setup).

For builds from source or USB upload through PlatformIO, see the [firmware build notes](src/README.md).

## What does it bring you?

### Take a trip down memory lane

Open your M2009 Terminal program, dial a number, listen to the modem sounds of the 1980s, and watch your P2000T screen slowly fill with old-school graphics.

![M2009 Terminal menu](img/M2009-menu.png)

## Access the P2000T Software Preservation collection

Clone https://github.com/p2000t/software next to this repository on your PC. From the parent directory, start the [FTP server](docs/ftp-client-and-server.md), then run the FTP client on your P2000T to browse and load the preserved software as if there are on JWS-disks.

- Server command: (Winsows examample should olso work on Linux)
```console
C:\Users\<user>\Documents\GitHub>python p2000t-m2009-cartridge\src\test-server\myftpserver.py --port 8082 --file software\disks\*.dsk --file software\cassettes\

*** P2000T FTP Server ****
[START] Searching for media images in: software\disks\*.dsk
[START] Searching for media images in: software\cassettes\
Starting server with 15 'disks'
mDNS-service registreren...
[SERVER] Server running. Listening on port 8082...
```

Or even better run a docker container with the latest check out of the P2000T preservation project in it.
```bash
docker run -d --name p2000t-ftp --network host --restart unless-stopped \
  ghcr.io/bekkie/p2000t-ftp-server:latest
```

- P2000T commands (you can download the FTP-client from the internal modem menu, option 5)

![M2009 Wi-Fi modem cartridge](img/m2009-ftp-client.png)

