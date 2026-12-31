from pathlib import Path


def update_rom_checksum(image: bytearray) -> int:
    if len(image) < 5:
        raise ValueError("ROM image is missing its five-byte header")

    payload_length = int.from_bytes(image[1:3], "little")
    payload_end = 5 + payload_length
    if payload_end > len(image):
        raise ValueError("ROM checksum length extends past the image")

    checksum = (-sum(image[5:payload_end])) & 0xFFFF
    image[3:5] = checksum.to_bytes(2, "little")

    if (checksum + sum(image[5:payload_end])) & 0xFFFF:
        raise ValueError("ROM checksum validation failed")
    return checksum


def main():
    root = Path(__file__).parent

    jws_source = root / "jwsbasic.bin"
    jws_wifi = root / "JWSBasic-wifi.bin"
    jws_patched = bytearray(jws_source.read_bytes())
    boot_stub = root / "jws-basic-hook.bin"

    if not boot_stub.exists():
        raise FileNotFoundError(f"Boot stub not found: {boot_stub}")
    
    stub = boot_stub.read_bytes()
    jws_patched[0x3EE9:0x3EE9 + len(stub)] = stub

    checksum = update_rom_checksum(jws_patched)
    jws_wifi.write_bytes(jws_patched)

    print(f"Wi-Fi JWS BASIC written to {jws_wifi} (checksum {checksum:04X}, valid)")


if __name__ == "__main__":
    main()
