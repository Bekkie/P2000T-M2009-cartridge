'''
    P2000 Virtual Floppy Drive Server
    Author: Bart Eversdijk

    Description: Server for managing virtual floppy drives for the P2000T system.

'''

import ctypes
import json
import logging
import os
import queue
import socket
import sys
import threading
import tkinter as tk
import tkinter.font as tkfont
from dataclasses import replace
from tkinter import ttk, filedialog, messagebox, scrolledtext
from types import SimpleNamespace

from PIL import Image, ImageDraw, ImageTk

import virtualfloppydrive as vdrive

class QueueHandler(logging.Handler):
    def __init__(self, log_queue):
        super().__init__()
        self.log_queue = log_queue

    def emit(self, record):
        overwrite = getattr(record, "overwrite", False)
        self.log_queue.put((self.format(record), overwrite))


def resource_path(relative_path):
    base_path = getattr(sys, "_MEIPASS", os.path.dirname(os.path.abspath(__file__)))
    return os.path.join(base_path, relative_path)


def get_config_path():
    if getattr(sys, "frozen", False):
        app_dir = os.path.dirname(os.path.abspath(sys.executable))
    else:
        app_dir = os.path.dirname(os.path.abspath(__file__))

    path = os.path.join(app_dir, "p2000vdrive_config.json")
    if os.access(app_dir, os.W_OK):
        return path
    return os.path.join(os.path.expanduser("~"), ".p2000vdrive_config.json")


CONFIG_FILE = get_config_path()


def get_terminal_font(size=9):
    font_path = resource_path("assets/bedstead.otf")
    if os.path.exists(font_path) and os.name == "nt":
        try:
            ctypes.windll.gdi32.AddFontResourceExW(font_path, 0x10, None)
        except Exception:
            pass

    available = set(tkfont.families())
    return ("Bedstead", size) if "Bedstead" in available else ("TkFixedFont", size)


def get_local_ips():
    ips = {"127.0.0.1", "0.0.0.0"}
    try:
        hostname = socket.gethostname()
        for info in socket.getaddrinfo(hostname, None, socket.AF_INET):
            ips.add(info[4][0])
    except Exception:
        pass

    try:
        probe = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        probe.connect(("8.8.8.8", 80))
        ips.add(probe.getsockname()[0])
        probe.close()
    except Exception:
        pass

    return sorted(ips)


