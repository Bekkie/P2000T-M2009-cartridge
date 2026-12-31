; JWS Track 1 Loader for JWS Disk System V5.0 NL
; Copyright (c) 1986 - J.W Strikkers

module jwsdos_init

;--------- I/O Ports & Memory Definitions ---------
defc    RAMDiskAddrHigh     = $95     ; RAM-disk / expansiekaart adres high-byte
defc    RAMDiskAddrLow      = $96     ; RAM-disk / expansiekaart adres low-byte
defc    RAMDiskData         = $97     ; RAM-disk / expansiekaart data poort

defc    JWSDosStart         = $E000   ; Startadres van JWS DOS in geheugen
defc    JWSDosMainEntry     = $E8FA   ; Hoofdmenu / commandoloop van JWS DOS

defc    device_hook_table = $EE51   ; should match with: jws-track-0-dos.asm 

org $F000

;--------- Hoofd-initialisatie & Systeem Setup ---------
.init_jwsdos
    ld a, $0C               ; ASCII Form Feed (scherm wissen)
    call $104A              ; Stuur karakter naar scherm (BASIC ROM)
    call $1AE1              ; Scherm/cursor reset routine (BASIC ROM)

    ld hl, device_hook_table            ; Installeer nieuwe BASIC hook/vector
    ld ($6094), hl

    ld a, ($6013)           ; Controleer systeemvlag voor cold/warm boot
    and a
    jr z, skip_mem_clear   ; Sla geheugen wissen over als vlag 0 is

    ; Wis werkgeheugen van $5800 t/m $5FFF (2048 bytes)
    ld hl, $5800
    ld bc, $07FF
    xor a
    ld (hl), a
    push hl
    pop de
    inc de
    ldir

    ld hl, $6256            ; Zet markeringsbyte 'V' ($56)
    ld (hl), $56

.skip_mem_clear
    ; Kopieer systeemtabellen / variabelen via routine $E661
    ld de, $60D0
    ld hl, $E9D3
    call $E661

    ld hl, $EDF0
    ld de, $60E9
    call $E661

    ; Initialiseer systeempointers en geheugengrenzen
    ld hl, ($60DD)
    ld ($6367), hl
    ld hl, ($60CD)
    ld ($6369), hl

    ld hl, $DFFF            ; Bovenkant beschikbaar RAM (net onder $E000)
    ld ($63B8), hl
    ld de, $0032            ; Reserveer 50 bytes stack/werkruimte
    sbc hl, de
    ld ($6258), hl

    ld a, $02
    ld ($605C), a

    ; Zoek in tabel op $623E (10 entries van 2 bytes) naar vrije/specifieke slot
    ld b, $0A
    ld de, $0005
    ld ix, $623E
.search_slot_loop
    ld l, (ix+$00)
    ld h, (ix+$01)
    call $1CFD              ; Vergelijk HL met DE (BASIC ROM)
    jr z, slot_found
    inc ix
    inc ix
    djnz search_slot_loop
    jr verify_dos_checksum

.slot_found
    ld hl, $289C            ; Vul gevonden slot met adres $289C
    ld (ix+$00), l
    ld (ix+$01), h

.verify_dos_checksum
    ld hl, checksum_params
    ld c, (hl)              ; BC = aantal te controleren bytes ($0100)
    inc hl
    ld b, (hl)
    inc hl
    ld e, (hl)              ; DE = verwachte twee-complement checksum ($FFE0)
    inc hl
    ld d, (hl)
    call check_integrity   ; Controleer integriteit van $E000-$E0FF

    ld a, $01               ; Markeer JWS DOS als geïnitialiseerd
    ld ($E017), a

    call detect_ramdisk    ; Detecteer en initialiseer optionele RAM-disk
    jp JWSDosMainEntry      ; Start JWS DOS


