'''Virtual floppy server for the M2009 emulator.'''

import argparse
import errno
import ipaddress
import logging
import os
import socket
import sys
import textwrap
import threading
import time
from dataclasses import dataclass

from zeroconf import ServiceInfo, Zeroconf

_VERSION_ = "0.3"
_COPYRIGHT_ = "(c) Bart Eversdijk '2026. All rights reserved."

logger = logging.getLogger('p2000tvdrives')
VERBOSE_LEVELV_NUM = 15
logging.addLevelName(VERBOSE_LEVELV_NUM, "VERBOSE")

def verbose(self, message, *args, **kwargs):
    if self.isEnabledFor(VERBOSE_LEVELV_NUM):
        self._log(VERBOSE_LEVELV_NUM, message, args, kwargs)

logging.Logger.verbose = verbose
zeroconf = Zeroconf()

SECTORSIZE = 256
BLOCKS_PER_TRACK = 16
TRACKSIZE = BLOCKS_PER_TRACK * SECTORSIZE


@dataclass
class DiskEntry:
    fullname: str
    writeprotected: bool = False
    tracks: int = 0
    sides: int = 0

    def sector_offset(self, track, side, sector):
        if not (0 <= track < self.tracks and 0 <= side < self.sides
                and 1 <= sector <= BLOCKS_PER_TRACK):
            raise ValueError("[ERROR] Sector address outside disk geometry")
            
        return ((track * self.sides + side) * BLOCKS_PER_TRACK + sector - 1) * SECTORSIZE

    def read_sector(self, track, side, sector):
        offset = self.sector_offset(track, side, sector)
        with open(self.fullname, 'rb') as image:
            image.seek(offset)
            data = image.read(SECTORSIZE)
        if len(data) != SECTORSIZE:
            raise OSError("[ERROR] Disk image is shorter than its geometry")
        return data

    def write_sector(self, track, side, sector, data):
        if self.writeprotected:
            raise PermissionError("[ERROR] Disk is write-protected")
        
        if len(data) != SECTORSIZE:
            raise ValueError("[ERROR] A sector must contain exactly 256 bytes")
        
        offset = self.sector_offset(track, side, sector)
        with open(self.fullname, 'r+b') as image:
            image.seek(0, os.SEEK_END)
            if image.tell() < offset + SECTORSIZE:
                raise OSError("[ERROR] Disk image is shorter than its geometry")
            image.seek(offset)
            image.write(data)

    def create(self):
        if os.path.exists(self.fullname):
            raise ValueError(f"[ERROR] Disk image already exists: {self.fullname}")

        size = self.tracks * self.sides * TRACKSIZE
        with open(self.fullname, 'xb') as image:
            image.truncate(size)

        logger.info("[VDRIVE] Created disk image: %s (%d tracks, %d sides)",
                    self.fullname, self.tracks, self.sides)
        

@dataclass
class ClientSession:
    socket: socket.socket
    connected: bool = True


def extractDiskIndexItem(entry):
    '''
    Extract the index of the disk image
    this is listed on track 1 side 0 and track 1 side 1
    0  1  2  3  4  5  6  7  8  9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31
    46 72 61 78 78 6F 6E 20 2B 20 73 63 6F 72 65 73 42 41 53 42 B9 5F 47 65 00 21 00 80 00 01 02 00
    F   r  a  x  x  o  n     +     s  c  o  r  e  s  B  A  S  B  ¹  _  G  e  � !  �  € �   � 
    Each entry is 16 bytes long and contains the following information:
        Name (16 bytes),
        Extention (3 bytes) 
        Type (1 byte)
        size (2 bytes) [5FB9h]
        Start addres (2 bytes)  [6547h]
        Side (1 byte) 
        Start block (2 bytes) [0021h]
        Last block (2 bytes) [0080h]  
        3 unknown bytes

        All sectors are numbered starting from 1, (1 = track 0, sector 0), called block.
        The first block containing actual file data starts with number 33 (which corresponds to side 0, track 2, sector 0).
        (608 blocks of 256 bytes per side = 307200 bytes of file data + 32 blocks * 256 bytes for the index/system code)
    '''
    size=entry[20] + (entry[21] << 8)
    item = ( 
           f"{entry[0:16].decode('ascii', errors='replace'):<16} "   # name   
           f"{entry[16:19].decode('ascii', errors='replace'):<3} "   # Ext 
           f"{entry[19:20].decode('ascii', errors='replace'):<1} "   # Type
           f"{size // 256 + (1 if size % 256 > 0 else 0):3d} "       # Blocks (sectors)
           f"{size:6d}"                                              # Size
    )
    return item
    

