# pyright: reportUndefinedVariable=false
import glob
import os
import subprocess
import sys

import generate_downloadpages as pagegenerator
Import("env")

print("--- START P2000T Z80 BUILD ---")

project_dir = env.subst("$PROJECT_SRC_DIR")

asm_dir = os.path.join(project_dir, env.GetProjectOption("custom_z80_asm_dir", "ftpclient"))
client_cas_file = os.path.join(asm_dir, "ftp-client.cas")
page_dir = os.path.join(project_dir, "m2009-emulator")
z80asm_exe = os.path.join(project_dir, "tools", "z80asm.exe")

if not os.path.exists(z80asm_exe):
    print(f"ERROR: z80asm.exe not found at {z80asm_exe}")
    print("Please download it from https://www.ticalc.org/archives/files/fileinfo/168/16866.html")
    print("Install it in the <project_dir>/tools directory.")
    env.Exit(1)

def build_cas(asm_file):
    base_name = os.path.splitext(os.path.basename(asm_file))[0]
    bin_file = os.path.join(asm_dir, f"{base_name}.bin")
    cas_file = os.path.join(asm_dir, f"{base_name}.cas")

    for output_file in (bin_file, cas_file):
        if os.path.exists(output_file):
            os.remove(output_file)

    cmd = [z80asm_exe, "-b", "-ns", "-nm", os.path.basename(asm_file)]
    print(f"Building P2000T cassette from {asm_file}...")

    result = subprocess.run(cmd, cwd=asm_dir, capture_output=True, text=True)
    if result.returncode != 0:
        print("Z80ASM ERROR:")
        print(result.stdout)
        print(result.stderr)
        env.Exit(1)

    if os.path.exists(bin_file):
        os.rename(bin_file, cas_file)
        print(f"Done! File saved as: {cas_file} ({os.path.getsize(cas_file)} bytes)")
        return cas_file

    print(f"ERROR: {base_name}.bin not created by z80asm.")
    print("STDOUT:", result.stdout)
    print("STDERR:", result.stderr)
    env.Exit(1)

asm_files = sorted(glob.glob(os.path.join(asm_dir, "*.asm")))
if not asm_files:
    print(f"ERROR: No .asm files found in {asm_dir}")
    env.Exit(1)

base_pages = {"ftp-client": 5, "ftp-senddisk": 6}
reserved_pages = set(base_pages.values())
used_pages = set()
next_base_page = 5
generated_pages = []
built_cas_files = [(asm_file, build_cas(asm_file)) for asm_file in asm_files]

print("--- GENERATE DOWNLOAD PAGES ---")
for asm_file, cas_file in built_cas_files:
    base_name = os.path.splitext(os.path.basename(asm_file))[0]
    base_page = base_pages.get(base_name)

    if base_page is None:
        while next_base_page in reserved_pages or next_base_page in used_pages:
            next_base_page += 1
        base_page = next_base_page
        used_pages.add(base_page)
        next_base_page += 1

    generated_pages.append((base_page,
        pagegenerator.build_m2009_frames(
            cas_file,
            base_page=base_page,
            output_dir=page_dir,
            cppheaderfile=True,
        )
    ))

pagegenerator.write_cpp_header(generated_pages, page_dir)

# Check if the user has clicked on 'Upload'
if env["PIOENV"] == "ftpclient" and "upload" in COMMAND_LINE_TARGETS:
    m2000_exe = r"C:\Program Files\M2000\M2000.exe"
    print(f"Start M2000 emulator with {client_cas_file}...")
    subprocess.run([m2000_exe, client_cas_file])

print("--- P2000T Z80 BUILD DONE ---")
if env["PIOENV"] == "ftpclient":
    env.Exit(0)

print("--- P2000T GENERATE VDRIVE IMAGES ---")

def cpp_byte_array(name, data):
    lines = [f"static const uint8_t {name}[] = {{"]
    for offset in range(0, len(data), 16):
        chunk = data[offset:offset + 16]
        lines.append("    " + ", ".join(f"0x{byte:02X}" for byte in chunk) + ",")
    lines.append("};")
    lines.append(f"static const size_t {name}_SIZE = sizeof({name});")
    return "\n".join(lines)

def build_z80_bin_file(asm_name, vdrive_dir):
    asm_file = os.path.join(vdrive_dir, f"{asm_name}.asm")
    if not os.path.exists(asm_file):
        print(f"Z80ASM {asm_name} NOT FOUND: {asm_file}")
        env.Exit(1)

    result = subprocess.run(
        [z80asm_exe, "-b", "-ns", "-nm", f"{asm_name}.asm"],
        cwd=vdrive_dir,
        capture_output=True,
        text=True,
    )
    if result.returncode != 0:
        print(f"Z80ASM {asm_name} ERROR:")
        print(result.stdout)
        print(result.stderr)
        env.Exit(1)

jws_basic_hook_name = "jws-basic-hook"
jws_trk0_dos_name = "jws-track-0-dos"
jws_trk1_loader_name = "jws-track-1-loader"
vdrive_dir = os.path.join(project_dir, "vdrive")

print("-- Generate JWSBasic Wifi with Hook ---")
vdrive_patch = os.path.join(vdrive_dir, "patch_jwsbasic.py")

build_z80_bin_file(jws_basic_hook_name, vdrive_dir)
data_size = os.path.getsize(os.path.join(vdrive_dir, f"{jws_basic_hook_name}.bin"))
if data_size > 384:
    print(f"ERROR: JWS BASIC HOOK is {data_size} bytes; maximum is 384")
    env.Exit(1)

if os.path.exists(vdrive_patch):
    result = subprocess.run(
        [sys.executable, vdrive_patch],
        cwd=vdrive_dir,
        capture_output=True,
        text=True,
    )
    if result.returncode != 0:
        print("VDRIVE JWS BASIC PATCH ERROR:")
        print(result.stdout)
        print(result.stderr)
        env.Exit(1)
    print("VDRIVE JWS BASIC PATCH applied.")
else:
    print("No VDRIVE JWS BASIC PATCH applied.")
    env.Exit(1)

print("-- Generate JWS DOS ---")
build_z80_bin_file(jws_trk0_dos_name, vdrive_dir)
build_z80_bin_file(jws_trk1_loader_name, vdrive_dir)

jws_trk0_dos_path = os.path.join(vdrive_dir, f"{jws_trk0_dos_name}.bin")
jws_trk1_loader_path = os.path.join(vdrive_dir, f"{jws_trk1_loader_name}.bin")
jws_trk0_dos_size = os.path.getsize(jws_trk0_dos_path)
jws_trk1_loader_size = os.path.getsize(jws_trk1_loader_path)

vdrive_files = {
    "VDRIVE_JWS_TRK0_DOS_BIN": jws_trk0_dos_path,
    "VDRIVE_JWS_TRK1_LOADER_BIN": jws_trk1_loader_path,
}

vdrive_header = os.path.join(page_dir, "vdrive_images.h")
with open(vdrive_header, "w", encoding="ascii", newline="\n") as header:
    header.write("#pragma once\n#include <stddef.h>\n#include <stdint.h>\n\n")
    for name, path in vdrive_files.items():
        if not os.path.exists(path):
            print(f"ERROR: VDRIVE image not found: {path}")
            env.Exit(1)
        with open(path, "rb") as image:
            header.write(cpp_byte_array(name, image.read()) + "\n\n")

print(f"Done! File saved as: 'vdrive_images.h'")
print("--- P2000T Z80 BUILD DONE ---")