class P2000VDriveGUI:
    def __init__(self, root):
        self.root = root
        self.root.title(f"P2000T Virtual Floppy Drive v{vdrive._VERSION_}")
        self.root.geometry("450x690")

        try:
            png_path = resource_path("assets/vdrives_icon.png")
            ico_path = resource_path("assets/vdrives_icon.ico")
            if os.name == "nt" and os.path.exists(ico_path):
                self.root.iconbitmap(ico_path)
            if os.path.exists(png_path):
                icon = tk.PhotoImage(file=png_path)
                self.root.iconphoto(True, icon)
                self._icon = icon
        except Exception as error:
            vdrive.logger.debug(f"Kon venster-icoon niet laden: {error}")

        self.server_thread = None
        self.server_online = False
        self.mounted_disks = None
        self.drive_rows = []
        self.activity_queue = queue.SimpleQueue()
        self.status_queue = queue.SimpleQueue()
        self.log_visible = True
        self.last_line_overwritable = False

        floppy_icon = Image.new("RGBA", (20, 17))
        draw = ImageDraw.Draw(floppy_icon)

        # Behuizing van de floppy (met afgeschuinde hoek rechtsboven)
        draw.polygon([(3, 1), (14, 1), (16, 3), (16, 14), (3, 14)], fill="#4a7bb8", outline="#234066")

        # Metalen schuifje (bovenin)
        draw.rectangle([(6, 1), (12, 5)], fill="#d9dfe6", outline="#234066")
        draw.rectangle([(9, 2), (11, 4)], fill="#234066")

        # Wit etiket (onderin)
        draw.rectangle([(5, 8), (14, 14)], fill="#f5f5f5", outline="#234066")
        draw.line([(7, 10), (12, 10)], fill="#8c9ba5")
        draw.line([(7, 12), (12, 12)], fill="#8c9ba5")

        self.floppy_image = ImageTk.PhotoImage(floppy_icon, master=self.root)

        new_floppy_icon = Image.new("RGBA", (20, 17))
        draw = ImageDraw.Draw(new_floppy_icon)

        # Behuizing van de floppy (met afgeschuinde hoek rechtsboven)
        draw.polygon([(3, 1), (14, 1), (16, 3), (16, 14), (3, 14)], fill="#d9dfe6", outline="#234066")

        # Metalen schuifje (bovenin)
        draw.rectangle([(6, 1), (12, 5)], fill="#f1f4f7", outline="#234066")
        draw.rectangle([(9, 2), (11, 4)], fill="#234066")

        # Wit etiket (onderin)
        draw.rectangle([(5, 8), (14, 14)], fill="#f5f5f5", outline="#234066")
        # Groen plus-icoon rechtsonder ("Create")
        draw.rectangle([(13, 10), (19, 16)], fill="#2e8b57", outline="#194d30")
        draw.line([(16, 12), (16, 14)], fill="#ffffff")
        draw.line([(15, 13), (17, 13)], fill="#ffffff")

        self.new_floppy_image = ImageTk.PhotoImage(new_floppy_icon, master=self.root)

        eject_icon = Image.new("RGBA", (20, 17))
        draw = ImageDraw.Draw(eject_icon)
        draw.polygon([(10, 5), (6, 9), (14, 9)], fill="#444444")
        draw.rectangle([(6, 11), (14, 12)], fill="#444444")
        self.eject_image = ImageTk.PhotoImage(eject_icon, master=self.root)

        question_icon = Image.new("RGBA", (20, 17), (0, 0, 0, 0))
        draw = ImageDraw.Draw(question_icon)

        # Behuizing van de floppy (met afgeschuinde hoek rechtsboven)
        draw.polygon([(3, 1), (14, 1), (16, 3), (16, 14), (3, 14)], fill="#c44067", outline="#234066")

        # Metalen schuifje (bovenin)
        draw.rectangle([(6, 1), (12, 5)], fill="#f1f4f7", outline="#234066")
        draw.rectangle([(9, 2), (11, 4)], fill="#234066")

        # Wit etiket (onderin)
        draw.rectangle([(5, 8), (14, 14)], fill="#f5f5f5", outline="#234066")

        # Vergrootglas rechtsonder (voor 'bekijken / inhoud')
        draw.ellipse([10, 7, 17, 14], fill="#E4E4E2", outline="#000000") 
        draw.line([(16, 13), (19, 16)], fill="#000000", width=2)        

        self.question_image = ImageTk.PhotoImage(question_icon, master=self.root)

        self.create_widgets()
        self.setup_logging()
        self.load_settings()
        self.poll_disk_protection()

        if self.autostart_var.get():
            self.root.after(100, self.start_server)

    def create_widgets(self):
        self.settings_frame = settings = ttk.LabelFrame(self.root, text="Server Instellingen", padding=10)
        settings.columnconfigure(2, weight=1)

        ttk.Label(settings, text="Host IP-adres:").grid(row=0, column=0, sticky="w", pady=3)
        available_ips = get_local_ips()
        self.host_var = tk.StringVar(value="0.0.0.0")
        self.host_combo = ttk.Combobox(settings, textvariable=self.host_var, values=available_ips, width=20)
        self.host_combo.grid(row=0, column=1, sticky="w", padx=5)

        ttk.Label(settings, text="Poortnummer:").grid(row=1, column=0, sticky="w", pady=3)
        self.port_var = tk.StringVar(value="8082")
        self.port_combo = ttk.Combobox(settings, textvariable=self.port_var, values=["8082", "8080", "8081", "8083", "8084"], width=10)
        self.port_combo.grid(row=1, column=1, sticky="w", padx=5)

        ttk.Label(settings, text="Log niveau:").grid(row=2, column=0, sticky="w", pady=3)
        self.log_var = tk.StringVar(value="INFO")
        self.log_combo = ttk.Combobox(settings, textvariable=self.log_var,  values=["INFO", "VERBOSE", "DEBUG", "SILENT"], state="readonly", width=10)
        self.log_combo.grid(row=2, column=1, sticky="w", padx=5)
        self.log_combo.bind("<<ComboboxSelected>>", self.update_log_level)

        self.autostart_var = tk.BooleanVar(value=False)
        self.autostart_chk = ttk.Checkbutton(settings, text="Automatisch starten", variable=self.autostart_var)
        self.autostart_chk.grid(row=3, column=0, columnspan=2, sticky="w", pady=3)

        brand = ttk.Frame(settings, padding=(15, 0, 5, 0))
        brand.grid(row=0, column=2, rowspan=4, sticky="e")
        try:
            image_path = resource_path("assets/P2000RetroDrivesAndFloppies.png")
            if os.path.exists(image_path):
                pil_image = Image.open(image_path)
                pil_image.thumbnail((145, 75), Image.Resampling.LANCZOS)
                self.banner_image = ImageTk.PhotoImage(pil_image)
                ttk.Label(brand, image=self.banner_image).pack()
        except Exception:
            pass

        ttk.Label(brand, text=f"P2000T VDrive v{vdrive._VERSION_}",
                  font=("Segoe UI", 9, "bold"), foreground="#444444").pack()

        drives = ttk.LabelFrame(self.root, text="Drives", padding=(8, 4))
        drives.pack(fill="x", padx=10, pady=5)

        for drive_number in range(1, 5):
            self.drive_rows.append(self.create_drive_row(drives, drive_number))

        button_frame = ttk.Frame(self.root, padding=5)
        button_frame.pack(fill="x", padx=10)

        self.start_btn = ttk.Button(button_frame, text="▶ Start Server", command=self.start_server)
        self.start_btn.pack(side="left", padx=5)

        self.stop_btn = ttk.Button(button_frame, text="⏹ Stop Server", command=self.stop_server, state="disabled")
        self.stop_btn.pack(side="left", padx=5)

        ttk.Button(button_frame, text="Wis Log", command=self.clear_log).pack(side="right", padx=5)
        self.toggle_log_btn = ttk.Button(button_frame, text="▲ Verberg Log", command=self.toggle_log)
        self.toggle_log_btn.pack(side="right", padx=5)

        settings.pack(fill="x", padx=10, pady=5)

        self.log_frame = ttk.LabelFrame(self.root, text="Server Log", padding=5)
        self.log_frame.pack(fill="both", expand=True, padx=10, pady=5)

        self.log_text = scrolledtext.ScrolledText(
            self.log_frame, state="disabled", height=12,
            bg="#1A1200", fg="#D49304", font=get_terminal_font())
        self.log_text.pack(fill="both", expand=True)

        self.status_bar = ttk.Frame(self.root, padding=(8, 3))
        self.status_bar.pack(side="bottom", fill="x")

        status = self.status_bar

        self.status_dot = tk.Label(status, text="●", fg="#d9534f",
                                   font=("Segoe UI", 10, "bold"))
        self.status_dot.pack(side="left")
        self.status_text_var = tk.StringVar(value="Server gestopt")
        ttk.Label(status, textvariable=self.status_text_var,
                  font=("Segoe UI", 8, "bold")).pack(side="left", padx=(3, 12))

        ttk.Separator(status, orient="vertical").pack(side="left", fill="y", padx=5)
        self.drive_status_var = tk.StringVar(value="0 mounts")
        ttk.Label(status, textvariable=self.drive_status_var, font=("Segoe UI", 8)).pack(side="left", padx=8)

        ttk.Separator(status, orient="vertical").pack(side="left", fill="y", padx=5)
        self.activity_var = tk.StringVar(value="-")
        ttk.Label(status, textvariable=self.activity_var, font=("Segoe UI", 8)).pack(side="left", padx=8)

    def create_drive_row(self, parent, drive_number):
        frame = ttk.Frame(parent, padding=(4, 1))
        frame.pack(fill="x", pady=1)

        frame.columnconfigure(2, weight=1)
        drive_label = ttk.Label(frame, text=str(drive_number), font=("Segoe UI", 22, "bold"))
        drive_label.grid(row=0, column=0, rowspan=2, padx=(0, 8))
        activity_led = tk.Canvas(frame, width=24, height=12, highlightthickness=0,
                     bg=self.root.cget("background"))
        activity_led.grid(row=0, column=1, sticky="w", padx=(8, 3), pady=(3, 0))
        activity_led.create_rectangle(2, 2, 20, 10, outline="#777777", fill="", tags="led")
        geometry_var = tk.StringVar(value="  -- --")
        geometry_label = ttk.Label(frame, textvariable=geometry_var, foreground="#666666", width=9)
        geometry_label.grid(row=1, column=1, sticky="w", padx=(0, 8))
        track_side_var = tk.StringVar(value="Track: --  Side: --")
        ttk.Label(frame, textvariable=track_side_var, width=18,  font=("TkFixedFont", 9)).grid(row=1, column=2, sticky="w", padx=4)

        path_var = tk.StringVar()
        display_var = tk.StringVar()

        def update_display(*args):
            full_path = path_var.get()
            display_var.set(os.path.basename(full_path) if full_path else "")

        path_var.trace_add("write", update_display)

        entry = ttk.Entry(frame, textvariable=display_var, width=34)

        entry.grid(row=0, column=2, sticky="ew", padx=4)
        readonly_var = tk.BooleanVar(value=False)
        name_tooltip = None

        def show_name_tooltip(event):
            nonlocal name_tooltip
            name_tooltip = tk.Toplevel(entry)
            name_tooltip.wm_overrideredirect(True)
            name_tooltip.wm_geometry(f"+{event.x_root + 12}+{event.y_root + 12}")
            ttk.Label(name_tooltip, text=path_var.get() if path_var.get() else "-- geen diskimage geselecteerd --", relief="solid", padding=4).pack()

        def hide_name_tooltip(event):
            nonlocal name_tooltip
            if name_tooltip is not None:
                name_tooltip.destroy()
                name_tooltip = None

        entry.bind("<Enter>", show_name_tooltip)
        entry.bind("<Leave>", hide_name_tooltip)
        entry.bind("<ButtonPress>", hide_name_tooltip)

        eject_btn = ttk.Button(frame, image=self.eject_image,  command=lambda: self.eject_disk(drive_number))
        eject_btn.grid(row=0, column=3, padx=3)
        eject_tooltip = None

        def show_eject_tooltip(event):
            nonlocal eject_tooltip
            eject_tooltip = tk.Toplevel(eject_btn)
            eject_tooltip.wm_overrideredirect(True)
            eject_tooltip.wm_geometry(f"+{event.x_root + 12}+{event.y_root + 12}")
            ttk.Label(eject_tooltip, text="Diskimage uitwerpen", relief="solid", padding=4).pack()

        def hide_eject_tooltip(event):
            nonlocal eject_tooltip
            if eject_tooltip is not None:
                eject_tooltip.destroy()
                eject_tooltip = None

        eject_btn.bind("<Enter>", show_eject_tooltip)
        eject_btn.bind("<Leave>", hide_eject_tooltip)
        eject_btn.bind("<ButtonPress>", hide_eject_tooltip)

        select_btn = ttk.Button(frame, image=self.floppy_image,  command=lambda: self.select_disk(drive_number))
        select_btn.grid(row=1, column=3, padx=3)
        tooltip = None

        def show_select_tooltip(event):
            nonlocal tooltip
            tooltip = tk.Toplevel(select_btn)
            tooltip.wm_overrideredirect(True)
            tooltip.wm_geometry(f"+{event.x_root + 12}+{event.y_root + 12}")
            ttk.Label(tooltip, text="Selecteer diskimage", relief="solid", padding=4).pack()

        def hide_seletc_tooltip(event):
            nonlocal tooltip
            if tooltip is not None:
                tooltip.destroy()
                tooltip = None

        select_btn.bind("<Enter>", show_select_tooltip)
        select_btn.bind("<Leave>", hide_seletc_tooltip)
        select_btn.bind("<ButtonPress>", hide_seletc_tooltip)
        
        disk_controls = ttk.Frame(frame)
        disk_controls.grid(row=1, column=2, sticky="e", padx=4)
        readonly_chk = ttk.Checkbutton(disk_controls, text="Beveiligd", variable=readonly_var,
                           command=lambda: self.on_readonly_changed(drive_number))
        readonly_chk.pack(side="left")

        create_btn = ttk.Button(disk_controls, image=self.new_floppy_image,  command=lambda: self.create_disk(drive_number))
        create_btn.pack(side="left", padx=(4, 0))
        tooltip = None

        def show_create_tooltip(event):
            nonlocal tooltip
            tooltip = tk.Toplevel(create_btn)
            tooltip.wm_overrideredirect(True)
            tooltip.wm_geometry(f"+{event.x_root + 12}+{event.y_root + 12}")
            ttk.Label(tooltip, text="Leeg diskimage aanmaken", relief="solid", padding=4).pack()

        def hide_create_tooltip(event):
            nonlocal tooltip
            if tooltip is not None:
                tooltip.destroy()
                tooltip = None

        create_btn.bind("<Enter>", show_create_tooltip)
        create_btn.bind("<Leave>", hide_create_tooltip)
        create_btn.bind("<ButtonPress>", hide_create_tooltip)

        browse_btn = ttk.Button(disk_controls, image=self.question_image, command=lambda: self.browse_disk(drive_number))
        browse_btn.pack(side="left", padx=(4, 0))

        def show_browse_tooltip(event):
            nonlocal tooltip
            tooltip = tk.Toplevel(browse_btn)
            tooltip.wm_overrideredirect(True)
            tooltip.wm_geometry(f"+{event.x_root + 12}+{event.y_root + 12}")
            ttk.Label(tooltip, text="Toon inhoud van diskimage", relief="solid", padding=4).pack()

        def hide_browse_tooltip(event):
            nonlocal tooltip
            if tooltip is not None:
                tooltip.destroy()
                tooltip = None

        browse_btn.bind("<Enter>", show_browse_tooltip)
        browse_btn.bind("<Leave>", hide_browse_tooltip)
        browse_btn.bind("<ButtonPress>", hide_browse_tooltip)

        path_var.trace_add("write", lambda *_: self.refresh_disk_protection(drive_number))
        

        return {
            "frame": frame,
            "drive_label": drive_label,
            "activity_led": activity_led,
            "activity_timer": None,
            "geometry_var": geometry_var,
            "track_side_var": track_side_var,
            "path_var": path_var,
            "readonly_var": readonly_var,
            "user_readonly": False,
            "entry": entry,
            "browse_btn": browse_btn,
            "select_btn": select_btn,
            "create_btn": create_btn,
            "readonly_chk": readonly_chk,
            "eject_btn": eject_btn,
        }

    def infer_geometry(self, filename):
        if not filename or not os.path.isfile(filename):
            return None

        size = os.path.getsize(filename)
        for tracks in (35, 40, 80):
            for sides in (1, 2):
                if size == tracks * sides * vdrive.TRACKSIZE:
                    return tracks, sides
        return None

    def browse_disk(self, drive_number):
        try:
            items = self.mounted_disks.list_contents(drive_number-1)
        except Exception as e:
            messagebox.showerror("Fout", f"Kan inhoud van drive {drive_number} niet lezen:\n{e}")
            return

        # Maak een nieuw dialoogvenster aan
        dialog = tk.Toplevel(self.root)
        dialog.title(f"Inhoud van Drive {drive_number}")
        width = 357
        height = 350
        self.root.update_idletasks()
        x = self.root.winfo_x() + (self.root.winfo_width() // 2) - (width // 2)
        y = self.root.winfo_y() + (self.root.winfo_height() // 2) - (height // 2)
        dialog.geometry(f"{width}x{height}+{x}+{y}")
        dialog.deiconify()
        dialog.transient(self.root)  
        dialog.grab_set()            

        list_frame = ttk.Frame(dialog, padding=10)
        list_frame.pack(fill="both", expand=True)

        scrollbar = ttk.Scrollbar(list_frame, orient="vertical")

        text_widget = tk.Text(
            list_frame,
            font=get_terminal_font(12),
            yscrollcommand=scrollbar.set,
            bg="#1A1200",          
            fg="#FFFF00",
            insertbackground="#1A1200",
            wrap="none",          
            cursor="arrow",   
            relief="sunken",
            borderwidth=1
        )
        scrollbar.config(command=text_widget.yview)

        text_widget.pack(side="left", fill="both", expand=True)
        scrollbar.pack(side="right", fill="y")

        text_widget.tag_configure("kant", foreground="#FFFF00")   
        text_widget.tag_configure("rechts", foreground="#00FFFF")  
        text_widget.tag_configure("links", foreground="#00FF00")
        text_widget.tag_configure("fout",  foreground="#FF00FF")

        positie_x = 21 
        if not items:
            text_widget.insert("end", "Diskimage is leeg of niet geladen\n", "fout")
        else:
            for item in items:
                if isinstance(item, str) and item.startswith(" "):
                    text_widget.insert("end", str(item) + "\n", "kant")
                    continue
                if isinstance(item, str) and item.startswith("-"):
                    text_widget.insert("end", "\n\n      " + str(item) + "\n", "fout")
                    continue
                regel = str(item)
                text_widget.insert("end", regel[:positie_x], "links")
                text_widget.insert("end", regel[positie_x:] + "\n", "rechts")

        text_widget.config(state="disabled")
        btn_frame = ttk.Frame(dialog, padding=(10, 0, 10, 10))
        btn_frame.pack(fill="x")
        close_btn = ttk.Button(btn_frame, text="Sluiten", command=dialog.destroy)
        close_btn.pack(side="right")
        dialog.bind("<Escape>", lambda e: dialog.destroy())
        close_btn.focus_set()

    def select_disk(self, drive_number):
        if self.mounted_disks[drive_number - 1] != None:
            base_dir = os.path.dirname(self.mounted_disks[drive_number - 1].fullname)
        else:
            base_dir = None
        filename = filedialog.askopenfilename(
            title=f"Selecteer diskimage voor Drive {drive_number}",
            initialdir=base_dir,
            filetypes=[("Disk images", "*.dsk *.img *.disk *.bin"), ("Alle bestanden", "*.*")])
        if filename:
            try:
                self.set_drive_disk(drive_number, filename)
            except (OSError, ValueError) as error:
                messagebox.showerror("Fout", str(error))

    def set_drive_disk(self, drive_number, filename):
        row = self.drive_rows[drive_number - 1]
        geometry = self.infer_geometry(filename)
        if self.mounted_disks is not None:
            if geometry is None:
                raise ValueError(f"Ongeldige of onbekende diskimage-geometrie: {filename}")
            tracks, sides = geometry
            mode = "RO" if row["user_readonly"] else "RW"
            args = SimpleNamespace(disks=[[filename, str(tracks), str(sides), mode]], readonly=False)
            disk, = vdrive.open_disk_images(args)
            self.mounted_disks.replace(drive_number - 1, disk)
            self.drive_status_var.set(
                f"{sum(item is not None for item in self.mounted_disks)} mount(s)")
        row["path_var"].set(filename)
        row["geometry_var"].set(
            f"{'SS' if geometry[1] == 1 else 'DS'} {geometry[0]}Tr"
            if geometry else "Onbekend")

    def eject_disk(self, drive_number):
        row = self.drive_rows[drive_number - 1]
        if self.mounted_disks is not None:
            self.mounted_disks.replace(drive_number - 1, None)
            self.drive_status_var.set(
                f"{sum(item is not None for item in self.mounted_disks)} mount(s)")
        row["path_var"].set("")
        row["geometry_var"].set("  -- --")
        row["track_side_var"].set("Track: --  Side: --")
        if row["activity_timer"] is not None:
            self.root.after_cancel(row["activity_timer"])
            self.reset_drive_activity(row)

    def on_readonly_changed(self, drive_number):
        row = self.drive_rows[drive_number - 1]
        filename = row["path_var"].get().strip()
        if filename and vdrive.is_disk_writable(filename):
            row["user_readonly"] = row["readonly_var"].get()
        self.refresh_disk_protection(drive_number)

    def refresh_disk_protection(self, drive_number):
        row = self.drive_rows[drive_number - 1]
        empty_online = (self.server_online and self.mounted_disks is not None
                        and self.mounted_disks[drive_number - 1] is None)
        row["drive_label"].config(foreground="#BDBABA" if empty_online else "")
        filename = row["path_var"].get().strip()
        writable = bool(filename) and vdrive.is_disk_writable(filename)
        protected = bool(filename) and (not writable or row["user_readonly"])
        row["readonly_var"].set(protected)
        row["readonly_chk"].config(state="normal" if writable else "disabled")
        row["eject_btn"].config(state="normal" if filename else "disabled")
        if self.mounted_disks is not None:
            disk = self.mounted_disks[drive_number - 1]
            if disk is not None and disk.fullname == filename and disk.writeprotected != protected:
                self.mounted_disks.replace(drive_number - 1, replace(disk, writeprotected=protected))

    def poll_disk_protection(self):
        for drive_number in range(1, len(self.drive_rows) + 1):
            self.refresh_disk_protection(drive_number)
        self.root.after(1000, self.poll_disk_protection)

    def create_disk(self, drive_number):
        dialog = tk.Toplevel(self.root)
        dialog.withdraw()
        dialog.title(f"Nieuw diskimage voor Drive {drive_number}")
        dialog.transient(self.root)
        dialog.resizable(False, False)

        ttk.Label(dialog, text="Filename:").grid(row=0, column=0, sticky="w", padx=8, pady=5)
        filename_var = tk.StringVar()
        filename_entry = ttk.Entry(dialog, textvariable=filename_var, width=40)
        filename_entry.grid(row=0, column=1, padx=8, pady=5)

        ttk.Button(dialog, image=self.floppy_image, command=lambda: filename_var.set(
            filedialog.asksaveasfilename(title="Nieuw diskimage",
                                         defaultextension=".dsk",
                                         filetypes=[("Disk image", "*.dsk"), ("Alle bestanden", "*.*")])
        )).grid(row=0, column=2, padx=8, pady=5)

        ttk.Label(dialog, text="Tracks:").grid(row=1, column=0, sticky="w", padx=8, pady=5)
        tracks_var = tk.StringVar(value="40")
        ttk.Combobox(dialog, textvariable=tracks_var, values=["35", "40", "80"],
                     state="readonly", width=12).grid(row=1, column=1, sticky="w", padx=8)

        ttk.Label(dialog, text="Sides:").grid(row=2, column=0, sticky="w", padx=8, pady=5)
        sides_var = tk.StringVar(value="DS")
        ttk.Combobox(dialog, textvariable=sides_var, values=["SS", "DS"],
                     state="readonly", width=12).grid(row=2, column=1, sticky="w", padx=8)
        dialog.bind("<Escape>", lambda e: dialog.destroy())

        def create():
            filename = filename_var.get().strip()
            if not filename:
                messagebox.showerror("Fout", "Selecteer eerst een filename.", parent=dialog)
                return
            try:
                vdrive.create_disk_image([filename, tracks_var.get(), sides_var.get()])
                self.set_drive_disk(drive_number, filename)
                dialog.destroy()
            except (OSError, ValueError) as error:
                messagebox.showerror("Fout", str(error), parent=dialog)

        ttk.Button(dialog, text="Aanmaken", command=create).grid(row=3, column=1, sticky="e", padx=8, pady=8)
        ttk.Button(dialog, text="Annuleren", command=dialog.destroy).grid(row=3, column=2, padx=8, pady=8)

        dialog.update_idletasks()
        x = max(0, self.root.winfo_x() + (self.root.winfo_width() - dialog.winfo_reqwidth()) // 2)
        y = max(0, self.root.winfo_y() + (self.root.winfo_height() - dialog.winfo_reqheight()) // 2)
        dialog.geometry(f"+{x}+{y}")
        dialog.deiconify()

    def setup_logging(self):
        self.log_queue = queue.SimpleQueue()
        handler = QueueHandler(self.log_queue)
        handler.setFormatter(logging.Formatter("[%(levelname)-7s] %(message)s"))
        vdrive.logger.handlers.clear()
        vdrive.logger.addHandler(handler)
        vdrive.logger.propagate = False
        self.poll_log_queue()

    def poll_log_queue(self):
        while not self.status_queue.empty():
            callback, args = self.status_queue.get_nowait()
            callback(*args)
        while not self.activity_queue.empty():
            self.show_drive_activity(*self.activity_queue.get_nowait())
        if not self.log_queue.empty():
            self.log_text.configure(state="normal")
            while not self.log_queue.empty():
                message, overwrite = self.log_queue.get_nowait()
                if self.last_line_overwritable:
                    self.log_text.delete("end-2l", "end-1l")
                self.log_text.insert(tk.END, message + "\n")
                self.last_line_overwritable = overwrite
            self.log_text.see(tk.END)
            self.log_text.configure(state="disabled")
        self.root.after(50, self.poll_log_queue)

    def on_server_online(self, host, port):
        self.server_online = True
        for drive_number in range(1, len(self.drive_rows) + 1):
            self.refresh_disk_protection(drive_number)
        self.status_text_var.set(f"Online ({host}:{port})")
        self.status_dot.config(fg="#28a745")
        self.settings_frame.pack_forget()
        self.resize_without_log()

    def show_drive_activity(self, index, writing, track, side):
        if not 0 <= index < len(self.drive_rows):
            return
        row = self.drive_rows[index]
        if row["activity_timer"] is not None:
            self.root.after_cancel(row["activity_timer"])
        row["activity_led"].itemconfigure("led", fill="#d9534f" if writing else "#28a745")
        row["track_side_var"].set(f"Track: {track + 1:02d}  Side: {side}")
        self.activity_var.set(
            f"Drive {index + 1}: trk: {track + 1:02d} side: {side} {'write' if writing else 'read'}")
        row["activity_timer"] = self.root.after(300, lambda: self.reset_drive_activity(row))

    def reset_drive_activity(self, row):
        row["activity_led"].itemconfigure("led", fill="")
        row["activity_timer"] = None

    def clear_log(self):
        self.last_line_overwritable = False
        self.log_text.configure(state="normal")
        self.log_text.delete(1.0, tk.END)
        self.log_text.configure(state="disabled")

    def toggle_log(self):
        width = self.root.winfo_width()
        if width <= 1:
            width = 450

        if self.log_visible:
            self.log_frame.pack_forget()
            self.toggle_log_btn.config(text="▼ Toon Log")
            self.log_visible = False
            self.root.update_idletasks()
            self.root.geometry(f"{width}x{self.root.winfo_reqheight()}")
        else:
            self.log_frame.pack(fill="both", expand=True, padx=10, pady=5, before=self.status_bar)
            self.toggle_log_btn.config(text="▲ Verberg Log")
            self.log_visible = True
            self.root.geometry(f"{width}x690")

    def resize_without_log(self):
        if not self.log_visible:
            self.root.update_idletasks()
            width = self.root.winfo_width()
            self.root.geometry(f"{width if width > 1 else 450}x{self.root.winfo_reqheight()}")

    def set_controls_state(self, enabled):
        state = "normal" if enabled else "disabled"
        for widget in (self.host_combo, self.port_combo, self.log_combo, self.autostart_chk):
            widget.config(state=state)
        for row in self.drive_rows:
            row["entry"].config(state=state)
        for drive_number in range(1, len(self.drive_rows) + 1):
            self.refresh_disk_protection(drive_number)

    def update_log_level(self, event=None):
        levels = {
            "DEBUG": logging.DEBUG,
            "VERBOSE": vdrive.VERBOSE_LEVELV_NUM,
            "INFO": logging.INFO,
            "SILENT": logging.ERROR,
        }
        vdrive.logger.setLevel(levels[self.log_var.get()])

    def build_disk_arguments(self):
        disks = []
        for row in self.drive_rows:
            filename = row["path_var"].get().strip()
            if not filename:
                disks.append(None)
                continue
            geometry = self.infer_geometry(filename)
            if geometry is None:
                raise ValueError(f"Ongeldige of onbekende diskimage-geometrie: {filename}")
            tracks, sides = geometry
            side_text = "SS" if sides == 1 else "DS"
            mode = "RO" if row["readonly_var"].get() else "RW"
            disks.append([filename, str(tracks), side_text, mode])
        return disks

    def start_server(self):
        try:
            disk_arguments = self.build_disk_arguments()
        except ValueError as error:
            messagebox.showerror("Fout", str(error))
            return

        if not any(disk_arguments):
            messagebox.showerror("Fout", "Selecteer minimaal één diskimage.")
            return

        try:
            port = int(self.port_var.get().strip())
            if not 1 <= port <= 65535:
                raise ValueError
        except ValueError:
            messagebox.showerror("Ongeldige poort", "Voer een geldig poortnummer in.")
            return

        self.save_settings()
        self.update_log_level()

        args = SimpleNamespace(
            disks=disk_arguments,
            readonly=False,
            host=self.host_var.get().strip(),
            port=port,
        )

        try:
            disks = vdrive.MountedDisks(vdrive.open_disk_images(args))
        except (OSError, ValueError) as error:
            messagebox.showerror("Fout", str(error))
            return

        self.mounted_disks = disks
        vdrive.running = True
        self.set_controls_state(False)
        self.start_btn.config(state="disabled")
        self.stop_btn.config(state="normal")
        self.drive_status_var.set(f"{sum(item is not None for item in disks)} mount(s)")

        self.server_thread = threading.Thread(target=self.run_server_thread,
                                              args=(args, disks), daemon=True)
        self.server_thread.start()

    def run_server_thread(self, args, disks):
        try:
            vdrive.logger.info("*** P2000T Virtual Floppy Drive ***")
            vdrive.logger.info("Starting server with %d disk(s)", sum(disk is not None for disk in disks))
            vdrive.server(
                args, disks,
                lambda *activity: self.activity_queue.put(activity),
                lambda *address: self.status_queue.put((self.on_server_online, address)),
            )
        except Exception as error:
            vdrive.logger.exception(f"Server fout: {error}")
        finally:
            self.status_queue.put((self.on_server_stopped, ()))

    def stop_server(self):
        vdrive.logger.info("Server wordt gestopt...")
        vdrive.running = False

    def on_server_stopped(self):
        self.server_online = False
        self.mounted_disks = None
        if not self.settings_frame.winfo_manager():
            before = self.log_frame if self.log_visible else self.status_bar
            self.settings_frame.pack(fill="x", padx=10, pady=5, before=before)
            self.resize_without_log()
        self.set_controls_state(True)
        self.start_btn.config(state="normal")
        self.stop_btn.config(state="disabled")
        self.status_dot.config(fg="#d9534f")
        self.status_text_var.set("Server gestopt")
        self.activity_var.set("Offline")
        vdrive.logger.info("Server is gestopt.")

    def load_settings(self):
        if not os.path.exists(CONFIG_FILE):
            return
        try:
            with open(CONFIG_FILE, "r", encoding="utf-8") as config_file:
                data = json.load(config_file)

            if data.get("host") in self.host_combo["values"]:
                self.host_var.set(data["host"])
            if data.get("port"):
                self.port_var.set(str(data["port"]))
            if data.get("log_level") in self.log_combo["values"]:
                self.log_var.set(data["log_level"])
            self.autostart_var.set(bool(data.get("autostart", False)))

            if data.get("log_visible") is False and self.log_visible:
                self.toggle_log()

            drives = data.get("drives", [])
            for drive_number, drive_data in enumerate(drives[:4], start=1):
                row = self.drive_rows[drive_number - 1]
                row["user_readonly"] = bool(drive_data.get("readonly", False))
                filename = drive_data.get("filename", "")
                if filename:
                    self.set_drive_disk(drive_number, filename)
                else:
                    self.refresh_disk_protection(drive_number)
        except Exception as error:
            vdrive.logger.warning(f"Kon instellingen niet laden: {error}")

    def save_settings(self):
        data = {
            "host": self.host_var.get().strip(),
            "port": self.port_var.get().strip(),
            "log_level": self.log_var.get(),
            "log_visible": self.log_visible,
            "autostart": self.autostart_var.get(),
            "drives": [
                {
                    "filename": row["path_var"].get().strip(),
                    "readonly": row["user_readonly"],
                }
                for row in self.drive_rows
            ],
        }
        try:
            with open(CONFIG_FILE, "w", encoding="utf-8") as config_file:
                json.dump(data, config_file, indent=4)
        except Exception as error:
            vdrive.logger.warning(f"Kon instellingen niet opslaan: {error}")


def main():
    root = tk.Tk()
    app = P2000VDriveGUI(root)

    def on_closing():
        app.save_settings()
        vdrive.running = False
        root.destroy()

    root.protocol("WM_DELETE_WINDOW", on_closing)

    try:
        root.mainloop()
    except KeyboardInterrupt:
        on_closing()


if __name__ == "__main__":
    main()
