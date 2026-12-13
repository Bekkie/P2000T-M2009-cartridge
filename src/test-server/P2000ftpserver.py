import ast
import tkinter as tk
from tkinter import ttk, filedialog, messagebox, scrolledtext
import threading
import socket
import logging
import json
import os
import re
import queue
import sys
import ctypes
import shutil
import subprocess
import tkinter.font as tkfont
from PIL import Image, ImageTk
from types import SimpleNamespace

import myftpserver as ftp


def resource_path(relative_path):
    base_path = getattr(sys, '_MEIPASS', os.path.dirname(os.path.abspath(__file__)))
    return os.path.join(base_path, relative_path)

class QueueHandler(logging.Handler):
    """Plaatst log-berichten razendsnel en veilig in een wachtrij voor de GUI."""
    def __init__(self, log_queue):
        super().__init__()
        self.log_queue = log_queue

    def emit(self, record):
        overwrite = getattr(record, 'overwrite', False)
        self.log_queue.put((self.format(record), overwrite))

def get_config_path():
    if getattr(sys, 'frozen', False):
        app_dir = os.path.dirname(os.path.abspath(sys.executable))
    else:
        app_dir = os.path.dirname(os.path.abspath(__file__))

    local_config = os.path.join(app_dir, "p2000ftp_config.json")

    if os.access(app_dir, os.W_OK):
        return local_config

    # Fallback naar gebruikersmap als de app in een read-only map staat (bijv. /usr/bin of Program Files)
    return os.path.join(os.path.expanduser("~"), ".p2000ftp_config.json")

CONFIG_FILE = get_config_path()