class MountedDisks:
    def __init__(self, disks):
        if len(disks) > 4:
            raise ValueError("[ERROR] At most four disk images can be mounted.")
        self._disks = list(disks) + [None] * (4 - len(disks))
        self._lock = threading.Lock()

    def __len__(self):
        return len(self._disks)

    def __getitem__(self, index):
        with self._lock:
            return self._disks[index]

    def replace(self, index, disk):
        with self._lock:
            self._disks[index] = disk

    def list_contents(self, index):
        with self._lock:
            if index > 4 or index < 0:
                raise ValueError("[ERROR] Disk index must be between 0 and 3.")

            if self._disks[index] is None:
                return ["-Geen disk aanwezig-"]

            items = []
            items.append(" Kant A")
            for sector in range(9,16):
                data = self._disks[index].read_sector(track=1, side=0, sector=sector)
                for i in range(0, len(data), 32):
                    entry = data[i:i+32]
                    if entry[0] == 0:
                        continue
                    items.append(extractDiskIndexItem(entry))
            if self._disks[index].sides == 2:
                items.append(" Kant B")
                for sector in range(1,8):
                    data = self._disks[index].read_sector(track=1, side=1, sector=sector)
                    for i in range(0, len(data), 32):
                        entry = data[i:i+32]
                        if entry[0] == 0:
                            continue
                        items.append(extractDiskIndexItem(entry))
            return items

running = True


def is_disk_writable(filename):
    if not os.access(filename, os.W_OK):
        return False
    try:
        with open(filename, 'r+b'):
            return True
    except OSError:
        return False


def create_disk_image(createimage_args):
    disk, track_count, sides = createimage_args[:3]
    sides = sides.upper() if isinstance(sides, str) else sides
    try:
        tracks = int(track_count)
    except ValueError as error:
        raise ValueError("[ERROR] Tracks and sides must be integers.") from error
    if tracks not in (35, 40, 80) or sides not in ('SS', 'DS', '1', '2'):
        raise ValueError("[ERROR] Disk geometry must be 35, 40 or 80 tracks and 1 or 2 (DS/SS) sides.")

    side_count = 1 if sides in ('SS', '1') else 2
    disk_entry = DiskEntry(
        fullname=disk,
        writeprotected=False,
        tracks=tracks,
        sides=side_count,
    )
    disk_entry.create()
   

def open_disk_images(args):
    if not args.disks:
        raise ValueError("[ERROR] No disk image(s) specified.")
    if len(args.disks) > 4:
        raise ValueError("[ERROR] At most four disk images can be mounted.")

    disks = []
    count = 1
    for disk_args in args.disks:
        if disk_args is None:
            disks.append(None)
            count += 1
            continue
        if len(disk_args) not in (3, 4):
            raise ValueError("[ERROR] --disk requires IMAGE TRACKS SIDES and optionally RO or RW.")

        disk, track_count, sides = disk_args[:3]
        mode = disk_args[3].upper() if len(disk_args) == 4 else "RW"
        if mode not in ("RO", "RW"):
            raise ValueError("[ERROR] Disk mode must be RO or RW.")
        try:
            tracks = int(track_count)
        except ValueError as error:
            raise ValueError("[ERROR] Tracks and sides must be integers.") from error
        sides = sides.upper() if isinstance(sides, str) else sides
        if tracks not in (35, 40, 80) or sides not in ('SS', 'DS', '1', '2'):
            raise ValueError("[ERROR] Disk geometry must be 35, 40 or 80 tracks and 1 or 2 (DS/SS) sides.")
        side_count = 1 if sides in ('SS', '1') else 2
        if not os.path.isfile(disk):
            raise ValueError(f"[ERROR] Disk image not found: {disk}")
        if os.path.getsize(disk) != tracks * side_count * TRACKSIZE:
            raise ValueError(f"[ERROR] Disk image size does not match geometry: {disk}")
        logger.info(f"[VDRIVE] Image: {'SS' if side_count == 1 else 'DS'} {tracks}Tr drive {count}")
        logger.info(f"[VDRIVE] \"{disk}\"")
        disks.append(DiskEntry(
            fullname=disk,
            writeprotected=not is_disk_writable(disk) or args.readonly or mode == "RO",
            tracks=tracks,
            sides=side_count,
        ))
        count += 1
    return disks


