# pyright: reportUndefinedVariable=false
import glob
import os
import subprocess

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
