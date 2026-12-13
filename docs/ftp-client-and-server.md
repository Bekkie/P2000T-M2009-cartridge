# FTP client and server

The P2000T can use the M2009 modem emulator to load and save `.cas` cassette files and files stored in JWS `.dsk` disk images. The Z80 FTP client runs on the P2000T; `myftpserver.py` provides the matching host-side server.

![M2009 modem cartridge](../img/M2009WifiMOdem.jpeg)

## FTP client

`src/ftpclient/ftp-client.asm` is assembled into `src/ftpclient/ftp-client.cas`. It starts from BASIC, relocates itself into the top of available memory, and communicates with the M2009 hardware through the Z80 SCC and line-control ports. It remains 'persistant' loaded even when onther programs are executed. 

The Basic program (ftp-client) can be downloaded via the internal menu. Use "M2009 Viewdata terminal", dial 001 to connect with the intermal menu. See option 5 to donwload. Save the client on disk or tape first. Restart the P2000T (Viewdata terminal relocates the program when downloading.)

![P2000T connecting to the emulator](../img/M2009-menu.png)

The client supports:

- server discovery and selection;
- disk or cassette directory selection;
- directory listings;
- file loading;
- cassette-file saving;
- help and disconnect commands.
- \* can be used as wildcard (end of line only)

At the P2000T, FTP commands use BASIC command syntax such as:

```basic
:#FDIR
:#FCD"DISKNAME"
:#FZOEK
:#FLOAD"FILE.BAS"
:#FSAVE"FILE.BAS"
:#FBYE
:#FHELP
```

Server selection is handled through the modem phonebook:

```basic
:#FSERVERS
:#FSERVER <nr>
:#FSERVER"host:port"
```
examples:
```
:#fserver "p2000ftp.local"
:#fcd "Spel.dsk"
:#fload "Tetris*
```
![FTP Client](../img/m2009-ftp-client.png)

## FTP senddisk

`src/ftpclient/ftp-senddisk.asm` is assembled into `src/ftpclient/ftp-senddisk.cas`. It runs under JWS-BASIC and
allows the user to send a complete disk image, track by track, through the M2009 hardware to a host server.
The transfer speed is approximately 38 kbps, so a 40-track, double-sided disk takes around 70 seconds to transfer.
Because the disk is sent track by track, any disk type (Zemon, Minitex, JWS, Familiegeheugen, etc.) can be transferred.

Before starting the program, select the number of tracks, drive number, and single- or double-sided mode using Shift+8 (the disk function key) in JWS. Change the number of tracks with the left and right cursor keys, the drive number with keys 1–4, and the number of sides with the S and D keys.

The image is stored on the FTP server selected in the M2009. After startup, this is the first FTP-type server in the phonebook; otherwise, it is the server most recently selected with the FTP client. Start the server with an existing output directory using the `--images` argument. For example, from the repository root:

```powershell
python src/test-server/myftpserver.py -f "C:\path\to\images\*.dsk" --images "C:\path\to\images"
```

If `--images` is omitted or the server is started with `--readonly`, FTP senddisk reports a write-protection error ('Geen stopje in 10'). The output directory must already exist and be writable by the server.

Start FTP senddisk, confirm the selected drive, and enter an image name when prompted. If an image with that name already exists, the program asks whether to overwrite it. The server writes the image after it has received all tracks.

If a disk read error occurs, the program asks whether to continue. Continuing sends a zero-filled track in place of the unreadable data, so the resulting image will not be a complete copy of the original disk. This allows partially damaged disks to be transferred, preserving as much data as possible. 

Newly uploaded images are not immediately accessible through the FTP client; the FTP server must first be restarted. The image filename on the server is automatically given a `.dsk` extension. The stored `.dsk` format is compatible with the format used by the P2000 preservation project.

The Basic program (ftp-senddisk) can be downloaded via the internal menu. Use "M2009 Viewdata terminal", dial 001 to connect with the intermal menu. See option 6 to donwload. Save the client on disk or tape first. Restart the P2000T (Viewdata terminal relocates the program when downloading.)

![FTP Senddisk image](../img/m2009-ftp-senddisk.png)

# FTP Host server

## Python Commandline Server

`src/test-server/myftpserver.py` is a Python socket server for the P2000T M2009 emulator. It advertises `p2000ftp.local` with mDNS and supports JWS disk images and P2000T cassette directories.

From the repository root:

```powershell
python src/test-server/myftpserver.py -f "C:\path\to\media\*.dsk" -H 192.168.1.100 -p 8082
```

Other examples:

```powershell
# Serve every .cas file in a directory tree
python src/test-server/myftpserver.py -f "C:\path\to\cassettes"

# Serve read-only media
python src/test-server/myftpserver.py -f "C:\path\to\media" --readonly

# Serve multiple locations
python src/test-server/myftpserver.py -f "C:\path\to\cassettes" -f "C:\path\to\media\*.dsk"

# Show all available options
python src/test-server/myftpserver.py --help
```

The server options include:

