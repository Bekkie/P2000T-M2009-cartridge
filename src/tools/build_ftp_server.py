import os
import shutil
import subprocess
import sys

Import("env")

project_dir = env.subst("$PROJECT_DIR")
server_dir = os.path.join(project_dir, "src", "test-server")
entry_point = os.path.join(server_dir, "P2000ftpserver.py")


if sys.platform == "win32":
    platform_name = "windows"
    launcher = shutil.which("py")
    python_command = [launcher, "-3"] if launcher else [sys.executable]
elif sys.platform.startswith("linux"):
    platform_name = "linux"
    launcher = shutil.which("python3")
    python_command = [launcher] if launcher else [sys.executable]
else:
    raise RuntimeError("The standalone FTP server build supports Windows and Linux only.")

required_imports = "import PyInstaller, PIL, zeroconf, tkinter"
if subprocess.run(
    python_command + ["-c", required_imports],
    stdout=subprocess.DEVNULL,
    stderr=subprocess.DEVNULL,
).returncode != 0 and python_command != [sys.executable]:
    python_command = [sys.executable]

if subprocess.run(
    python_command + ["-c", required_imports],
    stdout=subprocess.DEVNULL,
    stderr=subprocess.DEVNULL,
).returncode != 0:
    raise RuntimeError(
        "The selected Python must have PyInstaller, Pillow, zeroconf, and Tkinter installed."
    )

output_dir = os.path.join(project_dir, "dist", "p2000ftp-server", platform_name)
pyinstaller_dir = os.path.join(env.subst("$BUILD_DIR"), "pyinstaller")
os.makedirs(output_dir, exist_ok=True)

command = [
    *python_command,
    "-m",
    "PyInstaller",
    "--noconfirm",
    "--clean",
    "--onefile",
    "--windowed",
    "--name",
    "P2000ftp-server",
    "--distpath",
    output_dir,
    "--workpath",
    pyinstaller_dir,
    "--specpath",
    pyinstaller_dir,
    "--paths",
    server_dir,
]

for asset in ("P2000T_icon.png", "P2000T_icon.ico", "P2000RetroMedia.png", "bedstead.otf"):
    asset_path = os.path.join(server_dir, "assets", asset)
    command.extend(("--add-data", f"{asset_path}{os.pathsep}assets"))

command.append(entry_point)
subprocess.run(command, cwd=server_dir, check=True)
env.Exit(0)