def load_custom_font(font_filename):
    """Laadt een lokaal .otf/.ttf font tijdelijk in voor Windows, macOS en Linux."""
    font_path = resource_path(font_filename)
    if not os.path.exists(font_path):
        return False

    try:
        if os.name == "nt":
            # Windows: registreer font privé voor dit proces (FR_PRIVATE = 0x10)
            FR_PRIVATE = 0x10
            add_font_resource = ctypes.windll.gdi32.AddFontResourceExW
            add_font_resource.argtypes = [ctypes.c_wchar_p, ctypes.c_uint, ctypes.c_void_p]
            add_font_resource.restype = ctypes.c_int
            added = add_font_resource(font_path, FR_PRIVATE, None)
            return added > 0

        elif sys.platform == "darwin":
            # macOS: registreer font via CoreText voor dit proces
            coretext = ctypes.cdll.LoadLibrary("/System/Library/Frameworks/CoreText.framework/CoreText")
            corefoundation = ctypes.cdll.LoadLibrary("/System/Library/Frameworks/CoreFoundation.framework/CoreFoundation")
            url = corefoundation.CFURLCreateFromFileSystemRepresentation(
                None, font_path.encode("utf-8"), len(font_path.encode("utf-8")), False
            )
            success = coretext.CTFontManagerRegisterFontsForURL(url, 1, None)  # 1 = kCTFontManagerScopeProcess
            corefoundation.CFRelease(url)
            return bool(success)

        else:
            # Linux: kopieer naar ~/.local/share/fonts en ververs font-cache indien nodig
            user_font_dir = os.path.expanduser("~/.local/share/fonts")
            os.makedirs(user_font_dir, exist_ok=True)
            dest_path = os.path.join(user_font_dir, os.path.basename(font_path))
            if not os.path.exists(dest_path):
                shutil.copy2(font_path, dest_path)
                subprocess.run(["fc-cache", "-f", user_font_dir], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            return True

    except Exception as e:
        ftp.logger.debug(f"Kon custom font niet laden: {e}")
        return False

def get_terminal_font():
    load_custom_font("assets/bedstead.otf")
    available = set(tkfont.families())
    if "Bedstead" in available:
        return ("Bedstead", 9)
    return ("TkFixedFont", 9)

def get_local_ips():
    """Haalt cross-platform alle beschikbare IPv4-adressen van de computer op."""
    ips = set()
    ips.add("127.0.0.1")
    ips.add("0.0.0.0")  # Luister op alle netwerkkaarten tegelijk
    
    # Methode 1: Via hostname
    try:
        hostname = socket.gethostname()
        for info in socket.getaddrinfo(hostname, None, socket.AF_INET):
            ips.add(info[4][0])
    except Exception:
        pass

    # Methode 2: Truc om het actieve LAN/Wi-Fi IP te vinden zonder pakketten te versturen
    try:
        s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        s.connect(("8.8.8.8", 80))
        ips.add(s.getsockname()[0])
        s.close()
    except Exception:
        pass

    return sorted(list(ips))

class P2000FTP_GUI:
    def __init__(self, root):
        self.root = root
        self.root.title(f"P2000T FTP Server v{ftp._VERSION_}")
        self.root.geometry("720x520")
        try:
            png_path = resource_path("assets/P2000T_icon.png")
            ico_path = resource_path("assets/P2000T_icon.ico")
            if os.name == "nt" and os.path.exists(ico_path):
                self.root.iconbitmap(ico_path)
            elif os.path.exists(png_path):
                icon_img = tk.PhotoImage(file=png_path)
                self.root.iconphoto(True, icon_img)
        except Exception as e:
            ftp.logger.debug(f"Kon venster-icoon niet laden: {e}")

        self.server_thread = None
        self.last_visitor_ip = ''            

        self.create_widgets()
        self.setup_logging()
        self.load_settings()
        if self.autostart_var.get():
            self.start_server()

    def create_widgets(self):
        # Frame voor instellingen
        settings_frame = ttk.LabelFrame(self.root, text="Server Instellingen", padding=10)
        settings_frame.pack(fill="x", padx=10, pady=5)

        # Rij 0: Media Map / Bestanden
        ttk.Label(settings_frame, text="Media map (.dsk/.cas):").grid(row=0, column=0, sticky="w", pady=3)
        self.media_var = tk.StringVar()
        self.media_entry = ttk.Entry(settings_frame, textvariable=self.media_var, width=45)
        self.media_entry.grid(row=0, column=1, columnspan=2, padx=5, sticky="ew")
        self.media_btn = ttk.Button(settings_frame, text="Bladeren...", command=self.browse_media)
        self.media_btn.grid(row=0, column=3)

        # Rij 1: Dump Map
        ttk.Label(settings_frame, text="Disk Dump map (optioneel):").grid(row=1, column=0, sticky="w", pady=3)
        self.dump_var = tk.StringVar()
        self.dump_entry = ttk.Entry(settings_frame, textvariable=self.dump_var, width=45)
        self.dump_entry.grid(row=1, column=1, columnspan=2, padx=5, sticky="ew")
        self.dump_btn = ttk.Button(settings_frame, text="Bladeren...", command=self.browse_dump)
        self.dump_btn.grid(row=1, column=3)

        # Rij 2: Host IP Pulldown
        ttk.Label(settings_frame, text="Host IP-adres:").grid(row=2, column=0, sticky="w", pady=3)
        available_ips = get_local_ips()
        self.host_var = tk.StringVar(value=available_ips[-1] if available_ips else "127.0.0.1")
        self.host_combo = ttk.Combobox(settings_frame, textvariable=self.host_var, values=available_ips, width=20)
        self.host_combo.grid(row=2, column=1, sticky="w", padx=5)

        self.watch_var = tk.BooleanVar(value=False)
        self.watch_chk = ttk.Checkbutton(settings_frame, text="Volg media bestanden", variable=self.watch_var)
        self.watch_chk.grid(row=2, column=2,  columnspan=2, sticky="w", padx=5)

        # Rij 3: Poort Pulldown & Read-Only Checkbox
        ttk.Label(settings_frame, text="Poortnummer:").grid(row=3, column=0, sticky="w", pady=3)
        self.port_var = tk.StringVar(value="8082")
        self.port_combo = ttk.Combobox(settings_frame, textvariable=self.port_var, values=["21", "2121", "8021", "8080", "8081", "8082"], width=10)
        self.port_combo.grid(row=3, column=1, sticky="w", padx=5)

        self.readonly_var = tk.BooleanVar(value=False)
        self.readonly_chk = ttk.Checkbutton(settings_frame, text="Alleen-lezen (Read-only)", variable=self.readonly_var)
        self.readonly_chk.grid(row=3, column=2,  columnspan=2, sticky="w", padx=5)

        # Rij 4: Log Niveau Pulldown & Start server on start up Checkbox
        ttk.Label(settings_frame, text="Log niveau:").grid(row=4, column=0, sticky="w", pady=3)
        self.log_var = tk.StringVar(value="INFO")
        self.log_combo = ttk.Combobox(settings_frame, textvariable=self.log_var, values=["INFO", "VERBOSE", "DEBUG", "SILENT"], state="readonly", width=15)
        self.log_combo.grid(row=4, column=1, sticky="w", padx=5)
        # Optioneel: pas logniveau direct live aan als je tijdens het draaien wisselt!
        self.log_combo.bind("<<ComboboxSelected>>", self.update_log_level)

        self.autostart_var = tk.BooleanVar(value=False)
        self.autostart_chk = ttk.Checkbutton(settings_frame, text="Automatisch starten", variable=self.autostart_var)
        self.autostart_chk.grid(row=4, column=2,  columnspan=2, sticky="w", padx=5)

        # Lijst met alle controls die vergrendeld moeten worden tijdens het draaien
        self.input_controls = [
            self.media_entry,
            self.media_btn,
            self.dump_entry,
            self.dump_btn,
            self.host_combo,
            self.port_combo,
            self.readonly_chk,
            self.watch_chk,
            self.autostart_chk,
        ]

        settings_frame.columnconfigure(1, weight=1)

        brand_frame = ttk.Frame(settings_frame, padding=(15, 0, 5, 0))
        brand_frame.grid(row=0, column=4, rowspan=6, sticky="ns")

        try:
            img_path = resource_path("assets/P2000RetroMedia.png")
            if os.path.exists(img_path):
                pil_img = Image.open(img_path)
                # Schaal netjes met behoud van beeldverhouding (max 175x115 px)
                pil_img.thumbnail((175, 115), Image.Resampling.LANCZOS)
                self.banner_img = ImageTk.PhotoImage(pil_img)  # Bewaar referentie tegen garbage collection!
                ttk.Label(brand_frame, image=self.banner_img).pack(pady=(2, 4))
        except Exception as e:
            ftp.logger.debug(f"Kon media-afbeelding niet laden: {e}")

        ttk.Label(
            brand_frame,
            text=f"P2000T FTP Server v{ftp._VERSION_}",
            font=("Segoe UI", 9, "bold"),
            justify="center",
            foreground="#444444"
        ).pack()

        # Start / Stop Knoppen
        btn_frame = ttk.Frame(self.root, padding=5)
        btn_frame.pack(fill="x", padx=10)

        self.start_btn = ttk.Button(btn_frame, text="▶ Start Server", command=self.start_server)
        self.start_btn.pack(side="left", padx=5)

        self.stop_btn = ttk.Button(btn_frame, text="⏹ Stop Server", command=self.stop_server, state="disabled")
        self.stop_btn.pack(side="left", padx=5)

        self.log_visible = True
        self.toggle_log_btn = ttk.Button(btn_frame, text="▲ Verberg Log", command=self.toggle_log)
        self.toggle_log_btn.pack(side="right", padx=5)

        ttk.Button(btn_frame, text="Wis Log", command=self.clear_log).pack(side="right", padx=5)

        # Log Venster
        self.log_frame = ttk.LabelFrame(self.root, text="Server Log", padding=5)
        self.log_frame.pack(fill="both", expand=True, padx=10, pady=5)

        self.log_text = scrolledtext.ScrolledText(self.log_frame, 
            state='disabled', 
            height=15, 
            bg="#1A1200", fg="#D49304", 
            font=get_terminal_font())
        self.log_text.pack(fill="both", expand=True)    # 363636

        # --- Statusbalk onderaan het venster ---
        self.status_bar = ttk.Frame(self.root, padding=(8, 3))
        self.status_bar.pack(side="bottom", fill="x")

        # Gekleurd status-bolletje + tekst
        self.status_dot = tk.Label(self.status_bar, text="●", fg="#d9534f", font=("Segoe UI", 10, "bold"))
        self.status_dot.pack(side="left")

        self.status_text_var = tk.StringVar(value="Server gestopt")
        ttk.Label(self.status_bar, textvariable=self.status_text_var, font=("Segoe UI", 8, "bold")).pack(side="left", padx=(3, 12))

        ttk.Separator(self.status_bar, orient="vertical").pack(side="left", fill="y", padx=5)

        # Media teller
        self.media_stat_var = tk.StringVar(value="Media: -")
        ttk.Label(self.status_bar, textvariable=self.media_stat_var, font=("Segoe UI", 8)).pack(side="left", padx=8)

        ttk.Separator(self.status_bar, orient="vertical").pack(side="left", fill="y", padx=5)

        # Laatste P2000T actie + teller
        self.activity_var = tk.StringVar(value="Selecteer map en start server...")
        ttk.Label(self.status_bar, textvariable=self.activity_var, font=("Segoe UI", 8)).pack(side="left", padx=8)

        self.cmd_count = 0
        self.count_var = tk.StringVar(value="Opdrachten: 0")
        self.count_label = ttk.Label(self.status_bar, textvariable=self.count_var, font=("Segoe UI", 8))
        self.count_label.pack(side="right", padx=(8, 5))

        self.progress_var = tk.DoubleVar(value=0.0)
        self.progress_bar = ttk.Progressbar(self.status_bar, variable=self.progress_var, maximum=100, length=120, mode="determinate")
        self.total_dump_tracks = 0


    def set_controls_state(self, enabled: bool):
        """Schakelt alle server-instellingen in of uit."""
        state = "normal" if enabled else "disabled"
        for widget in self.input_controls:
            widget.config(state=state)

    def update_log_level(self, event=None):
        """Past het logniveau direct aan (ook als de server al draait)."""
        level_map = {
            "DEBUG": logging.DEBUG,
            "VERBOSE": ftp.VERBOSE_LEVELV_NUM,
            "INFO": logging.INFO,
            "SILENT": logging.ERROR
        }
        ftp.logger.setLevel(level_map[self.log_var.get()])

    def setup_logging(self):
        self.log_queue = queue.SimpleQueue()
        self.last_line_overwritable = False
        handler = QueueHandler(self.log_queue)
        handler.setFormatter(logging.Formatter('[%(levelname)-7s] %(message)s'))
        ftp.logger.handlers.clear()
        ftp.logger.addHandler(handler)
        self.poll_log_queue()

    def toggle_log(self):
        """Klapt het logvenster in of uit en past de vensterhoogte aan."""
        current_width = self.root.winfo_width()
        if current_width <= 1:
            current_width = 720

        if self.log_visible:
            self.log_frame.pack_forget()
            self.toggle_log_btn.config(text="▼ Toon Log")
            self.log_visible = False
            self.root.geometry(f"{current_width}x275")
        else:
            self.log_frame.pack(fill="both", expand=True, padx=10, pady=5, before=self.status_bar)
            self.toggle_log_btn.config(text="▲ Verberg Log")
            self.log_visible = True
            self.root.geometry(f"{current_width}x545")

    def poll_log_queue(self):
        """Leest elke 50ms alle nieuwe logregels in één keer uit (voorkomt vastlopen bij DEBUG)."""
        if not self.log_queue.empty():
            self.log_text.configure(state='normal')
            while not self.log_queue.empty():
                msg, overwrite = self.log_queue.get_nowait()

                if self.last_line_overwritable:
                    self.log_text.delete("end-2l", "end-1l")

                self.log_text.insert(tk.END, msg + '\n')
                self.last_line_overwritable = overwrite
                self.parse_status_from_log(msg)

            self.log_text.see(tk.END)
            self.log_text.configure(state='disabled')
        self.root.after(50, self.poll_log_queue)

    def parse_status_from_log(self, msg):
        """Haalt live statistieken uit de server-logberichten."""
        if "[WATCH] Media files changed;" in msg:
            match = re.search(r"\((\d+) disks, (\d+) cassette folders\)", msg)
            if match:
                disk_count = int(match.group(1))
                cassette_count = int(match.group(2))
                self.media_stat_var.set(f"Disks: {disk_count} | Cass. mappen: {cassette_count}")

        if "[SERVER] Visitor:" in msg:
            visitor = msg.split("Visitor:", 1)[-1].strip()
            try:
                address = ast.literal_eval(visitor)
                ip = address[0] if isinstance(address, tuple) else address
            except (SyntaxError, ValueError):
                ip = visitor
            ip = str(ip)
            self.activity_var.set(f"Verbonden: {ip}")
            self.last_visitor_ip = ip

        if "[SERVER] Server running" in msg:
            hostip = msg.split("Listening on ")[-1].strip()
            self.status_text_var.set(f"Online ({hostip})")

        elif "[FTP] Command:" in msg:
            cmd = msg.split("Command:")[-1].strip()
            self.cmd_count += 1
            self.count_var.set(f"Opdrachten: {self.cmd_count}")
            self.activity_var.set(f"[{self.last_visitor_ip}] :#{cmd}")

        elif "[FLOAD] Selected file:" in msg:
            fname = msg.split("Selected file:")[-1].strip()
            self.activity_var.set(f"Laden: {fname}")

        elif "[FSAVE] File received:" in msg:
            fname = msg.split("File received:")[-1].strip()
            self.activity_var.set(f"Opgeslagen: {fname}")

        elif "[FDUMP] Dumping disk image:" in msg:
            match = re.search(r"\((\d+)\s+tracks,\s+(\d+)\s+sides\)", msg)
            if match:
                tracks = int(match.group(1))
                sides = int(match.group(2))
                self.total_dump_tracks = tracks * sides
                self.progress_var.set(0)
                self.activity_var.set(f"Dumpen: 0/{self.total_dump_tracks} tracks")
                # Maak de voortgangsbalk zichtbaar links naast de opdrachtenteller
                self.progress_bar.pack(side="right", padx=5, before=self.count_label)

        elif "[FDUMP] Track " in msg and "received:" in msg:
            match = re.search(r"Track\s+(\d+)\s+received:", msg)
            if match and self.total_dump_tracks > 0:
                current = int(match.group(1)) + 1
                pct = min(100.0, (current / self.total_dump_tracks) * 100.0)
                self.progress_var.set(pct)
                self.activity_var.set(f"Dumpen: {current}/{self.total_dump_tracks} tracks")

        elif "[FDUMP] Disk image dumped successfully" in msg:
            self.progress_var.set(100)
            self.activity_var.set("Disk dump voltooid!")
            # Verberg de balk na 1,5 seconde zodat je nog even 100% ziet
            self.root.after(1500, self.progress_bar.pack_forget)

        elif "[FTP] Disconnected" in msg or "[FTP] Socket closed" in msg:
            self.progress_bar.pack_forget()
            self.activity_var.set("Verbinding verbroken")

        elif "[FDUMP]" in msg and ("Failed" in msg or "Error" in msg or "exceeds" in msg or "Expected" in msg):
            self.progress_bar.pack_forget()

    def load_settings(self):
        """Laadt de eerder opgeslagen instellingen uit het JSON-bestand."""
        if not os.path.exists(CONFIG_FILE):
            return
        try:
            with open(CONFIG_FILE, "r", encoding="utf-8") as f:
                data = json.load(f)

            if "media_path" in data:
                self.media_var.set(data["media_path"])
            if "dump_path" in data:
                self.dump_var.set(data["dump_path"])
            if "host" in data and data["host"] in self.host_combo["values"]:
                self.host_var.set(data["host"])
            if "port" in data:
                self.port_var.set(str(data["port"]))
            if "log_level" in data and data["log_level"] in self.log_combo["values"]:
                self.log_var.set(data["log_level"])
            if "readonly" in data:
                self.readonly_var.set(bool(data["readonly"]))
            if "watch_files" in data:
                self.watch_var.set(bool(data["watch_files"]))
            if "autostart" in data:
                self.autostart_var.set(bool(data["autostart"]))
            if "log_visible" in data and data.get("log_visible") is False and self.log_visible:
                self.toggle_log()
        except Exception as e:
            ftp.logger.warning(f"Kon instellingen niet laden: {e}")

    def save_settings(self):
        """Slaat de huidige instellingen op in het JSON-bestand."""
        data = {
            "media_path": self.media_var.get().strip(),
            "dump_path": self.dump_var.get().strip(),
            "host": self.host_var.get().strip(),
            "port": self.port_var.get().strip(),
            "log_level": self.log_var.get(),
            "readonly": self.readonly_var.get(),
            "watch_files": self.watch_var.get(),
            "log_visible": self.log_visible,
            "autostart": self.autostart_var.get()
        }
        try:
            with open(CONFIG_FILE, "w", encoding="utf-8") as f:
                json.dump(data, f, indent=4)
        except Exception as e:
            ftp.logger.warning(f"Kon instellingen niet opslaan: {e}")

    def browse_media(self):
        folder = filedialog.askdirectory(title="Selecteer map met .dsk of .cas bestanden")
        if folder:
            self.media_var.set(folder)

    def browse_dump(self):
        folder = filedialog.askdirectory(title="Selecteer map voor disk dumps")
        if folder:
            self.dump_var.set(folder)

    def clear_log(self):
        self.last_line_overwritable = False
        self.log_text.configure(state='normal')
        self.log_text.delete(1.0, tk.END)
        self.log_text.configure(state='disabled')

    def start_server(self):
        media_path = self.media_var.get().strip()
        dump_path = self.dump_var.get().strip()

        if not media_path and not dump_path:
            messagebox.showerror("Fout", "Selecteer eerst een media-map of een disk-dump map!")
            return

        port_str = self.port_var.get().strip()
        try:
            port_num = int(port_str)
            current_ports = list(self.port_combo["values"])
            if port_str not in current_ports:
                self.port_combo["values"] = current_ports + [port_str]
            if not (1 <= port_num <= 65535):
                raise ValueError
        except ValueError:
            messagebox.showerror("Ongeldige poort", "Voer een geldig poortnummer in tussen 1 en 65535. Default: 8082")
            return

        self.save_settings()

        # Stel logniveau in op basis van pulldown
        level_map = {
            "DEBUG": logging.DEBUG,
            "VERBOSE": ftp.VERBOSE_LEVELV_NUM,
            "INFO": logging.INFO,
            "SILENT": logging.ERROR
        }
        ftp.logger.setLevel(level_map[self.log_var.get()])

        # Bouw een args-object na zoals argparse dat normaal doet
        args = SimpleNamespace(
            file=[media_path] if media_path else [],
            diskimages=dump_path,
            readonly=self.readonly_var.get(),
            watch_files=self.watch_var.get(),                        
            host=self.host_var.get().strip(),
            port=port_num
        )

        # Laad de disks/cassettes in
        # if not disks and (not args.diskimages or args.readonly):
        #     messagebox.showwarning("Geen media", "Geen geldige .dsk of .cas bestanden gevonden in deze map.")
        #     return

        # Zet GUI-knoppen om en start de server in de achtergrond
        self.update_log_level()
        ftp.running = True
        self.set_controls_state(False)
        self.start_btn.config(state="disabled")
        self.stop_btn.config(state="normal")

        self.server_thread = threading.Thread(target=self.run_server_thread, args=(args,), daemon=True)
        self.server_thread.start()

    def run_server_thread(self, args):
        try:
            disks = ftp.scan_media_files(args)
            if not disks and (not args.diskimages or args.readonly):
                ftp.logger.error("[START] Geen geldige .dsk of .cas bestanden gevonden.")
                self.media_stat_var.set("Geen .dsk of .cas bestanden gevonden...")
                return

            dsk_count = sum(1 for d in disks if d.type == "D")
            cas_count = sum(1 for d in disks if d.type == "C")
            self.cmd_count = 0

            def set_online_status():
                self.status_dot.config(fg="#28a745")  
                self.status_text_var.set(f"Online ({args.host}:{args.port})")
                self.media_stat_var.set(f"Disks: {dsk_count} | Cass. mappen: {cas_count}")
                self.count_var.set("Opdrachten: 0")
                self.activity_var.set("Klaar voor P2000T...")

            self.root.after(0, set_online_status)

            ftp.logger.info(f"Starting server with {len(disks)} 'disks'")
            ftp.server(args, disks)
        except Exception as e:
            ftp.logger.exception(f"Server fout: {e}")
        finally:
            self.root.after(0, self.on_server_stopped)

    def stop_server(self):
        ftp.logger.info("Server wordt gestopt...")
        ftp.running = False

    def on_server_stopped(self):
        self.set_controls_state(True) 
        self.start_btn.config(state="normal")
        self.progress_bar.pack_forget()
        self.stop_btn.config(state="disabled")
        self.status_dot.config(fg="#d9534f")  
        self.status_text_var.set("Server gestopt")
        self.activity_var.set("Offline")
        ftp.logger.info("Server is gestopt.")

if __name__ == "__main__":
    root = tk.Tk()
    app = P2000FTP_GUI(root)

    def on_closing():
        app.save_settings()
        app.stop_server()
        root.destroy()

    # Vang het kruisje (X) van het venster netjes af
    root.protocol("WM_DELETE_WINDOW", on_closing)

    try:
        root.mainloop()
    except KeyboardInterrupt:
        # Vang Ctrl+C in de terminal netjes af zonder traceback
        on_closing()  