def receive_exact(session, length, idle_timeout=30.0):
    if length < 0:
        raise ValueError("[ERROR] Receive length cannot be negative")
    if length == 0:
        return b""

    data = bytearray()
    deadline = time.monotonic() + idle_timeout

    while len(data) < length and running and session.connected:
        try:
            chunk = session.socket.recv(length - len(data))
        except socket.timeout:
            if time.monotonic() >= deadline:
                raise ConnectionError(
                    f"[ERROR] Timed out after {idle_timeout:.1f}s receiving {length} bytes "
                    f"({len(data)} received)"
                )
            continue

        if not chunk:
            raise ConnectionError("[ERROR] Client disconnected")

        data.extend(chunk)
        logger.verbose("[VDRIVE] Received %d/%d bytes", len(data), length)
        deadline = time.monotonic() + idle_timeout

    if len(data) != length:
        raise ConnectionError("Session ended")
    return bytes(data)

def convert_drive_number(drive_number):
    drive_table = {1: 0, 2: 1, 3: 2, 0: 3}
    if drive_number & 0x03 not in (1, 2, 3, 0):
      return -1
    return drive_table[drive_number & 0x03]
        

# byte Functie-opdracht.
# 0   42 = lezen van schijf
#     45 = schrijven naar schijf
# 1   Nummer van de Disk Drive
# 2   Spoornummer
# 3   Schijfkant
# 4   Sectornummer (O...&HOF)
RDCMD  = 0x42
RD2CMD = 0x46
WRCMD  = 0x45

def handle_virtual_drive_client(client_socket, disks, session, client_ip, sessions_by_ip, sessions_lock,
                                activity_callback=None):
    try:
        logger.info("[VDRIVE] New Connection: %s", client_ip)
        client_socket.settimeout(1.0)
        while running and session.connected:
            fdc_command = receive_exact(session, 5) 
            logger.verbose("[VDRIVE] Received fdc_command: %s", fdc_command.hex(" ").upper())
            command = fdc_command[0]
            if command not in (RDCMD, RD2CMD, WRCMD):
                logger.info("[VDRIVE] Unsupported command: 0x%02X", command)
                client_socket.sendall(b'\x01')      # Return error for unsupported command
                continue

            drive_number = convert_drive_number(fdc_command[1])
            track = fdc_command[2] - 1
            sector = fdc_command[4]
            side = fdc_command[3]

            if drive_number < 0 or drive_number >= len(disks):
                logger.info("[VDRIVE] Unsupported disk: %02X (0x%02X)", drive_number, fdc_command[1])
                client_socket.sendall(b'\x02')     # Invalid drive number
                continue
            disk = disks[drive_number]
            if disk is None:
                logger.info("[VDRIVE] No disk in drive %d", drive_number + 1)
                client_socket.sendall(b'\x02')
                continue

            try:
                if activity_callback is not None:
                    activity_callback(drive_number, command == WRCMD, track, side)
                if command == WRCMD:
                    logger.info("[WRITE] drive %d, track %d, side %d, sector %d", drive_number, track, side, sector)
                    if disk.writeprotected:
                        logger.info("[WRITE] Disk is write-protected")
                        client_socket.sendall(b'I')  # Disk is write-protected
                        continue
                    client_socket.sendall(b'W')
                    data = receive_exact(session, SECTORSIZE)
                    disk.write_sector(track, side, sector, data)
                else:
                    client_socket.sendall(b'R')
                    logger.info("[READ] drive %d, track %d, side %d, sector %d", drive_number, track, side, sector)
                    client_socket.sendall(disk.read_sector(track, side, sector))
                    logger.debug("[READ] Data sent to client")

            except ValueError as error:
                client_socket.sendall(b'\x03')
                logger.error("[VDRIVE] Invalid sector address: %s", str(error).removeprefix("[ERROR] "))
                return
            except PermissionError:
                client_socket.sendall(b'\x04')
            except OSError:
                logger.exception("Virtual disk I/O failed")
                client_socket.sendall(b'\x05')
    except (OSError, ConnectionError):
        logger.info("[VDRIVE] Connection closed")
    finally:
        session.connected = False
        client_socket.close()
        with sessions_lock:
            if sessions_by_ip.get(client_ip) is session:
                del sessions_by_ip[client_ip]