| Option | Purpose |
| --- | --- |
| `-f`, `--file` | Media file, wildcard, or cassette directory to serve |
| `-H`, `--host` | IP address to bind; otherwise the host address is detected |
| `-p`, `--port` | TCP port, default `8082` |
| `-i`, `--images` | Location for disk images to dump in, if empty no dumps will be allowed |
| `-r`, `--readonly` | Prevent file modification |
| `-w`, `---watch` | Watch served media files and refresh the disk list when they change |
| `-m`, `--media-check-interval` |  Interval in seconds to check for media changes, default `10 seconds` |
| `-V`, `--verbose` | Enable verbose logging |
| `-D`, `--debug` | Enable detailed logging |
| `-S`, `--silent` | Suppress normal output |

Allow the selected TCP port through the Windows firewall. To let the P2000T discover the advertised FTP port through DNS-SD, use `:#FSERVER"p2000ftp.local"`. If service discovery is unavailable, specify the port explicitly with `:#FSERVER"host:port"`.

## Standalone GUI FTP server

The repository includes `src/test-server/P2000ftpserver.py`, a graphical interface for configuring and running the FTP server. Standalone builds are published with the project releases for Windows, Linux, and macOS. The release assets are `P2000ftp-server-windows.exe`, `P2000ftp-server-linux`, and `P2000ftp-server-macos.zip` (containing `P2000T_FTP_Server.app`). Download the asset for your operating system, extract it if needed, and run the executable or app directly. Python is not required to run these release builds, and no command-line options are needed.

When building locally with PlatformIO, the Windows and Linux executables are created at `dist/p2000ftp-server/windows/P2000ftp-server.exe` and `dist/p2000ftp-server/linux/P2000ftp-server`, respectively. The macOS release is built separately as an app bundle.

To build the standalone Windows or Linux executable locally, install the build dependencies used by the project and run:

```powershell
pio run -e p2000ftp-server
```

The GUI lets you configure:

- **Media folder:** a folder containing `.dsk` images and/or `.cas` files.
- **Disk dump folder:** an optional, writable destination for disk images sent by FTP senddisk.
- **Host IP and port:** select the network interface and listening port. The default port is `8082`.
- **Read-only mode:** prevent writes to the server.
- **Log level:** choose `INFO`, `VERBOSE`, `DEBUG`, or `SILENT`; the level can also be changed while the server is running.
- **Automatic start:** start the server when the GUI opens.

Click **Start Server** to start serving and **Stop Server** to stop it. The log and status bar show server messages, connection activity, media counts, command counts, and disk-dump progress. Settings are saved when the server starts and when the window closes. Allow the selected TCP port through the host firewall. Use `:#FSERVER"p2000ftp.local"` for DNS-SD port discovery, or specify `:#FSERVER"host:port"` explicitly if discovery is unavailable.

![FTP Senddisk image](../img/FTP-server-gui.png)

## FTP server in Docker container 

Recommended for servers / NAS / Raspberry Pi.
The Docker container automatically downloads the full [p2000t/software](https://github.com/p2000t/software) Software Preservation collection (`disks` and `cassettes`) and refreshes it each time the container is restarted with `docker compose restart`.

**Quick start with `docker run`:**
```bash
# Read-only (default p2000t/software collection):
docker run -d --name p2000t-ftp --network host --restart unless-stopped \
  ghcr.io/bekkie/p2000t-ftp-server:latest

# Include disk dumps (/dumps) and a custom media directory (/custom):
docker run -d --name p2000t-ftp --network host --restart unless-stopped \
  -v ./diskdumps:/dumps \
  -v ./my-media:/custom \
  ghcr.io/bekkie/p2000t-ftp-server:latest
```
* **Without `-v ...:/dumps`:** The server automatically starts in *read-only* mode (`-r`) and informs the P2000T that saving and disk dumps are unavailable.
* **Without `-v ...:/custom`:** Only the default `disks` and `cassettes` from `p2000t/software` are served.


## Media formats

- **Disk images:** JWS-format `.dsk` files with 40 tracks, two sides, and 16 sectors per track by 256 bytes, matching the server's disk-index implementation.
- **Cassette files:** P2000T `.cas` files in preservation/tape format.
- **Cassette saving:** Supported. Saving to a disk image is not implemented.
- **Write protection:** Controlled by the host file permissions and the `--readonly` option.

## Connection protocol

A new TCP connection is used for each FTP command. Commands arrive as text followed by a carriage return. The M2009 emulator strips the `:#` prefix before forwarding the command to the server.

The server uses short response codes before text or binary data:

| Code | Meaning |
| --- | --- |
| `T` | Followed by a P2000T-formatted, nul-terminated text string |
| `S` | Client send a file header and begin sending cassette data |
| `U` | Existing filename found; the client asks the user to confirm overwrite |
| `R` | Server will provide a file header and binary file data |
| `Q` | Client should send a track header and binary track data for all tracks of a disk |
| `A`–`P` | Cartridge/client cassette or protocol error code |

On the P2000T, `:#FSAVE` transfers cassette data through the M2009 connection. The server parses a 2-byte little-endian file size and start address, followed by the file contents.

## Troubleshooting

- If the M2009 cartridge is not detected, verify the P2000T cartridge and I/O ports.
- If no media appears, provide at least one valid `.dsk` file or a directory containing `.cas` files.
- If saving fails, use a cassette directory and verify that write access is enabled.
- Use `-V` or `-D` to diagnose media indexing and socket commands.

### Credits
* De GUI maakt gebruik van het **Bedstead** font (gebaseerd op de Mullard SAA5050 teletext-chip uit de Philips P2000T) van Ben Harris (Public Domain).