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
:#fserver "viewdata-server.local:8080"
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

## Host server

`src/test-server/myftpserver.py` is a Python socket server for the P2000T M2009 emulator. It advertises `p2000ftp.local` with mDNS and supports JWS disk images and P2000T cassette directories.

From the repository root:

```powershell
python src/test-server/myftpserver.py -f "C:\path\to\media\*.dsk" -H 192.168.1.100 -p 21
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
| `-p`, `--port` | TCP port, default `21` |
| `-i`, `--images` | Location for disk images to dump in, if empty no dumps will be allowed |
| `-r`, `--readonly` | Prevent file modification |
| `-V`, `--verbose` | Enable verbose logging |
| `-D`, `--debug` | Enable detailed logging |
| `-S`, `--silent` | Suppress normal output |

Allow the selected TCP port through the Windows firewall. If mDNS does not work, use `:#FSERVER"host:port"` on the P2000T.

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
