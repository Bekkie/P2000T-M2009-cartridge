# Virtual floppy drive

The Vdrive server, in combination with JWS-WiFi Basic, is a replacement for JWS-Disk System. The low-level disk commands of the JWS are replaced with Vdrive server communication via the M2009 Wi-Fi module. The implementation is sector- and track-based, so JWS does not know the data is sourced from an external image of the drives. The disk images should have the same format as created by `ftp-send-disk` ([FTP client and server](../docs/ftp-client-and-server.md)).

## Vdrive Server

Tagged releases include standalone GUI packages named `P2000vdrive-server-windows.exe`, `P2000vdrive-server-linux`, and `P2000vdrive-server-macos.zip` (containing P2000T_VDrive_Server.app). Python is not required to run them. On Linux, make the downloaded file executable with` chmod +x P2000vdrive-server-linux`. macOS may require approval for an unsigned app in Privacy & Security settings.

![Vdrive server](../img/Vdrive-server-gui.png)

To build the GUI package locally, install PyInstaller, Pillow, zeroconf, and Tkinter, then `run pio run -e p2000vdrive-server` on the target operating system. The outputs are located under` dist/p2000vdrive-server/`.
The Vdrive server GUI allows the user to select up to 4 disk images, browse their contents, and create empty images. The Vdrive server can also be started as a command-line Python program. Install the zeroconf Python package, then specify one to four disk images in drive order. Each image needs its own track and side count, because the file size alone does not always determine the geometry.
text
```
python src/test-server/virtualfloppydrive.py -d drive1.dsk 40 2 -d drive2.dsk 80 1 -H 0.0.0.0 -p 8083
```

Supported geometries are 35, 40, or 80 tracks, one or two sides, and 16 sectors of 256 bytes per track. Each track's sides are stored consecutively. Images must already exist and match their declared size. Use `--readonly` to prevent writes.
Configure a phonebook entry of type `JWS (Vdrive)` with the server address and port, for example `192.168.1.10:8083` or `p2000vdrive.local`. The Pico uses the existing raw TCP connection and can select the entry with port $47 speed dial.

## JWS WiFi bootloader

To run the JWS Wi-Fi system, a minimum of 48 KB of memory is needed, just like the original JWS. There is no need for a Floppy Disk Controller. To boot JWS WiFi, there are 2 options:

### 1) Use JWS WiFi loader

Download the `JWSWifi-loader.bas` file from the M2009 internal pages (option 7) and save it to disk or tape. Restart the P2000T and run the `JWSWifi-loader` program. The loader will now try to detect the M2009 module and download JWS-WiFi from it into the upper memory banks ($E000 and higher). Once successful, all JWS functionality will be available just as it is when loaded from disk.

![JWS-Wifi System](../img/JWS-wifi-system.png)

### 2) Use special Basic NL ROM

To eliminate the need for any physical media, you can also burn `JWSBasic-wifi.bin` onto an [EEPROM Multipack](https://philips-p2000t.nl/cartridges/multirom-classic/index.html). When the special Basic ROM is present, it tries to detect the M2009 on reset. If found, JWS-WiFi is downloaded from it and started. To skip the M2009 check and boot the JWS disk system (or Cassette Basic), hold down any key during the reset/startup sequence.

# Copyright JWS Disk System

JWS Disk System was developed and is owned by Johan Willem Strikkers. This repository contains a full disassembled and modified version of JWS 5.0 NL and is published with Johan's permission.