def server(args, disks, activity_callback=None, ready_callback=None):
    global running

    sessions_by_ip = {}
    sessions_lock = threading.Lock()
    server_socket = socket.socket(socket.AF_INET, socket.SOCK_STREAM)

    bind_host = args.host or "0.0.0.0"
    mdns_ip = None
    if bind_host == "0.0.0.0":
        try:
            with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as probe:
                probe.connect(("8.8.8.8", 80))
                mdns_ip = probe.getsockname()[0]
        except OSError as error:
            logger.warning("[SERVER] Could not determine LAN address for mDNS: %s", error)
    else:
        try:
            mdns_ip = socket.gethostbyname(bind_host)
        except OSError as error:
            logger.error("[SERVER] Could not resolve bind address %s: %s", bind_host, error)
            sys.exit(1)

    # Start mDNS service for local network discovery
    service_info = None
    if mdns_ip is not None:
        service_info = ServiceInfo(
            "_p2000vdrive._tcp.local.",
            "p2000vdrive._p2000vdrive._tcp.local.",
            addresses=[socket.inet_aton(mdns_ip)],
            port=args.port,
            properties={"info": "Vdrive Test Server", "model": "P2000T Vdrive Sever"},
            server="p2000vdrive.local."
        )

        logger.info("mDNS-service registreren...")
        try:
            zeroconf.unregister_service(service_info)
        except Exception:
            pass
        zeroconf.register_service(service_info, allow_name_change=True)

    if mdns_ip is not None and ipaddress.ip_address(mdns_ip).is_loopback:
        mdns_ip = None

    try:
        server_socket.bind((bind_host, args.port))
    except OSError as error:
        if error.errno == errno.EADDRINUSE:
            logger.error("[SERVER] Port %d is in use.", args.port)
        else:
            logger.error("[SERVER] Cannot bind %s:%d: %s", bind_host, args.port, error)
        sys.exit(1)

    service_info = None
    if mdns_ip is not None:
        service_info = ServiceInfo(
            "_p2000vdrive._tcp.local.",
            "p2000vdrive._p2000vdrive._tcp.local.",
            addresses=[socket.inet_aton(mdns_ip)],
            port=args.port,
            properties={"info": "Virtual floppy server", "model": "P2000T Virtual Drive"},
            server="p2000vdrive.local.",
        )
        zeroconf.register_service(service_info, allow_name_change=True)

    server_socket.listen()
    server_socket.settimeout(0.1)

    logger.info("[SERVER] Running. On %s:%s", mdns_ip or bind_host, args.port)
    if ready_callback is not None:
        ready_callback(mdns_ip or bind_host, args.port)

    try:
        while running:
            try:
                client_socket, client_address = server_socket.accept()
                client_ip = client_address[0]
                session = ClientSession(socket=client_socket)

                with sessions_lock:
                    previous_session = sessions_by_ip.get(client_ip)
                    if previous_session is not None:
                        previous_session.connected = False
                        try:
                            previous_session.socket.shutdown(socket.SHUT_RDWR)
                        except OSError:
                            pass
                        previous_session.socket.close()
                    sessions_by_ip[client_ip] = session

                threading.Thread(
                    target=handle_virtual_drive_client,
                    args=(client_socket, disks, session, client_ip, sessions_by_ip, sessions_lock,
                          activity_callback),
                    daemon=True,
                ).start()
            except socket.timeout:
                pass
    except KeyboardInterrupt:
        logger.info("[SERVER] Server stopped via Ctrl+C.")
    finally:
        running = False
        if service_info is not None:
            try:
                zeroconf.unregister_service(service_info)
            except Exception:
                pass
        server_socket.close()