;--------- RAM-disk Detectie & Initialisatie ---------
.detect_ramdisk
    ld a, $01
    ld c, RAMDiskData
    out (RAMDiskAddrHigh), a
    out (RAMDiskAddrLow), a

    ; Test of RAM-disk hardware reageert op schrijven/lezen
    ld a, $11
    push af
    out (c), a              ; Schrijf $11 naar adres $0111
    out (RAMDiskAddrHigh), a
    ld a, $01
    out (RAMDiskAddrLow), a
    in a, (c)               ; Lees originele waarde van $1101 terug
    ld (temp_save), a      ; Bewaar originele byte tijdelijk
    pop af

    push af
    out (RAMDiskAddrHigh), a
    ld a, $01
    out (RAMDiskAddrLow), a
    ld a, $41               ; Schrijf testwaarde $41 ('A') naar $1101
    out (c), a
    pop af

    out (RAMDiskAddrHigh), a
    ld a, $01
    out (RAMDiskAddrLow), a
    in a, (c)               ; Lees waarde terug ter verificatie
    cp $11
    jr z, ramdisk_small     ; Bank-aliasing gedetecteerd (kleinere RAM-disk)
    cp $41
    ret nz                  ; Geen RAM-disk aanwezig, keer terug

    ; Herstel oorspronkelijke byte op $1101 en markeer grote RAM-disk
    push af
    ld a, $01
    ld ($6365), a           ; Vlag: uitgebreide RAM-disk aanwezig
    out (RAMDiskAddrHigh), a
    ld a, $11
    out (RAMDiskAddrLow), a
    ld a, (temp_save)
    out (c), a
    pop af

.ramdisk_small
    ld ($6363), a           ; Sla gedetecteerde RAM-disk grootte/type op

    ; Lees de eerste 13 bytes (handtekening) van sector $0000
    xor a
    out (RAMDiskAddrHigh), a
    out (RAMDiskAddrLow), a
    ld b, $0D
    ld hl, signature_buf
    inir                    ; Lees 13 bytes van poort $97 naar .signature_buf

    call compare_signature  ; Vergelijk met "J.W.Strikkers"
    ret z                   ; Al geformatteerd, niets meer doen

    ; Formatteer RAM-disk: schrijf handtekening "J.W.Strikkers" naar $0000
    xor a
    out (RAMDiskAddrHigh), a
    out (RAMDiskAddrLow), a
    ld b, $0D
    ld hl, dos_signature
    otir

    ; Maak lege directory-buffer van 2048 bytes op $F200-$F9FF
    xor a
    ld hl, $F200
    push hl
    ld (hl), a
    ld de, $F201
    ld bc, $07FF
    ldir
    pop hl

    ; Schrijf lege directory naar 8 pagina's (pagina $09 t/m $10) op de RAM-disk
    ld bc, $0897            ; B = 8 pagina's, C = poort $97
    ld a, $09               ; Startpagina $09
.format_dir_loop
    push bc
    push af
    ld a, $01
    out (RAMDiskAddrHigh), a
    pop af
    out (RAMDiskAddrLow), a
    ld b, $00               ; 256 bytes per pagina
    otir
    inc a
    pop bc
    djnz format_dir_loop
    ret


;--------- Vergelijk 13-byte handtekening ---------
.compare_signature
    ld b, $0D
    ld hl, dos_signature
    ld de, signature_buf
.cmp_loop
    ld a, (de)
    cp (hl)
    ret nz                  ; Ongelijk: RAM-disk is nog niet geformatteerd
    inc hl
    inc de
    djnz cmp_loop
    ret


;--------- Ongebruikte / Losse Bytes ($F12F - $F131) ---------
    defb   $02, $4A, $01


;--------- Checksum Controle Routine ---------
; Input: BC = lengte, DE = verwachte negatieve som
; Bij een ongeldige som volgt een harde reset (RST $00)
.check_integrity
    ld hl, JWSDosStart
    dec hl
.chk_loop
    ld a, b
    or c
    jr nz, chk_next_byte
    ld a, d
    or e
    ret z                   ; Som + DE == 0 -> Checksum is geldig!
    rst $00                 ; Checksum fout -> Cold reset!

.chk_next_byte
    inc hl
    ld a, (hl)
    add a, e                ; Tel byte op bij 16-bits teller DE
    jr nc, chk_no_carry
    inc d
.chk_no_carry
    ld e, a
    dec bc
    jr chk_loop


;--------- Datablokken & Buffers ($F148 - $F17F) ---------
.dos_signature
    defm "J.W.Strikkers"      ; 13 bytes ($F148 - $F154)

.signature_buf
    defb $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00, $00
                               ; 13 bytes leesbuffer ($F155 - $F161)
.temp_save
    defb $00                   ; Tijdelijke opslag tijdens RAM-disk test ($F162)

.checksum_params
    defw $0100                ; Lengte: 256 bytes ($F000 controleert $E000-$E0FF)
    defw $76D5                ; Verwachte checksum-compensatie ($76D5)
    defw $0000

.extra_data
    defb $00, $00, $00, $00, $00, $00, $00
    