def main(args):
    logger.info("*** P2000T Virtual Floppy Drive ***")
    disks = open_disk_images(args)
    logger.info("Starting server with %d disk(s)", len(disks))
    server(args, disks)


class RawFormatter(argparse.HelpFormatter):
    def _fill_text(self, text, width, indent):
        lines = "\n".join(textwrap.fill(line, width) for line in textwrap.indent(textwrap.dedent(text), indent).splitlines())
        return lines

    def _split_lines(self, text, width):
        lines = super()._split_lines(text, width)
        if text.endswith('\n'):
            lines += ['']
        return lines


class OverwriteStreamHandler(logging.StreamHandler):
    def emit(self, record):
        self.terminator = '\r' if getattr(record, 'overwrite', False) else '\n'
        super().emit(record)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(
        description="Virtual floppy drive server for P2000T disk images. \nDisk images can be specified with their geometry and optional mode. " \
         "The geometry is specified as tracks (35/40/80) and sides (1/2/DS/SS). The mode can be RO (read-only) or RW (read-write). " \
         "Use in combination with the P2000T M2009 modem emulator.",
        formatter_class=RawFormatter,
    )
    parser.add_argument('-v', '--version',  dest='version', action='version',  version='%(prog)s {version} {copyright}'.format(version=_VERSION_, copyright=_COPYRIGHT_))
    parser.add_argument('-d', '--disk',     dest='disks',   action='append',  nargs='+',     metavar='IMAGE TRACKS SIDES [MODE]',
                        help='mount an image with geometry (filename tracks sides [RO|RW]); repeat up to four times')
    parser.add_argument('-c', '--createimage', dest='createimage',  nargs=3,  metavar=('IMAGE', 'TRACKS', 'SIDES'),
                                help='Create new disk images a new image with geometry (filename  tracks  sides)')
    parser.add_argument('-r', '--readonly', dest='readonly', action='store_true',      help='do not allow writes to mounted images')
    parser.add_argument('-H', '--host',     dest='host',     default='',               help='host address (default: 0.0.0.0)')
    parser.add_argument('-p', '--port',     dest='port',     type=int, default=8082,   help='TCP port (default: 8082)')
    parser.add_argument('-D','--debug',     dest='debug',    action='store_true')
    parser.add_argument('-V', '--verbose',  dest='verbose',  action='store_true')
    parser.add_argument('-S', '--silent',   dest='silent',   action='store_true')
    
    args = parser.parse_args()

    logger.setLevel(
        logging.DEBUG if args.debug else
        (VERBOSE_LEVELV_NUM if args.verbose else
         (logging.ERROR if args.silent else logging.INFO))
    )
    handler = OverwriteStreamHandler()
    if logger.level < 20:
        handler.setFormatter(logging.Formatter('[%(levelname)-8s] %(message)s'))
    else:
        handler.setFormatter(logging.Formatter('%(message)s'))
    logger.addHandler(handler)

    if args.createimage:
        if len(args.createimage) != 3:
            parser.error("Invalid arguments for creating a new disk image.")
        try:
            create_disk_image(args.createimage)
        except (ValueError, OSError) as error:
            logger.error(str(error))
            sys.exit(1)
    else:
        if not args.disks:
            parser.print_help()
            parser.error("No disk image(s) specified.")

        try:
            main(args)
        except (ValueError, OSError) as error:
            logger.error(str(error))
            sys.exit(1)


