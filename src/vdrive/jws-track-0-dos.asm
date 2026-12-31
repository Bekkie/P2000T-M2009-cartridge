; JWS Track 0 DOS for JWS Disk System V5.0 NL
; Copyright (c) 1986 - J.W Strikkers

module jwsdos_v50_nl

;--------- Definities van ROM-routines, systeemvariabelen en hardware-poorten ---------
defc    MonSetInt           = $0FB7    ; Set interrupt routine
defc    MonDiskInit         = $0EE2    ; Initialize disk
defc    MonSetMotorOn       = $0F88    ; Motor on routine
defc    MonGoToTrack        = $0F7D    ; Go to track routine
defc    MonReadTrack        = $0F19    ; Read track routine
defc    MonDiskIOHeader     = $0FE8    ; Disk I/O header in ROM ($0FE8-$0FEF)
defc    MonWriteSector      = $047D    ; Write sector from memory
defc    MonReadSector       = $046A    ; Read sector into memory

defc    MonWait342ms        = $0EFF    ; Wait 342 ms routine
defc    MonWaitBC1_34ms     = $0F02    ; Wait BC * 1.34 ms routine
defc    MonEmptyHandler     = $0FD6    ; Handle empty CTC interrupt routine
defc    MonSendDriveCmd     = $0FA5    ; Send command routine
defc    MonReadIOState      = $0F62    ; Read I/O status routine
defc    MonGetFdcStatus     = $0F90    ; Read FDC status routine (7 bytes)
defc    MonDiskRecalibrate  = $0F08    ; Disk recalibrate routine -> seek track 0

; -- BASIC ROM routines
defc    RomPrintChar        = $104A     ; Print karakter in A naar scherm
defc    RomPrintCharHL      = $19A9     ; Print karakter in (HL) naar scherm
defc    RomPrintStrHL       = $1601     ; Print string in (HL) naar scherm
defc    RomWaitKey          = $104D     ; Wacht op toetsaanslag (resultaat in A)
defc    RomCursorPos        = $1A2A     ; Positioneer cursor
defc    RomClearScreen      = $1AE1     ; Wis beeldscherm
defc    RomClearLine        = $1ADD     ; Wis huidige regel
defc    RomErrorHandler     = $1C48     ; ROM foutafhandeling
defc    RomCompareHLDE      = $1CFD     ; Vergelijk 16-bits HL met DE (Z-flag bij gelijk)
defc    RomBasicWarm        = $1FC4     ; Terugkeer naar BASIC prompt
defc    RomBasicExec        = $2463     ; Hervat BASIC regeluitvoering
defc    RomBasicPrompt      = $247D     ; BASIC direct-mode prompt
defc    RomSkipSpaces       = $2833     ; Sla spaties over op (HL)
defc    RomBasicRun         = $28D4     ; Start BASIC programma
defc    RomEvalExpr         = $32E4     ; Evalueer numerieke expressie
defc    RomPrintString      = $3383     ; Print 0-terminated string op (HL)

defc    KeybufDestBuffer    = $6000     ; Buffer voor BASIC Keybuf-teksten
defc    KeybufLenAddress    = $600C     ; Eindbyte / lengte van Keybuf
defc    BootModeFlag        = $6013     ; Cold/warm boot vlag
defc    SavedStackPtr       = $608E     ; Opslag voor stackpointer
defc    BasicHookVector     = $6094     ; BASIC statement hook vector
defc    RamdiskSizeType     = $6363     ; Gedetecteerde RAM-disk grootte/type
defc    RamdiskEnabledFlag  = $6365     ; Vlag: 1 = RAM-disk actief, 0 = uit
defc    DriveNr             = $6074     
defc    DiskTrackNr         = $6075     ; Huidige track parameters
defc    DiskSector          = $6077     ; Huidige track parameters
defc    DiskCommand         = $6073     ; Disk commando ('E' = lezen, 'F' = schrijven)
defc    ProgramTransAdr     = $6030     ; Tranfer Adres van BASIC programmas
defc    ProgramStrAdr       = $6130     ; Adres van BASIC programmas
defc    ProgramStrLength    = $6132     ; Lengte van BASIC programmas

defc    CTCChn0             = $88       ; CTC channels $88-$8B
defc    CTCChn1             = $89
defc    CTCChn2             = $8A
defc    CTCChn3             = $8B
defc    FdcStatusPort       = $90       ; FDC status/selectie poort
defc    RAMDiskTrack        = $95       ; RAM-disk adres high-byte  --> track number 0-64  (depending on RAM-disk size)
defc    RAMDiskSector       = $96       ; RAM-disk adres low-byte   --> sector number 0-15
defc    RAMDiskData         = $97       ; RAM-disk data poort       --> read/write data 256 bytes auto increments

defc    SSCStatusA          = $40       ; Port for SSC status channel A (0x40) and B (0x42)
defc    SSCDataA            = $41       ; Port for SSC data channel A (0x41) and B (0x43)
defc    SSCStatusB          = $42       ; Port for SSC status channel A (0x40) and B (0x42)
defc    SSCDataB            = $43       ; Port for SSC data channel A (0x41) and B (0x43)
defc    LineControl         = $44       ; Port for phone line control
defc    SpecialCmds         = $47       ; Port for speed dial phonebook entry

defc    CurrentDrive        = $EFFE     ; Actieve drive (0 = Drive 1 / RAM-disk)
defc    DriveSidesFlag      = $EFFF     ; Enkelzijdig ('S') of Dubbelzijdig ('D')
defc    DosInitMarker       = $E017     ; Marker: 1 = $F000 hardware-init is uitgevoerd

defc    JWSIndexAdr         = $F000     ; Hardware- & RAM-disk initialisatie ($F000)
defc    JWSSideBIndexAdr    = $F800     ; JWS Side B index address

org $E000
; Byte-exact disassembly of jws-trk0_uppermem-original.bin.
; Reassemble with z80asm -b -ns -nm jws-track-0-dos.asm.
.image_start
;--------- Jump Table & Identificatie ($E000 - $E032) ---------
.dos_signature
    defb $20                              ; $E000  Herkenningsbyte voor JWS Basic Loader
    defb $00                              ; $E001
.entry_init
    jp init_dos_system                    ; $E002 [C3 4B E0]
.entry_save_ret2basic
    jp $6200                              ; $E005 [C3 00 62] ; Sprong naar werkgeheugen
.return_to_basic    
    jp RomBasicPrompt                     ; $E008 [C3 7D 24]
.entry_dir_lookup
    jp dir_command                        ; $E00B [C3 A9 E3]
.entry_read_dir
    jp cmd_catalog                        ; $E00E [C3 49 E3]
.entry_calc_free
    jp calc_free_sectors                  ; $E011 [C3 7C E2]
.entry_check_full
    jp check_dir_full                     ; $E014 [C3 81 E2]
    nop                                   ; $E017 [00]
    jp dos_error_handler                  ; $E018 [C3 B3 E1]
.entry_command_sector_rw    
    jp command_sector_rw                  ; $E01B [C3 7A EF]
.entry_drive_ctc_and_fdc
    jp drive_prep_ctc_and_fdc             ; $E01E [C3 57 EF]
.entry_fdc_init_reset    
    call command_fdc_init_reset           ; $E021 [CD 6C EF]
    ret                                   ; $E024 [C9]

    defb $B1                              ; $E025  Versie / checksum identificatiebytes
    defb $4F                              ; $E026

.entry_goto_track
    jp command_goto_track                 ; $E027 [C3 73 EF]
.entry_seek_track
    jp command_seek_track                 ; $E02A [C3 65 EF]
.entry_readIOstate
    jp command_readIOstate                ; $E02D [C3 5E EF]

.entry_error_ret2basic
    ld a,e                                ; $E030 [7B]
    ld hl,boot_copyright_data             ; $E031 [21 3E E0]
    call RomErrorHandler                  ; $E034 [CD 48 1C]
    ld sp,(SavedStackPtr)                 ; $E037 [ED 7B 8E 60]
    jp return_to_basic                    ; $E03B [C3 08 E0]

.boot_copyright_data
    defb $06                              ; $E03E 
    defb $24                              ; $E03F
    defb $45                              ; $E040
    defb $20                              ; $E041
    defb $4D                              ; $E042
    defb $22                              ; $E043
    defb $41                              ; $E044
    defb $21                              ; $E045
    defb $47                              ; $E046
    defb $25                              ; $E047
    defb $07                              ; $E048
    defb $23                              ; $E049
    defb $41                              ; $E04A

.init_dos_system
    ld (SavedStackPtr),sp                 ; $E04B [ED 73 8E 60]
    ld a,(DosInitMarker)                  ; $E04F [3A 17 E0] ; Controleer of $F000 al gedraaid heeft
    and a                                 ; $E052 [A7]
    jp z,JWSIndexAdr                      ; $E053 [CA 00 F0]
.main_menu_loop
    call RomClearScreen                   ; $E056 [CD E1 1A]
    ld hl,drive_status_text               ; $E059 [21 ED EF] ; "JWS DISK SYSTEM (c)-1986 versie 5.0 NL"
    call RomPrintString                   ; $E05C [CD 83 33]
    call drive_num_to_int                 ; $E05F [CD D6 EE]
    and a                                 ; $E062 [A7]
    jr nz,print_drive_nr                  ; $E063 [20 02]
    set 2,a                               ; $E065 [CB D7] ; Converteer drive 0 naar ASCII '4' of '1'
.print_drive_nr
    add a,$30                             ; $E067 [C6 30]
    call RomPrintChar                     ; $E069 [CD 4A 10]
    call RomCursorPos                     ; $E06C [CD 2A 1A]
    call RomClearLine                     ; $E06F [CD DD 1A]
    call RomWaitKey                       ; $E072 [CD 4D 10] ; Wacht op menutoets
    cp $8b                                ; $E075 [FE 8B] ; [Shift-2] Copy" (eerste ingang)
    call z,cmd_copy_menu                  ; $E077 [CC 0B E6]
.check_func_keys    
    cp $8c                                ; $E07A [FE 8C] ; [Shift-6] Save"
    call z,cmd_save_menu                  ; $E07C [CC 5C E1]
    cp $8d                                ; $E07F [FE 8D] ; [Shift-4] Load"
    call z,cmd_load_menu                  ; $E081 [CC 1A E2]
    cp 15                                 ; $E084 [FE 0F] ; [Ctrl-O]  Vrije diskruimte overzicht
    call z,cmd_show_index                 ; $E086 [CC 89 E2]
    cp 12                                 ; $E089 [FE 0C] ; [CLS]     Wis" (verwijder bestand)
    call z,cmd_erase_file                 ; $E08B [CC E3 E1]
    cp $82                                ; $E08E [FE 82] ; [Shift-0] Autorun (start AUTORUN.BAS)
    call z,cmd_autorun                    ; $E090 [CC 3F E9]
    cp $80                                ; $E093 [FE 80] ; [Shift-1] Directory / Zoek overzicht
    call z,cmd_catalog                    ; $E095 [CC 49 E3]
    cp $8b                                ; $E098 [FE 8B] ; [Shift-2] Copy" tussen drives
    call z,toggle_ramdisk_mode            ; $E09A [CC 06 EF]
    cp $83                                ; $E09D [FE 83] ; [Shift-3] Run" (laad en start programma)
    call z,cmd_run_program                ; $E09F [CC 29 E4]
    cp $85                                ; $E0A2 [FE 85] ; [Shift-5] Crunch J/N (disk comprimeren)
    call z,cmd_crunch                     ; $E0A4 [CC D8 E2]
    cp $10                                ; $E0A7 [FE 10]
    jr z,select_drive_type                ; $E0A9 [28 41]
    cp $13                                ; $E0AB [FE 13]
    jr z,toggle_drive_side                ; $E0AD [28 56]
    call check_digit_1_to_4               ; $E0AF [CD 1A E1]
    jr nc,set_drive_number                ; $E0B2 [30 16]
    res 5,a                               ; $E0B4 [CB AF] ; Zet kleine letter om naar hoofdletter
    cp $53                                ; $E0B6 [FE 53] ; 'S' = Single Sided
    jr z,set_single_sided                 ; $E0B8 [28 1D]
    cp $44                                ; $E0BA [FE 44] ; 'D' = Double Sided
    jr z,set_single_sided                 ; $E0BC [28 19]
    cp $52                                ; $E0BE [FE 52] ; 'R' = Ramdisk aan/uit schakelen
    jp z,toggle_ramdisk                   ; $E0C0 [CA 31 EF]
    ld sp,(SavedStackPtr)                 ; $E0C3 [ED 7B 8E 60]
    jp entry_save_ret2basic               ; $E0C7 [C3 05 E0] 

.set_drive_number
    and 15                                ; $E0CA [E6 0F]
    ld (CurrentDrive),a                   ; $E0CC [32 FE EF]
.LE0CF
    ld a,$11                              ; $E0CF [3E 11]
    call RomPrintChar                     ; $E0D1 [CD 4A 10]
    jp main_menu_loop                     ; $E0D4 [C3 56 E0]

.set_single_sided
    ld (drive_status_text+2),a            ; $E0D7 [32 EF EF]
    jr LE0CF                              ; $E0DA [18 F3]

.store_drive_params
    ld a,(hl)                             ; $E0DC [7E]
    ld (DriveSidesFlag),a                 ; $E0DD [32 FF EF]
    ld de,drive_status_text+5             ; $E0E0 [11 F2 EF]
    inc hl                                ; $E0E3 [23]
    ld a,(hl)                             ; $E0E4 [7E]
    ld (de),a                             ; $E0E5 [12]
    inc hl                                ; $E0E6 [23]
    inc de                                ; $E0E7 [13]
    ld a,(hl)                             ; $E0E8 [7E]
    ld (de),a                             ; $E0E9 [12]
    jr LE0CF                              ; $E0EA [18 E3]

;--------- Drive Parameter Selectie ($E0EC - $E127) ---------
.select_drive_type
    ld a,$29                              ; $E0EC [3E 29] 
    ld hl,DriveSidesFlag                  ; $E0EE [21 FF EF]
    cp (hl)                               ; $E0F1 [BE]
    jr c,set_param_40trks                 ; $E0F2 [38 07]
    jr z,set_param_35trks                 ; $E0F4 [28 0A]
.set_param_80trks
    ld hl,drive_param_80trks              ; $E0F6 [21 17 E1]
    jr store_drive_params                 ; $E0F9 [18 E1]
.set_param_40trks
    ld hl,drive_param_40trks              ; $E0FB [21 14 E1]
    jr store_drive_params                 ; $E0FE [18 DC]
.set_param_35trks
    ld hl,drive_param_35trks              ; $E100 [21 11 E1]
    jr store_drive_params                 ; $E103 [18 D7]
.toggle_drive_side
    ld a,$29                              ; $E105 [3E 29]
    ld hl,DriveSidesFlag                  ; $E107 [21 FF EF]
    cp (hl)                               ; $E10A [BE]
    jr c,set_param_35trks                 ; $E10B [38 F3]
    jr z,set_param_80trks                 ; $E10D [28 E7]
    jr set_param_40trks                   ; $E10F [18 EA]

.drive_param_35trks
    defb $24                              ; $E111 
    defb $33                              ; $E112
    defb $35                              ; $E113
.drive_param_40trks  
    defb $29                              ; $E114 
    defb $34                              ; $E115
    defb $30                              ; $E116y_trans_cass_hdr
.drive_param_80trks    
    defb $51                              ; $E117 
    defb $38                              ; $E118
    defb $30                              ; $E119

.check_digit_1_to_4
    cp $31                                ; $E11A [FE 31]
    ret c                                 ; $E11C [D8]
    cp $35                                ; $E11D [FE 35]
    ccf                                   ; $E11F [3F]
    ret                                   ; $E120 [C9]

.str_ext_obj
    defm "OBJ"                            ; $E121 
    defb $00                              ; $E124

;--------- Save, Load & Bestandsbeheer ($E125 - $E288) ---------
.get_obj_extention
    ld hl,str_ext_obj                     ; $E125 [21 21 E1] 
    jp LE65E                              ; $E128 [C3 5E E6]

.cmd_save_range
    call parse_basic_arg                  ; $E12B [CD ED EA]
    inc l                                 ; $E12E [2C]
    call RomEvalExpr                      ; $E12F [CD E4 32]
    ld (ProgramStrAdr),de                 ; $E132 [ED 53 30 61]
    push de                               ; $E136 [D5]
    call parse_basic_arg                  ; $E137 [CD ED EA]
    inc l                                 ; $E13A [2C]
    call RomEvalExpr                      ; $E13B [CD E4 32]
    ex de,hl                              ; $E13E [EB]
    pop de                                ; $E13F [D1]
    xor a                                 ; $E140 [AF]
    sbc hl,de                             ; $E141 [ED 52]
    inc hl                                ; $E143 [23]
    ld (ProgramStrLength),hl              ; $E144 [22 32 61]
    ld de,$7001                           ; $E147 [11 01 70]
.LE14A
    sbc hl,de                             ; $E14A [ED 52]
    ld hl,$2260                           ; $E14C [21 60 22]
    ld e,6                                ; $E14F [1E 06]
    jp nc,raise_dos_error                 ; $E151 [D2 1B EB] ; Fout: Bestand te groot
    call get_obj_extention                ; $E154 [CD 25 E1]
    call copy_hrd_to_trans_hdr            ; $E157 [CD BA EA]
    jr execute_save_file                  ; $E15A [18 16]
.cmd_save_menu
    ld hl,str_save                        ; $E15C [21 94 E5] ; Prompt: "save""
    call ask_for_input                            ; $E15F [CD 33 E4]
    ret c                                 ; $E162 [D8]
    push hl                               ; $E163 [E5]
    call load_index_tracks_from_disk      ; $E164 [CD 71 E5]
    call parse_file_name                  ; $E167 [CD A2 EA]
    pop hl                                ; $E16A [E1]
    ld a,(hl)                             ; $E16B [7E]
    and a                                 ; $E16C [A7]
    jr nz,cmd_save_range                  ; $E16D [20 BC]
    call LE181                            ; $E16F [CD 81 E1]

.execute_save_file
    call copy_hdr_from_index_entry        ; $E172 [CD 6C E4]
    jp c,save_file_2_disk                 ; $E175 [DA 38 E8]
.LE178    
    call write_file_to_disk               ; $E178 [CD 93 E1]
    call parse_index_tracks_from_disk     ; $E17B [CD 84 E5]
    jp entry_fdc_init_reset               ; $E17E [C3 21 E0]
.LE181    
    ld hl,($6405)                         ; $E181 [2A 05 64]
    ld de,($625C)                         ; $E184 [ED 5B 5C 62]
    ld ($6046),de                         ; $E188 [ED 53 46 60]
    xor a                                 ; $E18C [AF]
    sbc hl,de                             ; $E18D [ED 52]
    ld ($6044),hl                         ; $E18F [22 44 60]
    ret                                   ; $E192 [C9]
    
.write_file_to_disk
    call entry_seek_track                 ; $E193 [CD 2A E0]
    call get_index_entry                  ; $E196 [CD AC E4]
    ld hl,($6049)                         ; $E199 [2A 49 60]
    ld a,h                                ; $E19C [7C]
    or l                                  ; $E19D [B5]
    jp z,err_disk_full_entry              ; $E19E [CA FC EA]
    dec de                                ; $E1A1 [1B]
    push de                               ; $E1A2 [D5]
    pop hl                                ; $E1A3 [E1]
    add hl,bc                             ; $E1A4 [09]
    ld ($604B),hl                         ; $E1A5 [22 4B 60]
    ld a,$42                              ; $E1A8 [3E 42]
    ld ($6043),a                          ; $E1AA [32 43 60]
    call LE518                            ; $E1AD [CD 18 E5]
    jp prepare_write_fdc_cmd               ; $E1B0 [C3 41 E5]

;--------- Foutafhandeling Dispatcher ($E1B3 - $E1E2) ---------
.dos_error_handler
    ld (SavedStackPtr),sp                 ; $E1B3 [ED 73 8E 60] 
    cp 1                                  ; $E1B7 [FE 01]
    ld de,ProgramStrAdr                   ; $E1B9 [11 30 61]
    call z,copy_cassette_header           ; $E1BC [CC 34 E5]
    jp z,load_index_tracks_from_disk      ; $E1BF [CA 71 E5]
    cp 4                                  ; $E1C2 [FE 04]
    jp z,fdc_ready_clr_interupts          ; $E1C4 [CA 11 E7]
    cp 5                                  ; $E1C7 [FE 05]
    jp z,parse_next_filename              ; $E1C9 [CA 8E EA]
    cp 6                                  ; $E1CC [FE 06]
    jp z,err_syntax_or_param              ; $E1CE [CA D4 EA]
    cp 7                                  ; $E1D1 [FE 07]
    jr z,LE1E1                            ; $E1D1 [28 FC EA]
    cp 8                                  ; $E1D5 [FE 08]
    jr z,LE1E9                            ; $E1D7 [28 10]
    cp 9                                  ; $E1D9 [FE 09]
    jp z,LE299                            ; $E1DB [CA 99 E2]
    cp 4                                  ; $E1DE [FE 04]
    ret nc                                ; $E1E0 [D0]
.LE1E1
    xor a                                 ; $E1E1 [AF]
    ret                                   ; $E1E2 [C9]

;--------- Load, Wis & Crunch Commando's ($E1E3 - $E348) ---------
.cmd_erase_file
    ld hl,str_disk_wissen                 ; $E1E3 [21 E2 ED] 
    call ask_for_confirmation             ; $E1E6 [CD 7F E8]
.LE1E9
    xor a                                 ; $E1E9 [AF]
    ld hl,JWSIndexAdr                     ; $E1EA [21 00 F0]
    ld (hl),a                             ; $E1ED [77]
    push hl                               ; $E1EE [E5]
    pop de                                ; $E1EF [D1]
    inc de                                ; $E1F0 [13]
    ld bc,$fff                            ; $E1F1 [01 FF 0F]
    ldir                                  ; $E1F4 [ED B0]
    call entry_drive_ctc_and_fdc          ; $E1F6 [CD 1E E0]
    call entry_seek_track                  ; $E1F9 [CD 2A E0]
    call parse_index_tracks_from_disk     ; $E1FC [CD 84 E5]
    jp entry_fdc_init_reset               ; $E1FF [C3 21 E0]

.cmd_delete_exec
    call parse_basic_arg                  ; $E202 [CD ED EA]
    inc l                                 ; $E205 [2C]
    call RomEvalExpr                      ; $E206 [CD E4 32]
    push de                               ; $E209 [D5]
    call get_obj_extention                ; $E20A [CD 25 E1]
    call calc_load_address                ; $E20D [CD 50 E2]
    pop de                                ; $E210 [D1]
    ld ($6046),de                         ; $E211 [ED 53 46 60]
    call load_file_blocks                 ; $E215 [CD 6E E2]
    jr LE265                              ; $E218 [18 4B]

.cmd_load_menu
    ld hl,str_load                        ; $E21A [21 9B E5] ; Prompt: "load""
.LE21D    
    call ask_for_input                    ; $E21D [CD 33 E4]
    ret c                                 ; $E220 [D8]
    push hl                               ; $E221 [E5]
    call load_index_tracks_from_disk      ; $E222 [CD 71 E5]
    call parse_file_name                  ; $E225 [CD A2 EA]
    pop hl                                ; $E228 [E1]
    ld a,(hl)                             ; $E229 [7E]
    and a                                 ; $E22A [A7]
    jr nz,cmd_delete_exec                 ; $E22B [20 D5]
.LE22D    
    call calc_load_address                ; $E22D [CD 50 E2]
.LE230    
    ld hl,($625C)                         ; $E230 [2A 5C 62]
    ld ($6046),hl                         ; $E233 [22 46 60]
    call verify_load_bounds               ; $E236 [CD 5B E2]
    ld de,($6046)                         ; $E239 [ED 5B 46 60]
    push de                               ; $E23D [D5]
    call $25FB                            ; $E23E [CD FB 25]
    pop de                                ; $E241 [D1]
    ld hl,($6044)                         ; $E242 [2A 44 60]
    add hl,de                             ; $E245 [19]
.LE246    
    ld ($6405),hl                         ; $E246 [22 05 64]
    ld ($6407),hl                         ; $E249 [22 07 64]
    ld ($6409),hl                         ; $E24C [22 09 64]
    ret                                   ; $E24F [C9]

.calc_load_address
    call copy_hdr_from_index_entry        ; $E250 [CD 6C E4]
    jr nc,LE29C                           ; $E253 [30 47]
    push ix                               ; $E255 [DD E5]
    pop hl                                ; $E257 [E1]
    jp copy_trans_2cass_hdr               ; $E258 [C3 3D E3]
    
.verify_load_bounds
    call load_file_blocks                 ; $E25B [CD 6E E2]
    ex de,hl                              ; $E25E [EB]
    ld hl,($6258)                         ; $E25F [2A 58 62]
    xor a                                 ; $E262 [AF]
    sbc hl,de                             ; $E263 [ED 52]
.LE265
    jp c,err_out_of_memory                ; $E265 [DA 03 EB]
.prep_save_fdc_cmd
    call prepare_read_fdc_cmd             ; $E268 [CD 3D E5]
.LE26B
    jp entry_fdc_init_reset               ; $E26B [C3 21 E0]
.load_file_blocks
    ld hl,$32                             ; $E26E [21 32 00]
    ld de,($6046)                         ; $E271 [ED 5B 46 60]
    add hl,de                             ; $E275 [19]
    ld de,($6044)                         ; $E276 [ED 5B 44 60]
    add hl,de                             ; $E27A [19]
    ret                                   ; $E27B [C9]
    
.calc_free_sectors
    call entry_drive_ctc_and_fdc          ; $E27C [CD 1E E0]
    jr prep_save_fdc_cmd                  ; $E27F [18 E7]

.check_dir_full
    call entry_drive_ctc_and_fdc          ; $E281 [CD 1E E0]
    call prepare_write_fdc_cmd            ; $E284 [CD 41 E5]
    jr LE26B                              ; $E287 [18 E2]

.cmd_show_index
    ld hl,str_wis                         ; $E289 [21 A2 E5] ; Prompt: "wis""
    call ask_for_input                    ; $E28C [CD 33 E4]
    ret c                                 ; $E28F [D8]
.LE290    
    call load_index_tracks_from_disk      ; $E290 [CD 71 E5]
    call entry_seek_track                 ; $E293 [CD 2A E0]
    call parse_file_name                  ; $E296 [CD A2 EA]
.LE299    
    call copy_hdr_from_index_entry        ; $E299 [CD 6C E4]
.LE29C
    jp nc,err_file_exists                 ; $E29C [D2 0A EB]
    call delete_dir_entry_sub             ; $E29F [CD A7 E2]
    call parse_index_tracks_from_disk     ; $E2A2 [CD 84 E5]
    jr LE26B                              ; $E2A5 [18 C4]

.delete_dir_entry_sub
    push ix                               ; $E2A7 [DD E5]
    ld hl,$20                             ; $E2A9 [21 20 00]
    pop de                                ; $E2AC [D1]
    add hl,de                             ; $E2AD [19]
    ex de,hl                              ; $E2AE [EB]
    push ix                               ; $E2AF [DD E5]
    pop bc                                ; $E2B1 [C1]
    ld hl,JWSSideBIndexAdr                ; $E2B2 [21 00 F8]
    call RomCompareHLDE                   ; $E2B5 [CD FD 1C]
    jr nc,del_shift_loop                  ; $E2B8 [30 03]
    ld hl,0                               ; $E2BA [21 00 00]
.del_shift_loop
    dec hl                                ; $E2BD [2B]
.LE2BE
    call RomCompareHLDE                   ; $E2BE [CD FD 1C]
    ld a,(de)                             ; $E2C1 [1A]
    ld (bc),a                             ; $E2C2 [02]
    ret z                                 ; $E2C3 [C8]
    inc bc                                ; $E2C4 [03]
    inc de                                ; $E2C5 [13]
    jr LE2BE                              ; $E2C6 [18 F6]

.cmd_crunch_menu
    call calc_load_address                ; $E2C8 [CD 50 E2]
    call dir_command_other_loaddr         ; $E2CB [CD AC E3]
    ld hl,$6547                           ; $E2CE [21 47 65]
    ld ($6046),hl                         ; $E2D1 [22 46 60]
    call prepare_read_fdc_cmd             ; $E2D4 [CD 3D E5]
    ret                                   ; $E2D7 [C9]

.cmd_crunch    
    ld hl,str_crunch                      ; $E2D8 [21 68 E8]
    call ask_for_confirmation             ; $E2DB [CD 7F E8]
    call RomClearScreen                   ; $E2DE [CD E1 1A]
    call LE89F                            ; $E2E1 [CD 9F E8]
    call $11E6                            ; $E2E4 [CD E6 11]
    ld sp,$61FF                           ; $E2E7 [31 FF 61]
    call load_index_tracks_from_disk      ; $E2EA [CD 71 E5]
    ld a,1                                ; $E2ED [3E 01]
    ld ($6364),a                          ; $E2EF [32 64 63]
    ld hl,1                               ; $E2F2 [21 01 00]
    ld ($6044),hl                         ; $E2F5 [22 44 60]
    call get_index_entry                  ; $E2F8 [CD AC E4]
    push iy                               ; $E2FB [FD E5]
    pop hl                                ; $E2FD [E1]
.LE2FE
    push hl                               ; $E2FE [E5]
    ld a,(hl)                             ; $E2FF [7E]
    and a                                 ; $E300 [A7]
    jr z,LE32C                            ; $E301 [28 29]
    call copy_trans_2cass_hdr             ; $E303 [CD 3D E3]
    call cmd_crunch_menu                  ; $E306 [CD C8 E2]
    call copy_hdr_from_index_entry        ; $E309 [CD 6C E4]
    call delete_dir_entry_sub             ; $E30C [CD A7 E2]
    call write_file_to_disk               ; $E30F [CD 93 E1]
    ld a,($6048)                          ; $E312 [3A 48 60]
    push af                               ; $E315 [F5]
    call parse_index_tracks_from_disk     ; $E316 [CD 84 E5]
    pop af                                ; $E319 [F1]
    pop ix                                ; $E31A [DD E1]
    push ix                               ; $E31C [DD E5]
    defm "_"                              ; $E31E  Einde tabel
    ld a,(ix+$18)                         ; $E31F [DD 7E 18]
    pop hl                                ; $E322 [E1]
    xor e                                 ; $E323 [AB]
    jr nz,LE2FE                           ; $E324 [20 D8]
    ld de,$20                             ; $E326 [11 20 00]
    add hl,de                             ; $E329 [19]
    jr LE2FE                              ; $E32A [18 D2]

.LE32C
    pop de                                ; $E32C [D1]
    call is_current_ram_drive             ; $E32D [CD E8 EE]
    jr z,LE33A                            ; $E330 [28 08]

    ld hl,JWSSideBIndexAdr                ; $E332 [21 00 F8]
    ld a,d                                ; $E335 [7A]
    bit 3,a                               ; $E336 [CB 5F]
    jr z,LE2FE                            ; $E338 [28 C4]
.LE33A
    jp LE62C                              ; $E33A [C3 2C E6]

.copy_trans_2cass_hdr
    ld de,ProgramTransAdr                 ; $E33D [11 30 60]
    call copy_header                      ; $E340 [CD 37 E5]
    ld hl,ProgramTransAdr                 ; $E343 [21 30 60]
    ld a,(hl)                             ; $E346 [7E]
    and a                                 ; $E347 [A7]
    ret                                   ; $E348 [C9]

;--------- Catalogus & Vrije Ruimte Overzicht ($E349 - $E428) ---------
.cmd_catalog
    call $11EC                            ; $E349 [CD EC 11] 
    call RomClearScreen                   ; $E34C [CD E1 1A]
.print_inhoud    
    ld hl,$1488                           ; $E34F [21 88 14]  "Inhoud" string
    call RomPrintString                   ; $E352 [CD 83 33]
    ld hl,0                               ; $E355 [21 00 00]
    ld ($636F),hl                         ; $E358 [22 6F 63]
    call load_index_tracks_from_disk      ; $E35B [CD 71 E5]
    call entry_fdc_init_reset             ; $E35E [CD 21 E0]
    call is_current_ram_drive             ; $E361 [CD E8 EE]
    jr   z,LE374                          ; $E364 [28 0E]

    ld hl,str_kant                        ; $E366 [21 97 E8]
    call RomPrintString                   ; $E369 [CD 83 33]
    ld a,$31                              ; $E36C [3E 31]
    call RomPrintChar                     ; $E36E [CD 4A 10]
    call RomCursorPos                     ; $E371 [CD 2A 1A]
.LE374
    ld hl,JWSIndexAdr                     ; $E374 [21 00 F0]
.LE377
    push hl                               ; $E377 [E5]
    call copy_trans_2cass_hdr             ; $E378 [CD 3D E3]
    jr  z,LE387                           ; $E37B [28 0A]
    call dir_command_other_loaddr         ; $E37D [CD AC E3]
    ld de,$20                             ; $E380 [11 20 00]
    pop hl                                ; $E383 [E1]
    add hl,de                             ; $E384 [19]
    jr LE377                              ; $E385 [18 F0]
.LE387
    call sectors_loop                     ; $E387 [CD E3 E3]
    pop hl                                ; $E38A [E1]
    call is_current_ram_drive             ; $E38B [CD E8 EE]
    ret z                                 ; $E38E [C8]
    ex de,hl                              ; $E38F [EB]
    ld hl,JWSSideBIndexAdr                ; $E390 [21 00 F8]
    ld a,d                                ; $E393 [7A]
    bit 3,a                               ; $E394 [CB 5F]
    ret nz                                ; $E396 [C0]
    push hl                               ; $E397 [E5]
    ld hl,str_kant                        ; $E398 [21 97 E8]
    call RomPrintString                   ; $E39B [CD 83 33]
    ld a,$32                              ; $E39E [3E 32]
    call RomPrintChar                     ; $E3A0 [CD 4A 10]
    call RomCursorPos                     ; $E3A3 [CD 2A 1A]
    pop hl                                ; $E3A6 [E1]
    jr LE377

.dir_command
    ld hl,ProgramTransAdr                 ; $E3A9 [21 30 60]
.dir_command_other_loaddr   
    ld a,$82                              ; $E3AC [3E 82]
.cat_summary
    ld b,$11                              ; $E3AE [06 11]
    call $162B                            ; $E3B0 [CD 2B 16]
    ld a,$82                              ; $E3B3 [3E 82]
    ld b,4                                ; $E3B5 [06 04]
    call $162B                            ; $E3B7 [CD 2B 16]
.show_disk_space
    ld a,$86                              ; $E3BA [3E 86]
    call RomPrintCharHL                   ; $E3BC [CD A9 19]
    ld a,(hl)                             ; $E3BF [7E]
    call RomPrintCharHL                   ; $E3C0 [CD A9 19]
    call get_number_of_blocks_for_file    ; $E3C3 [CD FC EE]
    ld l,a                                ; $E3C6 [6F]
    ld h,0                                ; $E3C7 [26 00]
    push hl                               ; $E3C9 [E5]
    ld de,($636F)                         ; $E3CA [ED 5B 6F 63]
    add hl,de                             ; $E3CE [19]
    ld ($636F),hl                         ; $E3CF [22 6F 63]
    pop hl                                ; $E3D2 [E1]
    call RomPrintStrHL                    ; $E3D3 [CD 01 16]
    ld hl,RomCursorPos                    ; $E3D6 [21 2A 1A]
    push hl                               ; $E3D9 [E5]
    ld hl,($6044)                         ; $E3DA [2A 44 60]
    call RomPrintStrHL                    ; $E3DD [CD 01 16]
    jp $1918                              ; $E3E0 [C3 18 19]

.sectors_loop   
    ld b,$11                              ; $E3E3 [06 11]
.count_sectors_loop
    ld a,$20                              ; $E3E5 [3E 20]
.LE3E7
    call RomPrintChar                     ; $E3E7 [CD 4A 10]
    djnz LE3E7                            ; $E3EA [10 FB]

    ld a,$82                              ; $E3EC [3E 82]
    call RomPrintCharHL                   ; $E3EE [CD A9 19]
    call ram_drive_handling               ; $E3F1 [CD B4 EE]
    xor a                                 ; $E3F4 [AF]
    ld de,($636F)                         ; $E3F5 [ED 5B 6F 63]
    sbc hl,de                             ; $E3F9 [ED 52]
    ld de,$21                             ; $E3FB [11 21 00]
    sbc hl,de                             ; $E3FE [ED 52]
    push hl                               ; $E400 [E5]
    ld a,h                                ; $E401 [7C]
    or l                                  ; $E402 [B5]
    jr nz,LE40A                           ; $E403 [20 05]
    ld hl,str_vol                         ; $E405 [21 25 E4]
    jr LE40D                              ; $E408 [18 03]

.LE40A
    ld hl,str_vrij                        ; $E40A [21 20 E4]
.LE40D
    call RomPrintString                   ; $E40D [CD 83 33]
    ld a,$86                              ; $E410 [3E 86]
    call RomPrintCharHL                   ; $E412 [CD A9 19]
    pop hl                                ; $E415 [E1]
    call RomPrintStrHL                    ; $E416 [CD 01 16]
    ld hl,0                               ; $E419 [21 00 00]
    ld ($636F),hl                         ; $E41C [22 6F 63]
    ret                                   ; $E41F [C9]

;--------- Tekstlabels & Directory Routines ($E420 - $E60A) ---------
.str_vrij
    defm "vrij"                           ; $E420 
    defb $00                              ; $E424

.str_vol
    defm "vol"                            ; $E425 
    defb $00                              ; $E428

.cmd_run_program
    ld hl,str_run                         ; $E429 [21 11 E8]
    call LE21D                            ; $E42C [CD 1D E2]
    ret c                                 ; $E42F [D8]
    jp RomBasicRun                        ; $E430 [C3 D4 28]

.ask_for_input
    call RomPrintString                   ; $E433 [CD 83 33]
    ld hl,(BasicHookVector)               ; $E436 [2A 94 60]
    push hl                               ; $E439 [E5]
    ld hl,jws_basic_hook                  ; $E43A [21 B6 E5]
    ld (BasicHookVector),hl               ; $E43D [22 94 60]
    call $1911                            ; $E440 [CD 11 19]
    pop hl                                ; $E443 [E1]
    ld (BasicHookVector),hl               ; $E444 [22 94 60]
    ret c                                 ; $E447 [D8]
    ld a,$22                              ; $E448 [3E 22]
    ld hl,$6260                           ; $E44A [21 60 62]
    ld (hl),a                             ; $E44D [77]
    call process_input                    ; $E44E [CD 54 E4]
    scf                                   ; $E451 [37]
    ccf                                   ; $E452 [3F]
    ret                                   ; $E453 [C9]

  .process_input  
    call $2651                            ; $E454 [CD 51 26]
    push hl                               ; $E457 [E5]
    ld hl,LE463                           ; $E458 [21 63 E4]
    ld ($60CD),hl                         ; $E45B [22 CD 60]
    pop hl                                ; $E45E [E1]
    inc hl                                ; $E45F [23]
    call $4E5D                            ; $E460 [CD 5D 4E]
.LE463    
    push hl                               ; $E463 [E5]
    ld hl,$16F0                           ; $E464 [21 F0 16]
    ld ($60CD),hl                         ; $E467 [22 CD 60]
    pop hl                                ; $E46A [E1]
    ret                                   ; $E46B [C9]

.copy_hdr_from_index_entry
    ld ix,JWSIndexAdr                     ; $E46C [DD 21 00 F0]
.LE470
    push ix                               ; $E470 [DD E5]
    ld b,$13                              ; $E472 [06 13]
    ld hl,ProgramTransAdr                 ; $E474 [21 30 60]
.LE477
    ld a,(ix+$00)                         ; $E477 [DD 7E 00]
    and a                                 ; $E47A [A7]
    jr z,LE497                            ; $E47B [28 1A]
    cp (hl)                               ; $E47D [BE]
    jr z,LE489                            ; $E47E [28 09]
    pop ix                                ; $E480 [DD E1]
    ld de,$20                             ; $E482 [11 20 00]
    add ix,de                             ; $E485 [DD 19]
    jr LE470                              ; $E487 [18 E7]

.LE489
    inc ix                                ; $E489 [DD 23]
    inc hl                                ; $E48B [23]
    ld a,(hl)                             ; $E48C [7E]
    cp $2a                                ; $E48D [FE 2A]
    jr z,LE493                            ; $E48F [28 02]
    djnz LE477                            ; $E491 [10 E4]

.LE493
    scf                                   ; $E493 [37]
    pop ix                                ; $E494 [DD E1]
    ret                                   ; $E496 [C9]

.LE497
    pop ix                                ; $E497 [DD E1]
    call is_current_ram_drive             ; $E499 [CD E8 EE]
    jr  z,LE4AA                           ; $E49C [28 0C]
    push ix                               ; $E49E [DD E5]
    ld ix,JWSSideBIndexAdr                ; $E4A0 [DD 21 00 F8]
    pop de                                ; $E4A4 [D1]
    ld a,d                                ; $E4A5 [7A]
    bit 3,a                               ; $E4A6 [CB 5F]
    jr  z,LE470                           ; $E4A8 [28 C6]
.LE4AA
    xor a                                 ; $E4AA [AF]
    ret                                   ; $E4AB [C9]

.get_index_entry    
    ld iy,JWSIndexAdr                     ; $E4AC [FD 21 00 F0]
    ld b,0                                ; $E4B0 [06 00]
    call get_number_of_blocks_for_file    ; $E4B2 [CD FC EE]
    ld c,a                                ; $E4B5 [4F]
    xor a                                 ; $E4B6 [AF]
    ld ($6048),a                          ; $E4B7 [32 48 60]
    ld a,($F7C0)                          ; $E4BA [3A C0 F7]
    and a                                 ; $E4BD [A7]
    jr nz,LE4F8                           ; $E4BE [20 38]
    xor a                                 ; $E4C0 [AF]
.LE4C1
    ld ($6048),a                          ; $E4C1 [32 48 60]
    ld de,$20                             ; $E4C4 [11 20 00]
    jr LE4CF                              ; $E4C7 [18 06]
.LE4C9
    ld e,(ix+$1b)                         ; $E4C9 [DD 5E 1B]
    ld d,(ix+$1c)                         ; $E4CC [DD 56 1C]
.LE4CF
    inc de                                ; $E4CF [13]
    ld l,(iy+$19)                         ; $E4D0 [FD 6E 19]
    ld h,(iy+$1a)                         ; $E4D3 [FD 66 1A]
    ld a,h                                ; $E4D6 [7C]
    or l                                  ; $E4D7 [B5]
    jr nz,LE4E6                           ; $E4D8 [20 0C]
    call ram_drive_handling               ; $E4DA [CD B4 EE]
    xor a                                 ; $E4DD [AF]
    sbc hl,de                             ; $E4DE [ED 52]
    sbc hl,bc                             ; $E4E0 [ED 42]
    jr nc,LE513                           ; $E4E2 [30 2F]
    jr LE4F8                              ; $E4E4 [18 12]
.LE4E6
    xor a                                 ; $E4E6 [AF]
    sbc hl,de                             ; $E4E7 [ED 52]
    sbc hl,bc                             ; $E4E9 [ED 42]
    jr nc,LE513                           ; $E4EB [30 26]
    push iy                               ; $E4ED [FD E5]
    pop ix                                ; $E4EF [DD E1]
    ld de,$20                             ; $E4F1 [11 20 00]
    add iy,de                             ; $E4F4 [FD 19]
    jr LE4C9                              ; $E4F6 [18 D1]
.LE4F8
    call is_current_ram_drive             ; $E4F8 [CD E8 EE]
    jr z,LE510                            ; $E4FB [28 13]
    ld a,($FFC0)                          ; $E4FD [3A C0 FF]
    and a                                 ; $E500 [A7]
    jr nz,LE510                           ; $E501 [20 0D]
    ld a,($6048)                          ; $E503 [3A 48 60]
    and a                                 ; $E506 [A7]
    jr nz,LE510                           ; $E507 [20 07]
    inc a                                 ; $E509 [3C]
    ld iy,JWSSideBIndexAdr                ; $E50A [FD 21 00 F8]
    jr LE4C1                              ; $E50E [18 B1]
.LE510
    ld de,0                               ; $E510 [11 00 00]
.LE513
    ld ($6049),de                         ; $E513 [ED 53 49 60]
    ret                                   ; $E517 [C9]

.LE518    
    ld a,($6048)                          ; $E518 [3A 48 60]
    and a                                 ; $E51B [A7]
    jr z,LE523                            ; $E51C [28 05]
    ld bc,$FFFF                           ; $E51E [01 FF FF]
    jr LE526                              ; $E521 [18 03]
.LE523
    ld bc,$F7FF                           ; $E523 [01 FF F7]
.LE526
    push bc                               ; $E526 [C5]
    pop hl                                ; $E527 [E1]
    ld de,$20                             ; $E528 [11 20 00]
    xor a                                 ; $E52B [AF]
    sbc hl,de                             ; $E52C [ED 52]
    push iy                               ; $E52E [FD E5]
    pop de                                ; $E530 [D1]
    call $1C5A                            ; $E531 [CD 5A 1C]

.copy_cassette_header
    ld hl,ProgramTransAdr                 ; $E534 [21 30 60]
.copy_header    
    ld bc,$20                             ; $E537 [01 20 00]
    ldir                                  ; $E53A [ED B0]
    ret                                   ; $E53C [C9]

.prepare_read_fdc_cmd
    ld a,$46                              ; $E53D [3E 46]
    jr LE543                              ; $E53F [18 02]
.prepare_write_fdc_cmd
    ld a,$45                              ; $E541 [3E 45]
.LE543
    ld (DiskCommand),a                    ; $E543 [32 73 60]
    jp LE772                              ; $E546 [C3 72 E7]

.prepare_index_load
    ld hl,$800                            ; $E549 [21 00 08]
    ld ($6044),hl                         ; $E54C [22 44 60]
    ld h,$f0                              ; $E54F [26 F0]
    ld ($6046),hl                         ; $E551 [22 46 60]
    ld hl,$19                             ; $E554 [21 19 00]
    ld ($6049),hl                         ; $E557 [22 49 60]
    xor a                                 ; $E55A [AF]
    ld ($6048),a                          ; $E55B [32 48 60]
    ret                                   ; $E55E [C9]

.set_index_side_b    
    ld hl,JWSSideBIndexAdr                ; $E55F [21 00 F8]
    ld ($6046),hl                         ; $E562 [22 46 60]
    ld hl,$11                             ; $E565 [21 11 00]
    ld ($6049),hl                         ; $E568 [22 49 60]
    ld a,1                                ; $E56B [3E 01]
    ld ($6048),a                          ; $E56D [32 48 60]
    ret                                   ; $E570 [C9]

.load_index_tracks_from_disk
    call entry_drive_ctc_and_fdc          ; $E571 [CD 1E E0]
.entry_prep_index_load    
    call prepare_index_load               ; $E574 [CD 49 E5]
    call prepare_read_fdc_cmd             ; $E577 [CD 3D E5]
    call is_current_ram_drive             ; $E57A [CD E8 EE]
    ret z                                 ; $E57D [C8]
    call set_index_side_b                 ; $E57E [CD 5F E5]
    jp prepare_read_fdc_cmd               ; $E581 [C3 3D E5]

.parse_index_tracks_from_disk
    call prepare_index_load               ; $E584 [CD 49 E5]
    call prepare_write_fdc_cmd             ; $E587 [CD 41 E5]
    call is_current_ram_drive             ; $E58A [CD E8 EE]
    ret z                                 ; $E58D [C8]
    call set_index_side_b                 ; $E58E [CD 5F E5]
    jp prepare_write_fdc_cmd               ; $E591 [C3 41 E5]

.str_save
    defb $1D                              ; $E594 
    defm "save"                           ; $E595
    defb $22                              ; $E599
    defb $00                              ; $E59A

.str_load    
    defb $1D                              ; $E59B 
    defm "load"                           ; $E59C
    defb $22                              ; $E5A0
    defb $00                              ; $E5A1

.str_wis    
    defb $1D                              ; $E5A2 
    defm "wis"                            ; $E5A3
    defb $22                              ; $E5A6
    defb $00                              ; $E5A7

.str_disk_dir_vol
    defm "disk/dir. vol"                  ; $E5A8
    defb $00                              ; $E5B5

.jws_basic_hook    
    dec b                                 ; $E5B6 [05]
    jr nz,LE5C0                           ; $E5B7 [20 07]
    ld (hl),b                             ; $E5B9 [70]
    rlca                                  ; $E5BA [07]
    ld l,b                                ; $E5BB [68]
    rlca                                  ; $E5BC [07]
    ex af,af'                             ; $E5BD [08]
    rlca                                  ; $E5BE [07]
    ld a,b                                ; $E5BF [78]
.LE5C0
    rlca                                  ; $E5C0 [07]
.LE5C1    
    ld hl,str_van_drive                   ; $E5C1 [21 C5 E6]
    call RomPrintString                   ; $E5C4 [CD 83 33]
    ld a,(CurrentDrive)                   ; $E5C7 [3A FE EF]
    res 2,a                               ; $E5CA [CB 97]
    ld ($6360),a                          ; $E5CC [32 60 63]
    and a                                 ; $E5CF [A7]
    jr nz,LE5D4                           ; $E5D0 [20 02]
    set 2,a                               ; $E5D2 [CB D7]
.LE5D4
    add a,$30                             ; $E5D4 [C6 30]
    call RomPrintChar                     ; $E5D6 [CD 4A 10]
    ld hl,str_naar                        ; $E5D9 [21 D1 E6]
    call RomPrintString                   ; $E5DC [CD 83 33]
.LE5DF
    call RomWaitKey                       ; $E5DF [CD 4D 10]
    cp 3                                  ; $E5E2 [FE 03]
    ret z                                 ; $E5E4 [C8]
    call check_digit_1_to_4               ; $E5E5 [CD 1A E1]
    defb $38, $f5                         ; $E5E8 [38 F5]
    sub $30                               ; $E5EA [D6 30]
    res 2,a                               ; $E5EC [CB 97]
    ld hl,$6360                           ; $E5EE [21 60 63]
    cp (hl)                               ; $E5F1 [BE]
    jr z,LE5DF                            ; $E5F2 [28 EB]
    and a                                 ; $E5F4 [A7]
    jr nz,LE5F9                           ; $E5F5 [20 02]
    set 2,a                               ; $E5F7 [CB D7]
.LE5F9
    add a,$30                             ; $E5F9 [C6 30]
    call RomPrintChar                     ; $E5FB [CD 4A 10]
    sub $30                               ; $E5FE [D6 30]
    res 2,a                               ; $E600 [CB 97]
    ld ($6361),a                          ; $E602 [32 61 63]
    call RomClearScreen                   ; $E605 [CD E1 1A]
    jp RomCursorPos                       ; $E608 [C3 2A 1A]

;--------- Menu Copy & Drive Wissel ($E60B - $E710) ---------
.cmd_copy_menu
    ld hl,str_copieren                    ; $E60B [21 BA E6] 
    call ask_for_confirmation             ; $E60E [CD 7F E8]
    call LE89F                            ; $E611 [CD 9F E8]
    call $11E6                            ; $E614 [CD E6 11]
    call LE5C1                            ; $E617 [CD C1 E5]
    cp 3                                  ; $E61A [FE 03]
    ret z                                 ; $E61C [C8]

    ld sp,$61FF                           ; $E61D [31 FF 61]
    call prepare_ctc_and_fdc              ; $E620 [CD D8 E6]
    call LE689                            ; $E623 [CD 89 E6]

.LE626
    ld a,($6360)                          ; $E626 [3A 60 63]
    ld (CurrentDrive),a                   ; $E629 [32 FE EF]
.LE62C    
    call fdc_ready_clr_interupts          ; $E62C [CD 11 E7] ; [Shift-Stop] breekt af
    xor a                                 ; $E62F [AF]
    ld ($6364),a                          ; $E630 [32 64 63]
    ld hl,str_klaar                       ; $E633 [21 46 E6]
    call RomPrintString                   ; $E636 [CD 83 33]
    ld hl,($625C)                         ; $E639 [2A 5C 62]
    ld (hl),a                             ; $E63C [77]
    inc hl                                ; $E63D [23]
    ld (hl),a                             ; $E63E [77]
    inc hl                                ; $E63F [23]
    call LE246                            ; $E640 [CD 46 E2]
.copy_print_dst_drv
    jp entry_save_ret2basic               ; $E643 [C3 05 E0]

.str_klaar
    defb $1D                              ; $E646 
    defb $86                              ; $E647
    defm "Klaar"                          ; $E648
    defb $00                              ; $E64D

.calibrate_drive_a
    ld (CurrentDrive),a                   ; $E64E [32 FE EF]
    ld ($6082),a                          ; $E651 [32 82 60]
;=== vdrive replacement for drive recalibrate command
    nop
    nop
    nop
;    call MonDiskRecalibrate               ; $E654 [CD 08 0F]
;-=== vdrive replacement ends
    call entry_prep_index_load            ; $E657 [CD 74 E5]
    ret                                   ; $E65A [C9]

.set_jws_extention
    ld hl,jws_banner_str                  ; $E65B [21 BF EF]
.LE65E    
    ld de,$6040                           ; $E65E [11 40 60]
.copy_3_bytes    
    ld bc,3                               ; $E661 [01 03 00]
    ldir                                  ; $E664 [ED B0]
    ret                                   ; $E666 [C9]

.crunch_actions
    call cmd_crunch_menu                  ; $E667 [CD C8 E2]
    ld de,ProgramStrAdr                   ; $E66A [11 30 61]
    call copy_cassette_header             ; $E66D [CD 34 E5]
    ld a,($6361)                          ; $E670 [3A 61 63]
    call calibrate_drive_a                ; $E673 [CD 4E E6]
    ld hl,ProgramStrAdr                   ; $E676 [21 30 61]
    call copy_trans_2cass_hdr             ; $E679 [CD 3D E3]
    call copy_hdr_from_index_entry        ; $E67C [CD 6C E4]
    call c,set_jws_extention              ; $E67F [DC 5B E6]
    call write_file_to_disk               ; $E682 [CD 93 E1]
    call parse_index_tracks_from_disk     ; $E685 [CD 84 E5]
    ret                                   ; $E688 [C9]
.LE689
    call entry_prep_index_load            ; $E689 [CD 74 E5]
    ld a,1                                ; $E68C [3E 01]
    ld ($6364),a                          ; $E68E [32 64 63]
    ld hl,JWSIndexAdr                     ; $E691 [21 00 F0]
.LE694
    push hl                               ; $E694 [E5]
    ld a,(hl)                             ; $E695 [7E]
    and a                                 ; $E696 [A7]
    jr z,LE6AC                            ; $E697 [28 13]
    call copy_trans_2cass_hdr             ; $E699 [CD 3D E3]
    call crunch_actions                   ; $E69C [CD 67 E6]
    ld a,($6360)                          ; $E69F [3A 60 63]
    call calibrate_drive_a                ; $E6A2 [CD 4E E6]
    pop hl                                ; $E6A5 [E1]
    ld de,$20                             ; $E6A6 [11 20 00]
    add hl,de                             ; $E6A9 [19]
    jr LE694                              ; $E6AA [18 E8]
.LE6AC
    pop de                                ; $E6AC [D1]
    call is_current_ram_drive             ; $E6AD [CD E8 EE]
    ret z                                 ; $E6B0 [C8]
    ld hl,JWSSideBIndexAdr                ; $E6B1 [21 00 F8]
    ld a,d                                ; $E6B4 [7A]
    bit 3,a                               ; $E6B5 [CB 5F]
    jr z,LE694                            ; $E6B7 [28 DB]
    ret                                   ; $E6B9 [C9]

.str_copieren    
    defb $1D                              ; $E6BA 
    defb $83                              ; $E6BB
    defm "copieren"                       ; $E6BC
    defb $00                              ; $E6C4

.str_van_drive
    defb $86                              ; $E6C5 
    defm "van drive "                     ; $E6C6
    defb $00                              ; $E6D0

.str_naar
    defm " naar "                         ; $E6D1
    defb $00                              ; $E6D7

; ===============  VDRIVE ROUTINES  ===============
.vdrive_start

.prepare_ctc_and_fdc
    ld a,$20                                ; Line off hook
    out (LineControl),a                     
    ld a,$9E                                ; Speed dial $1E + $80
    out (SpecialCmds),a

    ld e,$08                               ; time out 8 * 342 milliseconds  3.7s
.m2009_connecting
    call MonWait342ms                      ; Wait for 342 milliseconds before retrying connection
    in a,(SSCStatusA)                      ; Read SSC status to check connection status
    bit 3,a                                ; Check if connection is established 3 is set (DCD flag)
    ret nz                                 ; Yes, connection established
    dec e                                  ; Retry if not connected  time out?
    jr nz,m2009_connecting                 ; Retry if not timed out
    jp err_check_disk                      ; this error handler will call fdc_ready_clr_interupts to disconnect

.fdc_ready_clr_interupts            
    xor a                                  ; A = 0
    out (LineControl),a                    ; Line on hook
    ret

.exec_disk_sector_rw              
    ld   hl, $6073                         ; HL points to the start of the disk command buffer
    ld   b,  $5                            ; B = number of bytes to send
    call m2009_send_bytes
    dec  hl
    inc  (hl)                              ; increment sector number for next call
    call m2009_receive_byte                ; Get response byte from M2009
    ld   hl,($6070)                        ; Get transfer address 
   ; ld   b, 0                              ; B = 0 after m2009_receive_byte => r/w 256 bytes 

    cp   a, 'R'                            ; 'R' read track 
    jr   z, m2009_receive_sectors
    cp   a, 'W'                            ; 'W' write track
    jr   z, m2009_send_sectors
                                            ; I = disk write protected 
    ld   hl,str_disk_beveidligd             ; 0 = unsupported command, 1 = invalid drive number, 3+4 socket error, 5 = write protected
    ld   e,$21                              
    jp   raise_dos_error                    

; --- Send 1 sector bytes to M2009  ---
.m2009_send_sectors
    call m2009_send_bytes                  ; Continue sending if more sectors to send
.m2009_next_sector
    dec  e
    ld  ($6070),hl
    jr  nz, exec_disk_sector_rw
    ret                                 ; Done reiving 

; --- Send B bytes routine ---
.m2009_send_bytes
    ld d,$20                              ; Set d for timeout of (20h) 64 * 20ms ~ 1.2 seconds

.m2009_send_byte_loop
    in  a,(SSCStatusA)                    ; Read SSC A status to check for carrier status
    bit 2,a                               ; Check if bit 2 is set (Tx buffer empty)
    jr nz, m2009_send_char_ready
    call checkDCDwait20ms                 ; Check DCD and give the M2009 time to process before retrying
                                          ; if the time exceeds (d = 0), send error
    jr  m2009_send_byte_loop

.m2009_send_char_ready
    ld  a,(hl)
    out (SSCDataB),a                      ; Send character to vdrive server
    inc hl
    djnz m2009_send_bytes
    ret 

; Read 1 sector from M2009
.m2009_receive_sectors
    ld   a,e                              ; Is this the last sector?
    cp   1                                ; No read full sector
    jr   nz,m2009_read_bytes                
    ld   a,($6362)                        ; Read full last sector flag
    bit  1,a                             
    jr   z,m2009_read_bytes               
    ld   a,($6044)                        ; No, read only remaining bytes
    ld   b,a                             

;--- receive B bytes routine ---
.m2009_read_bytes
    call m2009_receive_byte
    ld   (hl),a
    inc  hl
    djnz m2009_read_bytes
    jr m2009_next_sector
    
;--- receive 1 byte routine ---
.m2009_receive_byte
    ld d,$80                            ; Set d for timeout of (40h) 128 * 10ms ~ 1.2 seconds

.m2009_receive_loop    
    in a,(SSCStatusA)                   ; Read SSC status to check if data is available
    bit 0,a                             ; Check if bit 0 is set (Rx buffer full)
    jr nz, m2009_get_byte

    call checkDCDwait20ms               ; Give the M2009 time to process before retrying
                                        ; if the time exceeds (d = 0), send error
    jr  m2009_receive_loop

.m2009_get_byte
    in a,(SSCDataA)                     ; Read a byte from the FTP server
    ret

;------------ wait routines ------------
.checkDCDwait20ms
    bit 3,a                             ; Check if bit 3 is set (still Data Carrier Detect flag)
    jr  z, m2009_send_error             ; Jump to receive error if carrier lost
    push bc
    ld bc, $0010                        ; (10h) 16 times 1.34 ms = ~20 ms
    call MonWaitBC1_34ms
    pop bc
    dec d
.m2009_send_error
    jp z, err_check_disk
    ret

; .prepare_ctc_and_fdc
;     ld a,(CurrentDrive)                   ; $E6D8 [3A FE EF]
;     ld ($6082),a                          ; $E6DB [32 82 60]
;     di                                    ; $E6DE [F3]
;     ld a,1                                ; $E6DF [3E 01]
;     out (CTCChn0),a                       ; $E6E1 [D3 88]
;     out (CTCChn1),a                       ; $E6E3 [D3 89]
;     out (CTCChn2),a                       ; $E6E5 [D3 8A]
;     out (CTCChn3),a                       ; $E6E7 [D3 8B]
;     call MonDiskInit                      ; $E6E9 [CD E2 0E]
;     call MonSetMotorOn                    ; $E6EC [CD 88 0F]
;     jp MonWait342ms                       ; $E6EF [C3 FF 0E]

; .send_seek_track_command
;     ld a,(CurrentDrive)                   ; $E6F2 [3A FE EF]
;     ld (seek_track_fdc_command+2),a       ; $E6F5 [32 37 E8]
;     ld hl,seek_track_fdc_command          ; $E6F8 [21 35 E8]
;     call MonSendDriveCmd                  ; $E6FB [CD A5 0F]
;     ld b,1                                ; $E6FE [06 01]
;     call MonGetFdcStatus                  ; $E700 [CD 90 0F]
;     ld a,($6087)                          ; $E703 [3A 87 60]
;     bit 6,a                               ; $E706 [CB 77]
;     ret z                                 ; $E708 [C8]
;     ld hl,str_disk_beveidligd             ; $E709 [21 26 E8]
;     ld e,$21                              ; $E70C [1E 21]
;     jp raise_dos_error                    ; $E70E [C3 1B EB]
    
; ;--------- Floppy Disk Controller (FDC) Hardware Routines ($E711 - $E7FF) ---------
; .fdc_ready_clr_interupts            
;     ld a,3                                ; $E711 [3E 03]
;     out (CTCChn0),a                       ; $E713 [D3 88]
;     rst $20                               ; $E715 [E7]
;     xor a                                 ; $E716 [AF]
;     out (FdcStatusPort),a                 ; $E717 [D3 90] 
;     ei                                    ; $E719 [FB]
;     ret                                   ; $E71A [C9]

; .exec_disk_sector_rw
;     call set_interrupt_handlers           ; $E71B [CD 65 E7]
;     ld hl,$6072                           ; $E71E [21 72 60]
;     call send_drive_cmd                   ; $E721 [CD 53 E7]
;     ld hl,($6070)                         ; $E724 [2A 70 60]
;     ld a,(DiskCommand)                    ; $E727 [3A 73 60]
;     res 7,a                               ; $E72A [CB BF]
;     cp $45                                ; $E72C [FE 45]
;     jr z,disk_sector_write                ; $E72E [28 18]
    
; .disk_sector_read
;     ld a,e                                ; $E730 [7B]
;     jr z,update_fdc_status                ; $E731 [28 1B]
;     cp 1                                  ; $E733 [FE 01]
;     jr nz,disk_sector_read_next           ; $E735 [20 0B]
;     ld a,($6362)                          ; $E737 [3A 62 63]
;     bit 1,a                               ; $E73A [CB 4F]
;     jr z,disk_sector_read_next            ; $E73C [28 04]
;     ld a,($6044)                          ; $E73E [3A 44 60]
;     ld b,a                                ; $E741 [47]
; .disk_sector_read_next
;     call MonReadSector                    ; $E742 [CD 6A 04] 
;     dec e                                 ; $E745 [1D]
;     jr disk_sector_read                   ; $E746 [18 E8]
    
; .disk_sector_write
;     call MonWriteSector                   ; $E748 [CD 7D 04]
;     dec e                                 ; $E74B [1D]
;     jr nz,disk_sector_write               ; $E74C [20 FA]
; .update_fdc_status
;     ld a,14                               ; $E74E [3E 0E]
;     out (FdcStatusPort),a                 ; $E750 [D3 90]
;     ret                                   ; $E752 [C9] ; Schakel interrupts weer in

; .send_drive_cmd
;     call MonSendDriveCmd                  ; $E753 [CD A5 0F]
;     ld a,$c5                              ; $E756 [3E C5]
;     out (CTCChn1),a                       ; $E758 [D3 89]
;     ld a,1                                ; $E75A [3E 01]
;     out (CTCChn1),a                       ; $E75C [D3 89]
;     ld c,$8d                              ; $E75E [0E 8D]
;     ld a,13                               ; $E760 [3E 0D]
;     out (FdcStatusPort),a                 ; $E762 [D3 90]
;     ret                                   ; $E764 [C9]

; .set_interrupt_handlers
;     ld hl,MonEmptyHandler                 ; $E765 [21 D6 0F] ; 'E' = Lezen van disk
;     ld ($6020),hl                         ; $E768 [22 20 60]
;     ld hl,err_check_disk                  ; $E76B [21 14 EB]
;     ld ($6022),hl                         ; $E76E [22 22 60]
;     ret                                   ; $E771 [C9]
  
.vdrive_end
defs $772 - vdrive_end                      ; Vul vanaf vdrive_start aan tot $E772
; ======================= VDRIVE END  =======================

.LE772
    xor a                                 ; $E772 [AF]
    ld hl,($6049)                         ; $E773 [2A 49 60]
    ld de,$10                             ; $E776 [11 10 00]
    ld b,1                                ; $E779 [06 01]
.LE77B
    sbc hl,de                             ; $E77B [ED 52]
    jr c,LE782                            ; $E77D [38 03]
    inc b                                 ; $E77F [04]
    jr LE77B                              ; $E780 [18 F9]

.LE782
    add hl,de                             ; $E782 [19]
    ld a,l                                ; $E783 [7D]
    and a                                 ; $E784 [A7]
    jr nz,LE78A                           ; $E785 [20 03]
    ld a,$10                              ; $E787 [3E 10]
    dec b                                 ; $E789 [05]
.LE78A
    ld c,a                                ; $E78A [4F]
    ld ($604D),bc                         ; $E78B [ED 43 4D 60]
    ld a,(CurrentDrive)                   ; $E78F [3A FE EF]
    ld ($607E),a                          ; $E792 [32 7E 60]
    ld ($6082),a                          ; $E795 [32 82 60]
    ld (DriveNr),a                        ; $E798 [32 74 60]
    ld b,a                                ; $E79B [47]
    ld a,($6048)                          ; $E79C [3A 48 60]
    ld ($6076),a                          ; $E79F [32 76 60]
    and a                                 ; $E7A2 [A7]
    jr z,LE7AB                            ; $E7A3 [28 06]
    ld a,b                                ; $E7A5 [78]
    xor 4                                 ; $E7A6 [EE 04]
    ld (DriveNr),a                        ; $E7A8 [32 74 60]
.LE7AB
    ld a,($604D)                          ; $E7AB [3A 4D 60]
    ld (DiskSector),a                     ; $E7AE [32 77 60]
    ld a,($604E)                          ; $E7B1 [3A 4E 60]
    ld (DiskTrackNr),a                    ; $E7B4 [32 75 60]
    ld hl,($6046)                         ; $E7B7 [2A 46 60]
    ld ($6070),hl                         ; $E7BA [22 70 60]
    push hl                               ; $E7BD [E5]
    ld hl,$6362                           ; $E7BE [21 62 63]
    res 1,(hl)                            ; $E7C1 [CB 8E]
    pop hl                                ; $E7C3 [E1]
    call get_number_of_blocks_for_file    ; $E7C4 [CD FC EE]
    ld ($604F),a                          ; $E7C7 [32 4F 60]
.LE7CA
    ld a,($604F)                          ; $E7CA [3A 4F 60]
    and a                                 ; $E7CD [A7]
    ret z                                 ; $E7CE [C8]
    ld d,a                                ; $E7CF [57]
    ld a,($604D)                          ; $E7D0 [3A 4D 60]
    dec a                                 ; $E7D3 [3D]
    ld e,0                                ; $E7D4 [1E 00]
.LE7D6
    inc a                                 ; $E7D6 [3C]
    inc e                                 ; $E7D7 [1C]
    dec d                                 ; $E7D8 [15]
    jr z,LE802                            ; $E7D9 [28 27]
    cp $10                                ; $E7DB [FE 10]
    jr nz,LE7D6                           ; $E7DD [20 F7]
.LE7DF
    ld a,d                                ; $E7DF [7A]
    ld ($604F),a                          ; $E7E0 [32 4F 60]
    call entry_goto_track                 ; $E7E3 [CD 27 E0]
    xor a                                 ; $E7E6 [AF]
    ld b,a                                ; $E7E7 [47]
    call entry_command_sector_rw          ; $E7E8 [CD 1B E0]
    ld ($6070),hl                         ; $E7EB [22 70 60]
    call entry_readIOstate                ; $E7EE [CD 2D E0]
    ld a,1                                ; $E7F1 [3E 01]
    ld (DiskSector),a                     ; $E7F3 [32 77 60]
    ld ($604D),a                          ; $E7F6 [32 4D 60]
    ld a,(DiskTrackNr)                    ; $E7F9 [3A 75 60]
    inc a                                 ; $E7FC [3C]
    ld (DiskTrackNr),a                    ; $E7FD [32 75 60]
    jr LE7CA                              ; $E800 [18 C8]

 ; --------- Tekstlabels & Disk Foutmeldingen ($E800 - $E8C5) ---------
.LE802
    push hl                               ; $E802 [E5]
    ld a,($6364)                          ; $E803 [3A 64 63]
    and a                                 ; $E806 [A7]
    jr nz,LE80E                           ; $E807 [20 05]
    ld hl,$6362                           ; $E809 [21 62 63]
    set 1,(hl)                            ; $E80C [CB CE]
.LE80E
    pop hl                                ; $E80E [E1]
    jr LE7DF                              ; $E80F [18 CE]

.str_run    
    defm "run"                            ; $E811 
    defb $22                              ; $E814
    defb $00                              ; $E815

.str_controleer_disk
    defm "controleer disk"                ; $E816 
    defb $00                              ; $E825

.str_disk_beveidligd
    defm "disk beveiligd"                 ; $E826 
    defb $00                              ; $E834

.seek_track_fdc_command
    defb $02                              ; $E835  Track/sector parameters FDC
    defb $04                              ; $E836
    nop                                   ; $E837 [00]
    
.save_file_2_disk    
    ld hl,($6046)                         ; $E838 [2A 46 60]
    ld (ProgramStrAdr),hl                 ; $E83B [22 30 61]
    ld hl,($6044)                         ; $E83E [2A 44 60]
    ld (ProgramStrLength),hl              ; $E841 [22 32 61]
    push ix                               ; $E844 [DD E5]
    call entry_fdc_init_reset             ; $E846 [CD 21 E0]
    pop hl                                ; $E849 [E1]
    call copy_trans_2cass_hdr             ; $E84A [CD 3D E3]
    call dir_command_other_loaddr         ; $E84D [CD AC E3]
    call copy_hrd_to_trans_hdr            ; $E850 [CD BA EA]
    ld hl,$1454                           ; $E853 [21 54 14]   "Hier overheen"
    call ask_for_confirmation             ; $E856 [CD 7F E8]
.LE859    
    call delete_dir_entry_sub             ; $E859 [CD A7 E2]
    call entry_drive_ctc_and_fdc          ; $E85C [CD 1E E0]
    call is_a_basic_program_in_mem        ; $E85F [CD DF EE]
    jp z,execute_save_file                ; $E862 [CA 72 E1]
    jp parse_next_filename                ; $E865 [C3 8E EA]

.str_crunch    
    defb $1D                              ; $E868 
    defb $83                              ; $E869
    defm "crunch"                         ; $E86A
    defb $00                              ; $E870

.LE871
    ld hl,$1450                           ; $E871 [21 50 14]
    jp RomPrintString                     ; $E874 [C3 83 33]
.LE877
    ld hl,$14E0                           ; $E877 [21 E0 14]  "Nee" string
    ld e,$51                              ; $E87A [1E 51]
    jp raise_dos_error                    ; $E87C [C3 1B EB]

.ask_for_confirmation
    call RomPrintString                   ; $E87F [CD 83 33] 
    ld hl,$1D0E                           ; $E882 [21 0E 1D]   "? (J/N)"  string
    call RomPrintString                   ; $E885 [CD 83 33]
    call RomWaitKey                       ; $E888 [CD 4D 10]
    cp 3                                  ; $E88B [FE 03]
    jr z,LE877                            ; $E88D [28 E8]
    res 5,a                               ; $E88F [CB AF]
    cp $4a                                ; $E891 [FE 4A]
    jr nz,LE877                           ; $E893 [20 E2]
    jr LE871                              ; $E895 [18 DA]

.str_kant
    defb $1D                              ; $E897 
    defb $86                              ; $E898
    defm "kant "                          ; $E899
    defb $00                              ; $E89E`
    
.LE89F
    ld hl,$DFFF                           ; $E89F [21 FF DF]
    ld ($63B8),hl                         ; $E8A2 [22 B8 63]
    ld de,$32                             ; $E8A5 [11 32 00]
    sbc hl,de                             ; $E8A8 [ED 52]
    ld ($6258),hl                         ; $E8AA [22 58 62]
    ret                                   ; $E8AD [C9]
    ld hl,$5800                           ; $E8AE [21 00 58]
    ld bc,$7ff                            ; $E8B1 [01 FF 07]
    ld (hl),a                             ; $E8B4 [77]
    inc de                                ; $E8B5 [13]
    ldir                                  ; $E8B6 [ED B0]
    ld hl,$6256                           ; $E8B8 [21 56 62]
    ld (hl),$56                           ; $E8BB [36 56]
    ld de,$60D0                           ; $E8BD [11 D0 60]
    ld hl,basic_cmd_parser_hook           ; $E8C0 [21 D3 E9]
    call copy_3_bytes                     ; $E8C3 [CD 61 E6]
    ld hl,($60DD)                         ; $E8C6 [2A DD 60]
    ld ($6367),hl                         ; $E8C9 [22 67 63]
    ld hl,($60CD)                         ; $E8CC [2A CD 60]
    ld ($6369),hl                         ; $E8CF [22 69 63]
    call LE89F                            ; $E8D2 [CD 9F E8]
    ld b,10                               ; $E8D5 [06 0A]
    ld de,5                               ; $E8D7 [11 05 00]
    ld ix,$623E                           ; $E8DA [DD 21 3E 62]
.LE8DE
    ld l,(ix+$00)                         ; $E8DE [DD 6E 00]
    ld h,(ix+1)                           ; $E8E1 [DD 66 01]
    call RomCompareHLDE                   ; $E8E4 [CD FD 1C]
    jr z,LE8F1                            ; $E8E7 [28 08]
    inc ix                                ; $E8E9 [DD 23]
    inc ix                                ; $E8EB [DD 23]
    djnz LE8DE                            ; $E8ED [10 EF]
.load_autorun_bas
    jr LE8FA                              ; $E8EF [18 09]
.LE8F1
    ld hl,$289C                           ; $E8F1 [21 9C 28]
    ld (ix+$00),l                         ; $E8F4 [DD 75 00]
    ld (ix+1),h                           ; $E8F7 [DD 74 01]
.LE8FA
    ld hl,system_banner                   ; $E8FA [21 BC EF]
    call $4A81                            ; $E8FD [CD 81 4A]
    ld hl,($6258)                         ; $E900 [2A 58 62]
    ld de,$9AA9                           ; $E903 [11 A9 9A]
    add hl,de                             ; $E906 [19]
    call $3E9A                            ; $E907 [CD 9A 3E]
    ld hl,$1FCF                           ; $E90A [21 CF 1F]
    call $4A81                            ; $E90D [CD 81 4A]
    ld sp,$6266                           ; $E910 [31 66 62]
    call $1CCD                            ; $E913 [CD CD 1C]
.LE916    
    call entry_drive_ctc_and_fdc          ; $E916 [CD 1E E0]
    ld hl,str_autorun_fcb                 ; $E919 [21 70 E9]
    ld de,ProgramTransAdr                 ; $E91C [11 30 60]
    ld bc,$14                             ; $E91F [01 14 00]
    ldir                                  ; $E922 [ED B0]
    call entry_prep_index_load            ; $E924 [CD 74 E5]
    call copy_hdr_from_index_entry        ; $E927 [CD 6C E4]
    jp nc,LE939                           ; $E92A [D2 39 E9] ; Start BASIC programma!
    push ix                               ; $E92D [DD E5]
    pop hl                                ; $E92F [E1]
    call copy_trans_2cass_hdr             ; $E930 [CD 3D E3]
    call LE230                            ; $E933 [CD 30 E2]
    jp RomBasicRun                        ; $E936 [C3 D4 28]
.LE939    
    call entry_fdc_init_reset             ; $E939 [CD 21 E0]
    jp RomBasicWarm                       ; $E93C [C3 C4 1F]
.cmd_autorun
    ld hl,str_autorun                     ; $E93F [21 4B E9]
    call RomPrintString                   ; $E942 [CD 83 33]
    call RomCursorPos                     ; $E945 [CD 2A 1A]
    jp LE916                              ; $E948 [C3 16 E9]

.str_autorun    
    defb $86                              ; $E94B 
    defm "Autorun"                        ; $E94C
    defb $00                              ; $E953
    
.str_ramdisk_aan    
    defb $1D                              ; $E954 
    defb $82                              ; $E955
    defm "Ramdisk aan"                    ; $E956
    defb $00                              ; $E961

.str_ramdisk_uit    
    defb $1D                              ; $E962 
    defb $82                              ; $E963
    defm "Ramdisk uit"                    ; $E964
    defb $00                              ; $E96F

.str_autorun_fcb
    defm "AUTORUN         BAS"            ; $E970  19 bytes FCB entry voor AUTORUN.BAS
    
;--------- BASIC Commando Parser & Jump Table ($E983 - $EA6D) ---------
.basic_command_parser
    ld ($6372),sp                         ; $E983 [ED 73 72 63] 
    ld ($636B),hl                         ; $E987 [22 6B 63]
    ld ($63F2),hl                         ; $E98A [22 F2 63]
    ld a,(hl)                             ; $E98D [7E]
    cp $3a                                ; $E98E [FE 3A]
    jr z,LE9A5                            ; $E990 [28 13]
    or a                                  ; $E992 [B7]
    jp nz,RomBasicExec                    ; $E993 [C2 63 24]
    inc hl                                ; $E996 [23]
.parse_cmd_token
    ld a,(hl)                             ; $E997 [7E]
    inc hl                                ; $E998 [23]
.LE999
    or (hl)                               ; $E999 [B6]
    jp z,LE9B7                            ; $E99A [CA B7 E9]
.LE99D
    inc hl                                ; $E99D [23]
    ld e,(hl)                             ; $E99E [5E]
.LE99F
    inc hl                                ; $E99F [23]
    ld d,(hl)                             ; $E9A0 [56]
    ld ($625A),de                         ; $E9A1 [ED 53 5A 62]
.LE9A5
    call RomSkipSpaces                    ; $E9A5 [CD 33 28]
    ld a,(hl)                             ; $E9A8 [7E]
    cp $23                                ; $E9A9 [FE 23]
    jr nz,LE9B7                           ; $E9AB [20 0A]
    call scan_keywords                    ; $E9AD [CD D6 E9]
    jr nc,dispatch_cmd_index              ; $E9B0 [30 0D]
.LE9B2
    ld e,2                                ; $E9B2 [1E 02]
    jp LEB1E                              ; $E9B4 [C3 1E EB]
.LE9B7
    ld sp,($6372)                         ; $E9B7 [ED 7B 72 63]
    ld hl,($636B)                         ; $E9BB [2A 6B 63]
    ret                                   ; $E9BE [C9]
.dispatch_cmd_index
    ld a,c                                ; $E9BF [79]
.LE9C0
    rla                                   ; $E9C0 [17] ; Vermenigvuldig commando-index met 2
    add a,c                               ; $E9C1 [81]
    ld c,a                                ; $E9C2 [4F]
.LE9C3
    ld b,0                                ; $E9C3 [06 00]
    ld hl,exec_cmd_lookup_table           ; $E9C5 [21 20 EA]
    add hl,bc                             ; $E9C8 [09] ; Spring naar geselecteerd BASIC commando
    jp (hl)                               ; $E9C9 [E9]

.get_instruction
    ld hl,($636D)                         ; $E9CA [2A 6D 63]
    call $2834                            ; $E9CD [CD 34 28]
    ret nc                                ; $E9D0 [D0]
    jr LE9B2                              ; $E9D1 [18 DF]

.basic_cmd_parser_hook
    call basic_command_parser             ; $E9D3 [CD 83 E9]
.scan_keywords
    ld de,str_keywords                    ; $E9D6 [11 01 EA]
    inc hl                                ; $E9D9 [23]
    ld c,0                                ; $E9DA [0E 00]
.LE9DC
    push hl                               ; $E9DC [E5]
.LE9DD
    ld b,(hl)                             ; $E9DD [46]
    ld a,(de)                             ; $E9DE [1A]
.kw_next
    cp $24                                ; $E9DF [FE 24]
.kw_char_loop
    jr z,LE9EA                            ; $E9E1 [28 07]
    cp b                                  ; $E9E3 [B8]
    jr nz,kw_mismatch                     ; $E9E4 [20 0C]
    inc hl                                ; $E9E6 [23]
    inc de                                ; $E9E7 [13]
    jr LE9DD                              ; $E9E8 [18 F3]
.LE9EA
    ld ($636D),hl                         ; $E9EA [22 6D 63]
    pop hl                                ; $E9ED [E1]
    ret                                   ; $E9EE [C9]
.LE9EF
    scf                                   ; $E9EF [37]
    pop hl                                ; $E9F0 [E1]
    ret                                   ; $E9F1 [C9]
.kw_mismatch
    inc c                                 ; $E9F2 [0C]
.LE9F3
    inc de                                ; $E9F3 [13]
    ld a,(de)                             ; $E9F4 [1A]
.kw_skip_entry
    cp $5f                                ; $E9F5 [FE 5F]
    jr z,LE9EF                            ; $E9F7 [28 F6]
    cp $24                                ; $E9F9 [FE 24]
    jr nz,LE9F3                           ; $E9FB [20 F6]
    inc de                                ; $E9FD [13]
    pop hl                                ; $E9FE [E1]
    jr LE9DC                              ; $E9FF [18 DB]

.str_keywords
    defm "LOAD$"                          ; $EA01 
    defm "SAVE$"                          ; $EA06 
    defb $89                              ; $EA0B  Token voor DIR$ / RUN$
    defm "$"                              ; $EA0C
    defm "ZOEK($"                         ; $EA0D [5A]
    defm "WIS$"                           ; $EA13 
    defm "VP$"                            ; $EA17 
    defm "SYS($"                          ; $EA1A 
    defb  $5F                             ; $EA1F [5F]

.exec_cmd_lookup_table
    jp exec_load_command                  ; $EA20 [C3 35 EA] ; Einde tabel
    jp exec_save_dollar                   ; $EA23 [C3 50 EA]
    jp exec_run_command                   ; $EA26 [C3 92 ED]
    jp exec_zoek_command                  ; $EA29 [C3 31 EC]
    jp exec_wis_command                   ; $EA2C [C3 A7 ED]
    jp exec_vp_command                    ; $EA2F [C3 44 EC]
    jp exec_sys_command                   ; $EA32 [C3 CF ED]

;--------- BASIC Extensie Uitvoering & Vector Beheer ($EA35 - $EA95) ---------
.exec_load_command
    call get_instruction                  ; $EA35 [CD CA E9] 
    push hl                               ; $EA38 [E5]
    ld hl,LEA46                           ; $EA39 [21 46 EA]
    ld ($60DD),hl                         ; $EA3C [22 DD 60]
    ld ($60CD),hl                         ; $EA3F [22 CD 60]
    pop hl                                ; $EA42 [E1]
.LEA43
    call $4E5D                            ; $EA43 [CD 5D 4E]
.LEA46    
    pop af                                ; $EA46 [F1]
    dec a                                 ; $EA47 [3D]
    jp z,load_save_strings                ; $EA48 [CA CD EB]
    call finalize_save_fcb                ; $EA4B [CD DA EA]
    jr return_to_program_execution        ; $EA4E [18 1B]
    
.exec_save_dollar
    call get_instruction                  ; $EA50 [CD CA E9]
    push hl                               ; $EA53 [E5]
    ld hl,LEA61                           ; $EA54 [21 61 EA]
    ld ($60DD),hl                         ; $EA57 [22 DD 60]
    ld ($60CD),hl                         ; $EA5A [22 CD 60]
    pop hl                                ; $EA5D [E1]
    call $4E5D                            ; $EA5E [CD 5D 4E]
.LEA61    
    pop af                                ; $EA61 [F1]
    dec a                                 ; $EA62 [3D]
    jp z,basic_save_var_exec              ; $EA63 [CA 59 EB]
    call parse_and_prep_save              ; $EA66 [CD 8B EA]
    jr return_to_program_execution        ; $EA69 [18 00]

.return_to_program_execution
    call LEA7B                            ; $EA6B [CD 7B EA]
    call $293A                            ; $EA6E [CD 3A 29]
    ld ($636B),hl                         ; $EA71 [22 6B 63]
    ld sp,($6372)                         ; $EA74 [ED 7B 72 63]
    jp basic_command_parser               ; $EA78 [C3 83 E9]

.LEA7B
    ld hl,($6367)                         ; $EA7B [2A 67 63]
    ld ($60DD),hl                         ; $EA7E [22 DD 60]
    ld hl,($6369)                         ; $EA81 [2A 69 63]
    ld ($60CD),hl                         ; $EA84 [22 CD 60]
    ld hl,($636D)                         ; $EA87 [2A 6D 63]
    ret                                   ; $EA8A [C9]
;--------- Bestandsnaam Parser & FCB Opbouw ($EA8B - $EB1A) ---------
.parse_and_prep_save
    call load_index_tracks_from_disk      ; $EA8B [CD 71 E5] 
.parse_next_filename    
    call parse_file_name                  ; $EA8E [CD A2 EA]
    call copy_hdr_from_index_entry        ; $EA91 [CD 6C E4]
    jp nc,LE178                           ; $EA94 [D2 78 E1]
    ld a,($60AC)                          ; $EA97 [3A AC 60]
    bit 7,a                               ; $EA9A [CB 7F]
    jp z,LE859                            ; $EA9C [CA 59 E8]
    jp save_file_2_disk                   ; $EA9F [C3 38 E8]
.parse_file_name
    ld hl,$6136                           ; $EAA2 [21 36 61] ; Bronbuffer voor ingevoerde naam
    ld de,ProgramTransAdr                 ; $EAA5 [11 30 60] ; Doel-FCB (File Control Block)
    ld bc,8                               ; $EAA8 [01 08 00] ; Kopieer 8 karakters bestandsnaam
    ldir                                  ; $EAAB [ED B0]
    ld hl,$6147                           ; $EAAD [21 47 61] ; Bronbuffer voor extensie
    ld c,8                                ; $EAB0 [0E 08] ; Kopieer 8 karakters extensie/velden
    ldir                                  ; $EAB2 [ED B0]
    ld hl,$613E                           ; $EAB4 [21 3E 61]
    call copy_3_bytes                            ; $EAB7 [CD 61 E6]
.copy_hrd_to_trans_hdr    
    ld hl,(ProgramStrAdr)                 ; $EABA [2A 30 61]
    ld ($6046),hl                         ; $EABD [22 46 60]
    ld hl,(ProgramStrLength)              ; $EAC0 [2A 32 61]
    ld ($6044),hl                         ; $EAC3 [22 44 60]
    ret                                   ; $EAC6 [C9]

.close_open_files
    call parse_file_name                  ; $EAC7 [CD A2 EA]
    call calc_load_address                ; $EACA [CD 50 E2]
    ld hl,(ProgramStrAdr)                 ; $EACD [2A 30 61]
    ld ($6046),hl                         ; $EAD0 [22 46 60]
    ret                                   ; $EAD3 [C9]
.err_syntax_or_param
    call close_open_files                 ; $EAD4 [CD C7 EA]
    jp prep_save_fdc_cmd                  ; $EAD7 [C3 68 E2]
.finalize_save_fcb
    call load_index_tracks_from_disk      ; $EADA [CD 71 E5]
    call close_open_files                 ; $EADD [CD C7 EA]
    xor a                                 ; $EAE0 [AF]
    ld de,($6044)                         ; $EAE1 [ED 5B 44 60]
    ld hl,($6134)                         ; $EAE5 [2A 34 61]
    sbc hl,de                             ; $EAE8 [ED 52]
    jp LE265                              ; $EAEA [C3 65 E2]

.parse_basic_arg
    ld a,(hl)                             ; $EAED [7E]
    ex (sp),hl                            ; $EAEE [E3]
    cp (hl)                               ; $EAEF [BE]
    jp nz,err_syntax_entry                ; $EAF0 [C2 F8 EA]
    inc hl                                ; $EAF3 [23]
    ex (sp),hl                            ; $EAF4 [E3]
    jp RomSkipSpaces                      ; $EAF5 [C3 33 28]

;--------- Foutcode Dispatcher ($EAF8 - $EB58) ---------
.err_syntax_entry
    ld e,2                                ; $EAF8 [1E 02] ;  Foutcode 2: Syntax error
    jr raise_dos_error                    ; $EAFA [18 1F]
.err_disk_full_entry
    ld e,$24                              ; $EAFC [1E 24] ; Foutcode 36: Disk/directory vol
    ld hl,str_disk_dir_vol                ; $EAFE [21 A8 E5]
    jr raise_dos_error                    ; $EB01 [18 18]
.err_out_of_memory
    ld hl,$229F                           ; $EB03 [21 9F 22] ; Foutcode 37: Out of memory
    ld e,$25                              ; $EB06 [1E 25]
    jr raise_dos_error                    ; $EB08 [18 11]
.err_file_exists
    call entry_fdc_init_reset             ; $EB0A [CD 21 E0]
    ld e,$20                              ; $EB0D [1E 20] ; Foutcode 32: Bestand bestaat al / beveiligd
    ld hl,$14C3                           ; $EB0F [21 C3 14]
    jr raise_dos_error                    ; $EB12 [18 07]
.err_check_disk
    ld hl,str_controleer_disk             ; $EB14 [21 16 E8] ; Foutcode 34: Bestand niet gevonden
    ld e,$22                              ; $EB17 [1E 22]
    jr raise_dos_error                    ; $EB19 [18 00]

.raise_dos_error
    call fdc_ready_clr_interupts          ; $EB1B [CD 11 E7] ; Herstel FDC / interrupts
.LEB1E
    ld d,0                                ; $EB1E [16 00]
    ld a,e                                ; $EB20 [7B]
    cp $51                                ; $EB21 [FE 51]
    jr z,LEB29                            ; $EB23 [28 04]
    bit 5,a                               ; $EB25 [CB 6F]
    jr z,err_print_and_return             ; $EB27 [28 13]
.LEB29
    ld ($6252),a                          ; $EB29 [32 52 62]
    call is_a_basic_program_in_mem        ; $EB2C [CD DF EE]
    jr nz,err_print_and_return            ; $EB2F [20 0B]
    ld a,$85                              ; $EB31 [3E 85]
    call RomPrintChar                     ; $EB33 [CD 4A 10]
    call RomPrintString                   ; $EB36 [CD 83 33]
    jp entry_save_ret2basic               ; $EB39 [C3 05 E0]
.err_print_and_return
    call LEA7B                            ; $EB3C [CD 7B EA]
    jp entry_error_ret2basic              ; $EB3F [C3 30 E0]

.err_check_drive_nr
    ld a,e                                ; $EB42 [7B]
    and a                                 ; $EB43 [A7]
    jr nz,err_conv_digit                  ; $EB44 [20 02]
    set 2,a                               ; $EB46 [CB D7]
.err_conv_digit
    add a,$30                             ; $EB48 [C6 30]
    call check_digit_1_to_4               ; $EB4A [CD 1A E1]
    jr c,err_bad_drive                    ; $EB4D [38 06]
    and 3                                 ; $EB4F [E6 03]
    ld (CurrentDrive),a                   ; $EB51 [32 FE EF]
    ret                                   ; $EB54 [C9]

.err_bad_drive
    ld e,$23                              ; $EB55 [1E 23] ; Foutcode 35: Ongeldig drive-nummer
    jr LEB1E                              ; $EB57 [18 C5]

;--------- BASIC Extensie: SAVE$ & Geheugen Allocatie ($EB59 - $EC30) ---------
.basic_save_var_exec
    inc a                                 ; $EB59 [3C]
    ld hl,(ProgramStrLength)              ; $EB5A [2A 32 61]
    ld de,(ProgramStrAdr)                 ; $EB5D [ED 5B 30 61]
    add hl,de                             ; $EB61 [19]
    inc de                                ; $EB62 [13]
    ld bc,0                               ; $EB63 [01 00 00]
    ld (ProgramStrLength),bc              ; $EB66 [ED 43 32 61]
.LEB6A
    inc bc                                ; $EB6A [03]
.save_scan_vars_loop
    push bc                               ; $EB6B [C5]
    push de                               ; $EB6C [D5]
    dec hl                                ; $EB6D [2B]
    dec hl                                ; $EB6E [2B]
    dec hl                                ; $EB6F [2B]
    push hl                               ; $EB70 [E5]
    ld a,(hl)                             ; $EB71 [7E]
    or a                                  ; $EB72 [B7]
    jr z,save_var_zero                    ; $EB73 [28 12]
    ld c,a                                ; $EB75 [4F]
    ld b,0                                ; $EB76 [06 00]
    ld hl,(ProgramStrLength)              ; $EB78 [2A 32 61]
    add hl,bc                             ; $EB7B [09]
    ld (ProgramStrLength),hl              ; $EB7C [22 32 61]
    call $4A9A                            ; $EB7F [CD 9A 4A]
    pop hl                                ; $EB82 [E1]
    call LED82                            ; $EB83 [CD 82 ED]
    push hl                               ; $EB86 [E5]
.save_var_zero
    pop hl                                ; $EB87 [E1]
    pop de                                ; $EB88 [D1]
    pop bc                                ; $EB89 [C1]
    call RomCompareHLDE                   ; $EB8A [CD FD 1C]
    jr nc,LEB6A                           ; $EB8D [30 DB]
    push bc                               ; $EB8F [C5]
    call $4AC5                            ; $EB90 [CD C5 4A]
    pop bc                                ; $EB93 [C1]
    ld hl,(ProgramStrLength)              ; $EB94 [2A 32 61]
    inc hl                                ; $EB97 [23]
    inc hl                                ; $EB98 [23]
    add hl,bc                             ; $EB99 [09]
    ld (ProgramStrLength),hl              ; $EB9A [22 32 61]
    ld ($6134),hl                         ; $EB9D [22 34 61]
    ld ($6143),hl                         ; $EBA0 [22 43 61]
    ld hl,($63DD)                         ; $EBA3 [2A DD 63]
    dec hl                                ; $EBA6 [2B]
    or a                                  ; $EBA7 [B7]
    sbc hl,bc                             ; $EBA8 [ED 42]
    ld de,($6258)                         ; $EBAA [ED 5B 58 62]
    call RomCompareHLDE                   ; $EBAE [CD FD 1C]
    jp c,$4AB9                            ; $EBB1 [DA B9 4A]
    ld de,(ProgramStrAdr)                 ; $EBB4 [ED 5B 30 61]
    ld (ProgramStrAdr),hl                 ; $EBB8 [22 30 61]
    ld (hl),c                             ; $EBBB [71]
    inc hl                                ; $EBBC [23]
    ld (hl),b                             ; $EBBD [70]
    inc hl                                ; $EBBE [23]
    ex de,hl                              ; $EBBF [EB]
.save_copy_data_loop
    ldi                                   ; $EBC0 [ED A0]
    inc hl                                ; $EBC2 [23]
    inc hl                                ; $EBC3 [23]
    ld a,b                                ; $EBC4 [78]
    or c                                  ; $EBC5 [B1]
    jr nz,save_copy_data_loop             ; $EBC6 [20 F8]
    call parse_and_prep_save              ; $EBC8 [CD 8B EA]
    jr basic_load_done                    ; $EBCB [18 61]

;--------- BASIC Extensie: LOAD$ & String ($EBCD - $EC43) ---------
.load_save_strings
    ld bc,(ProgramStrLength)              ; $EBCD [ED 4B 32 61] 
    dec bc                                ; $EBD1 [0B]
    ld hl,(ProgramStrAdr)                 ; $EBD2 [2A 30 61]
    push hl                               ; $EBD5 [E5]
    push bc                               ; $EBD6 [C5]
    ld (hl),0                             ; $EBD7 [36 00]
    push hl                               ; $EBD9 [E5]
    pop de                                ; $EBDA [D1]
    inc de                                ; $EBDB [13]
    ldir                                  ; $EBDC [ED B0]
    call $4AC5                            ; $EBDE [CD C5 4A]
    ld de,($6258)                         ; $EBE1 [ED 5B 58 62]
    ld hl,($63DD)                         ; $EBE5 [2A DD 63]
    sbc hl,de                             ; $EBE8 [ED 52]
    ld (ProgramStrLength),hl              ; $EBEA [22 32 61]
    ld ($6134),hl                         ; $EBED [22 34 61]
    ex de,hl                              ; $EBF0 [EB]
    ld (ProgramStrAdr),hl                 ; $EBF1 [22 30 61]
    push de                               ; $EBF4 [D5]
    call finalize_save_fcb                ; $EBF5 [CD DA EA]
    pop de                                ; $EBF8 [D1]
    ld hl,(ProgramStrAdr)                 ; $EBF9 [2A 30 61]
    ld c,(hl)                             ; $EBFC [4E]
    inc hl                                ; $EBFD [23]
    ld b,(hl)                             ; $EBFE [46]
    inc hl                                ; $EBFF [23]
    ex de,hl                              ; $EC00 [EB]
    ld h,b                                ; $EC01 [60]
    ld l,c                                ; $EC02 [69]
    add hl,hl                             ; $EC03 [29]
    add hl,bc                             ; $EC04 [09]
    ex de,hl                              ; $EC05 [EB]
    ex (sp),hl                            ; $EC06 [E3]
    dec de                                ; $EC07 [1B]
    call RomCompareHLDE                   ; $EC08 [CD FD 1C]
    ld e,7                                ; $EC0B [1E 07]
    jp c,LEB1E                            ; $EC0D [DA 1E EB]
    pop hl                                ; $EC10 [E1]
    pop de                                ; $EC11 [D1]
    push hl                               ; $EC12 [E5]
    ld ($63DD),hl                         ; $EC13 [22 DD 63]
    add hl,bc                             ; $EC16 [09]
    ex (sp),hl                            ; $EC17 [E3]
.LEC18
    ld a,(hl)                             ; $EC18 [7E]
    inc hl                                ; $EC19 [23]
    ex (sp),hl                            ; $EC1A [E3]
    ld (de),a                             ; $EC1B [12]
    inc de                                ; $EC1C [13]
    ex de,hl                              ; $EC1D [EB]
    ld (hl),e                             ; $EC1E [73]
    inc hl                                ; $EC1F [23]
    ld (hl),d                             ; $EC20 [72]
    inc hl                                ; $EC21 [23]
    ex de,hl                              ; $EC22 [EB]
    add a,l                               ; $EC23 [85]
    ld l,a                                ; $EC24 [6F]
    jr nc,LEC28                           ; $EC25 [30 01]
.load_no_carry
    inc h                                 ; $EC27 [24]
.LEC28
    ex (sp),hl                            ; $EC28 [E3]
    dec bc                                ; $EC29 [0B]
    ld a,c                                ; $EC2A [79]
    or b                                  ; $EC2B [B0]
    jr nz,LEC18                           ; $EC2C [20 EA]
.basic_load_done
    jp return_to_program_execution        ; $EC2E [C3 6B EA]

;--------- BASIC Extensie: ZOEK$ & VP$ ($EC31 - $ED91) ---------
.exec_zoek_command
    ld hl,($636D)                         ; $EC31 [2A 6D 63] 
    call get_argument                     ; $EC34 [CD D7 ED]
    call err_check_drive_nr               ; $EC37 [CD 42 EB]
    call print_inhoud                     ; $EC3A [CD 4F E3]
    ld a,$1d                              ; $EC3D [3E 1D]
    call RomPrintChar                     ; $EC3F [CD 4A 10]
    jr basic_load_done                    ; $EC42 [18 EA]
.exec_vp_command
    call $4AC5                            ; $EC44 [CD C5 4A]
    ld hl,($636D)                         ; $EC47 [2A 6D 63]
    call $2834                            ; $EC4A [CD 34 28]
    call process_input                    ; $EC4D [CD 54 E4]
    call load_index_tracks_from_disk      ; $EC50 [CD 71 E5]
    call calc_load_address                ; $EC53 [CD 50 E2]
    ld hl,($625C)                         ; $EC56 [2A 5C 62]
    ld ($6046),hl                         ; $EC59 [22 46 60]
    xor a                                 ; $EC5C [AF]
    ld hl,($6409)                         ; $EC5D [2A 09 64]
    ld de,($6405)                         ; $EC60 [ED 5B 05 64]
    sbc hl,de                             ; $EC64 [ED 52]
    ld de,($625C)                         ; $EC66 [ED 5B 5C 62]
    add hl,de                             ; $EC6A [19]
    ld de,($6044)                         ; $EC6B [ED 5B 44 60]
    add hl,de                             ; $EC6F [19]
    ld de,($6258)                         ; $EC70 [ED 5B 58 62]
    call RomCompareHLDE                   ; $EC74 [CD FD 1C]
    jr c,vp_mem_ok                        ; $EC77 [38 05]
    ld e,$25                              ; $EC79 [1E 25] ; Foutcode 37: Out of memory
    jp raise_dos_error                    ; $EC7B [C3 1B EB]
.vp_mem_ok
    call reloc_basic_variables            ; $EC7E [CD 0E ED]
    ld hl,($625C)                         ; $EC81 [2A 5C 62]
    ld de,($6044)                         ; $EC84 [ED 5B 44 60]
    add hl,de                             ; $EC88 [19]
    ld de,($6405)                         ; $EC89 [ED 5B 05 64]
    call RomCompareHLDE                   ; $EC8D [CD FD 1C]
    jr c,vp_update_ptrs                   ; $EC90 [38 27]
    sbc hl,de                             ; $EC92 [ED 52]
    push hl                               ; $EC94 [E5]
    ld bc,($6409)                         ; $EC95 [ED 4B 09 64]
    push bc                               ; $EC99 [C5]
    add hl,bc                             ; $EC9A [09]
    push hl                               ; $EC9B [E5]
    pop bc                                ; $EC9C [C1]
    pop hl                                ; $EC9D [E1]
    call $1C5A                            ; $EC9E [CD 5A 1C]
    pop bc                                ; $ECA1 [C1]
    ld hl,($6405)                         ; $ECA2 [2A 05 64]
    add hl,bc                             ; $ECA5 [09]
    ld ($6405),hl                         ; $ECA6 [22 05 64]
    ld hl,($6407)                         ; $ECA9 [2A 07 64]
    add hl,bc                             ; $ECAC [09]
    ld ($6407),hl                         ; $ECAD [22 07 64]
    ld hl,($6409)                         ; $ECB0 [2A 09 64]
    add hl,bc                             ; $ECB3 [09]
    ld ($6409),hl                         ; $ECB4 [22 09 64]
    jr vp_finalize                        ; $ECB7 [18 2F]
.vp_update_ptrs
    push de                               ; $ECB9 [D5]
    ex de,hl                              ; $ECBA [EB]
    xor a                                 ; $ECBB [AF]
    sbc hl,de                             ; $ECBC [ED 52]
    pop de                                ; $ECBE [D1]
    push hl                               ; $ECBF [E5]
    ex de,hl                              ; $ECC0 [EB]
    sbc hl,de                             ; $ECC1 [ED 52]
    push hl                               ; $ECC3 [E5]
    pop bc                                ; $ECC4 [C1]
    ld de,($6405)                         ; $ECC5 [ED 5B 05 64]
    ld hl,($6409)                         ; $ECC9 [2A 09 64]
    call LE2BE                            ; $ECCC [CD BE E2]
    pop bc                                ; $ECCF [C1]
    ld hl,($6405)                         ; $ECD0 [2A 05 64]
    sbc hl,bc                             ; $ECD3 [ED 42]
    ld ($6405),hl                         ; $ECD5 [22 05 64]
    ld hl,($6407)                         ; $ECD8 [2A 07 64]
    sbc hl,bc                             ; $ECDB [ED 42]
    ld ($6407),hl                         ; $ECDD [22 07 64]
    ld hl,($6409)                         ; $ECE0 [2A 09 64]
    sbc hl,bc                             ; $ECE3 [ED 42]
    ld ($6409),hl                         ; $ECE5 [22 09 64]
.vp_finalize
    call prep_save_fdc_cmd                ; $ECE8 [CD 68 E2]
    ld de,($625C)                         ; $ECEB [ED 5B 5C 62]
    call $25FB                            ; $ECEF [CD FB 25]
    ld hl,($625C)                         ; $ECF2 [2A 5C 62]
    dec hl                                ; $ECF5 [2B]
    ld ($63EB),hl                         ; $ECF6 [22 EB 63]
    xor a                                 ; $ECF9 [AF]
    ld ($63FE),a                          ; $ECFA [32 FE 63]
    ld h,a                                ; $ECFD [67]
    ld l,a                                ; $ECFE [6F]
    ld ($63FC),hl                         ; $ECFF [22 FC 63]
    ld ($6403),hl                         ; $ED02 [22 03 64]
    call $1D16                            ; $ED05 [CD 16 1D]
    ld bc,$1D79                           ; $ED08 [01 79 1D]
    jp $1CCE                              ; $ED0B [C3 CE 1C]

;--------- BASIC Programmalijn & Variabele Relocatie ($ED0E - $ED91) ---------
.reloc_basic_variables
    ld hl,($6405)                         ; $ED0E [2A 05 64] 
.LED11
    ld de,($6407)                         ; $ED11 [ED 5B 07 64]
    call RomCompareHLDE                   ; $ED15 [CD FD 1C]
    jr z,LED32                            ; $ED18 [28 18]
    push hl                               ; $ED1A [E5]
    ld a,(hl)                             ; $ED1B [7E]
    cp 3                                  ; $ED1C [FE 03] ; String variabele?
    jr nz,reloc_next_simple_var           ; $ED1E [20 08]
    push af                               ; $ED20 [F5]
    inc hl                                ; $ED21 [23]
    inc hl                                ; $ED22 [23]
    inc hl                                ; $ED23 [23]
    call reloc_string_ptr                 ; $ED24 [CD 6B ED]
    pop af                                ; $ED27 [F1]
.reloc_next_simple_var
    pop hl                                ; $ED28 [E1]
    ld c,3                                ; $ED29 [0E 03]
    ld b,0                                ; $ED2B [06 00]
    add a,c                               ; $ED2D [81]
    ld c,a                                ; $ED2E [4F]
    add hl,bc                             ; $ED2F [09]
    jr LED11                              ; $ED30 [18 DF]
.LED32
    ld de,($6409)                         ; $ED32 [ED 5B 09 64]
    call RomCompareHLDE                   ; $ED36 [CD FD 1C]
    ret z                                 ; $ED39 [C8]
    push hl                               ; $ED3A [E5]
    ld a,(hl)                             ; $ED3B [7E]
    cp 3                                  ; $ED3C [FE 03]
    call z,reloc_string_array             ; $ED3E [CC 4C ED]
    pop hl                                ; $ED41 [E1]
    inc hl                                ; $ED42 [23]
    inc hl                                ; $ED43 [23]
    inc hl                                ; $ED44 [23]
    ld e,(hl)                             ; $ED45 [5E]
    inc hl                                ; $ED46 [23]
    ld d,(hl)                             ; $ED47 [56]
    add hl,de                             ; $ED48 [19]
    inc hl                                ; $ED49 [23]
    jr LED32                              ; $ED4A [18 E6]
    
.reloc_string_array
    inc hl                                ; $ED4C [23]
    inc hl                                ; $ED4D [23]
    inc hl                                ; $ED4E [23]
    ld e,(hl)                             ; $ED4F [5E]
    inc hl                                ; $ED50 [23]
    ld d,(hl)                             ; $ED51 [56]
    inc hl                                ; $ED52 [23]
    push hl                               ; $ED53 [E5]
    add hl,de                             ; $ED54 [19]
    ex de,hl                              ; $ED55 [EB]
    pop hl                                ; $ED56 [E1]
    ld b,(hl)                             ; $ED57 [46]
    inc hl                                ; $ED58 [23]
.LED59
    inc hl                                ; $ED59 [23]
    inc hl                                ; $ED5A [23]
    djnz LED59                            ; $ED5B [10 FC]
.reloc_str_elem_loop
    push de                               ; $ED5D [D5]
.LED5E    
    call reloc_string_ptr                 ; $ED5E [CD 6B ED]
    inc hl                                ; $ED61 [23]
    inc hl                                ; $ED62 [23]
    inc hl                                ; $ED63 [23]
    pop de                                ; $ED64 [D1]
    call RomCompareHLDE                   ; $ED65 [CD FD 1C]
    jr nz,reloc_str_elem_loop             ; $ED68 [20 F3]
    ret                                   ; $ED6A [C9]
.reloc_string_ptr
    push hl                               ; $ED6B [E5]
    inc hl                                ; $ED6C [23]
    ld e,(hl)                             ; $ED6D [5E]
    inc hl                                ; $ED6E [23]
    ld d,(hl)                             ; $ED6F [56]
    ex de,hl                              ; $ED70 [EB]
    ld de,($6405)                         ; $ED71 [ED 5B 05 64]
    call RomCompareHLDE                   ; $ED75 [CD FD 1C]
    pop hl                                ; $ED78 [E1]
    ret nc                                ; $ED79 [D0]
    ld a,(hl)                             ; $ED7A [7E]
    and a                                 ; $ED7B [A7]
    ret z                                 ; $ED7C [C8]
    push hl                               ; $ED7D [E5]
    call $4A9A                            ; $ED7E [CD 9A 4A]
    pop hl                                ; $ED81 [E1]
.LED82    
    push hl                               ; $ED82 [E5]
    inc hl                                ; $ED83 [23]
    ld c,(hl)                             ; $ED84 [4E]
    ld (hl),e                             ; $ED85 [73]
    inc hl                                ; $ED86 [23]
    ld b,(hl)                             ; $ED87 [46]
    ld (hl),d                             ; $ED88 [72]
    ld h,b                                ; $ED89 [60]
    ld l,c                                ; $ED8A [69]
    ld b,0                                ; $ED8B [06 00]
    ld c,a                                ; $ED8D [4F]
    ldir                                  ; $ED8E [ED B0]
    pop hl                                ; $ED90 [E1]
    ret                                   ; $ED91 [C9]

;--------- BASIC Extensies: DIR$, WIS$ & SYS$ ($ED92 - $EDCF) ---------
.exec_run_command
    ld hl,($636D)                         ; $ED92 [2A 6D 63] 
    call $2834                            ; $ED95 [CD 34 28]
    call process_input                    ; $ED98 [CD 54 E4]
    call load_index_tracks_from_disk      ; $ED9B [CD 71 E5]
    call parse_file_name                  ; $ED9E [CD A2 EA]
    call LE22D                            ; $EDA1 [CD 2D E2]
    jp RomBasicRun                        ; $EDA4 [C3 D4 28]

.exec_wis_command
    ld hl,($636D)                         ; $EDA7 [2A 6D 63]
    call $2834                            ; $EDAA [CD 34 28]
    ld a,(hl)                             ; $EDAD [7E]
    cp $23                                ; $EDAE [FE 23]
    jr nz,wis_disk_file                   ; $EDB0 [20 15]
    call RomSkipSpaces                    ; $EDB2 [CD 33 28]
    ld a,($60AC)                          ; $EDB5 [3A AC 60]
    bit 7,a                               ; $EDB8 [CB 7F]
    jr z,wis_close_channel                ; $EDBA [28 05]
    call cmd_erase_file                   ; $EDBC [CD E3 E1]
    jr wis_done                           ; $EDBF [18 03]

.wis_close_channel
    call LE1E9                            ; $EDC1 [CD E9 E1]
.wis_done
    jp return_to_program_execution        ; $EDC4 [C3 6B EA]

.wis_disk_file
    call process_input                    ; $EDC7 [CD 54 E4]
    call LE290                            ; $EDCA [CD 90 E2]
    jr wis_done                           ; $EDCD [18 F5]

.exec_sys_command
    call get_argument                     ; $EDCF [CD D7 ED]
    call err_check_drive_nr               ; $EDD2 [CD 42 EB]
    jr wis_done                           ; $EDD5 [18 ED]

.get_argument
    ld hl,($636D)                         ; $EDD7 [2A 6D 63]
    call $3303                            ; $EDDA [CD 03 33]
    call parse_basic_arg                  ; $EDDD [CD ED EA]
    add hl,hl                             ; $EDE0 [29]
    ret                                   ; $EDE1 [C9]

.str_disk_wissen
    defb $1D                              ; $EDE2 
    defb $86                              ; $EDE3
    defm "disk wissen"                    ; $EDE4
    defb $00                              ; $EDEF

    jp basic_statement_hook               ; $EDF0 [C3 F3 ED]

.basic_statement_hook
    push af                               ; $EDF3 [F5]
    cp $8a                                ; $EDF4 [FE 8A] ; BASIC token $8A (SAVE/LOAD naar tape/disk)
    jr z,LEE3B                            ; $EDF6 [28 43]
    ld a,(keyboard_translation_table)     ; $EDF8 [3A 51 EE] ; Lees huidige device-modus ($09=disk, $05=tape)
    cp 9                                  ; $EDFB [FE 09]
    jr nz,LEE3B                           ; $EDFD [20 3C]
    pop af                                ; $EDFF [F1]
    cp $81                                ; $EE00 [FE 81] ; [Shift-7] Token $81 (CLOAD / CSAVE)
    jr nz,LEE0E                           ; $EE02 [20 0A]
    ld a,5                                ; $EE04 [3E 05] ; Zet device-modus op 'tape' ($05)
    ld (keyboard_translation_table),a     ; $EE06 [32 51 EE]
    ld hl,str_tape                        ; $EE09 [21 43 EE]
    jr LEE29                              ; $EE0C [18 1B]
.LEE0E
    cp $80                                ; $EE0E [FE 80]
    jr z,LEE2F                            ; $EE10 [28 1D]
    cp $8a                                ; $EE12 [FE 8A]
    ret c                                 ; $EE14 [D8]
    cp $8f                                ; $EE15 [FE 8F]
    ret nc                                ; $EE17 [D0]
    cp $8e                                ; $EE18 [FE 8E]
    jr nz,LEE2F                           ; $EE1A [20 13]
    call init_dos_system                  ; $EE1C [CD 4B E0]
    jr LEE2C                              ; $EE1F [18 0B]
.keybuf_other_cmd
    ld a,9                                ; $EE21 [3E 09]
    ld (keyboard_translation_table),a     ; $EE23 [32 51 EE]
    ld hl,str_disk                        ; $EE26 [21 4A EE]
.LEE29
    call RomPrintString                   ; $EE29 [CD 83 33]
.LEE2C
    jp entry_save_ret2basic               ; $EE2C [C3 05 E0]
.LEE2F
    ld (SavedStackPtr),sp                 ; $EE2F [ED 73 8E 60]
    push af                               ; $EE33 [F5]
    call drive_num_to_int                 ; $EE34 [CD D6 EE]
    pop af                                ; $EE37 [F1]
    jp check_func_keys                    ; $EE38 [C3 7A E0]
    
.LEE3B
    pop af                                ; $EE3B [F1]
    cp $88                                ; $EE3C [FE 88]
    ret c                                 ; $EE3E [D8]
    ld hl,keybuf_pointer_table            ; $EE3F [21 64 EE]
    ret                                   ; $EE42 [C9]
.str_tape
    defb $1D                              ; $EE43
    defb $83                              ; $EE44
    defm "tape"                           ; $EE45
    defb $00                              ; $EE49

.str_disk
    defb $1D                              ; $EE4A 
    defb $83                              ; $EE4B
    defm "disk"                           ; $EE4C
    defb $00                              ; $EE50

.keyboard_translation_table
    defb $09                              ; $EE51 Statusbyte: $09 = disk actief, $05 = tape actief
    defb $7A, $8E                         ; $EE52
    defb $78, $8A                         ; $EE54
    defb $8B, $8D                         ; $EE56
    defb $88, $8C                         ; $EE58
    defb $82, $8B                         ; $EE5A
    defb $8A, $85                         ; $EE5C 
    defb $83, $80                         ; $EE5E
    defb $80, $83                         ; $EE60
    defb $5B, $82                         ; $EE62
        
.keybuf_pointer_table
    defw keybuf_no_command                ; $EE64 
    defw keybuf_no_command                ; $EE66
    defw keybuf_usr_cmd                   ; $EE68 
    defw keybuf_edit_cmd                  ; $EE6A 
    defw keybuf_save_cmd                  ; $EE6C 
    defw keybuf_run_cmd                   ; $EE6E 
    defw keybuf_other_cmd                 ; $EE70 

.keycodes_usr
    defb $85                              ; $EE72
    defb $26                              ; $EE73
    defb $0B                              ; $EE74
    defb $27                              ; $EE75
    defb $7E                              ; $EE76
    defb $2D                              ; $EE77
    defb $71                              ; $EE78
    defb $00                              ; $EE79
    defb $00                              ; $EE7A
    defb $00                              ; $EE7B
    defb $0A                              ; $EE7C

.keycodes_cload
    defb $1C                              ; $EE7D 
    defb $41                              ; $EE7E
    defb $31                              ; $EE7F
    defb $22                              ; $EE80
    defb $0C                              ; $EE81
    defb $87                              ; $EE82
    defb $06                              ; $EE83

.keycodes_csave  
    defb $1C                              ; $EE84 
    defb $0B                              ; $EE85
    defb $22                              ; $EE86
    defb $1F                              ; $EE87
    defb $24                              ; $EE88
    defb $87                              ; $EE89
    defb $06                              ; $EE8A

.keycodes_edit
    defb $24                              ; $EE8B 
    defb $0C                              ; $EE8C
    defb $46                              ; $EE8D
    defb $25                              ; $EE8E
    defb $04                              ; $EE8F

.keybuf_usr_cmd
    ld hl,keycodes_usr                    ; $EE90 [21 72 EE]
    ld c,10                               ; $EE93 [0E 0A] ; Lengte: 10 bytes
.keybuf_copy_to_buffer
    ld de,KeybufDestBuffer                ; $EE95 [11 00 60]
    ld b,0                                ; $EE98 [06 00]
    ldir                                  ; $EE9A [ED B0] ; Kopieer Keybuf naar BASIC invoerbuffer
    ld a,(hl)                             ; $EE9C [7E] ; Lees afsluitende controlebyte
    ld (KeybufLenAddress),a               ; $EE9D [32 0C 60]
.keybuf_no_command    
    ret                                   ; $EEA0 [C9]
.keybuf_run_cmd
    ld hl,keycodes_cload                  ; $EEA1 [21 7D EE]
.LEEA4
    ld c,6                                ; $EEA4 [0E 06] ; Lengte: 6 bytes
    jr keybuf_copy_to_buffer              ; $EEA6 [18 ED]
.keybuf_save_cmd
    ld hl,keycodes_csave                  ; $EEA8 [21 84 EE]
    jr LEEA4                              ; $EEAB [18 F7]
.keybuf_edit_cmd
    ld hl,keycodes_edit                   ; $EEAD [21 8B EE]
    ld c,4                                ; $EEB0 [0E 04] ; Lengte: 4 bytes
    jr keybuf_copy_to_buffer              ; $EEB2 [18 E1]

.ram_drive_handling    
    ld a,(CurrentDrive)                   ; $EEB4 [3A FE EF]
    and a                                 ; $EEB7 [A7]
    jr nz,LEEC5                           ; $EEB8 [20 0B]
    ld a,(RamdiskEnabledFlag)             ; $EEBA [3A 65 63]
    and a                                 ; $EEBD [A7]
    jr z,LEEC5                            ; $EEBE [28 05]
    ld a,(RamdiskSizeType)                ; $EEC0 [3A 63 63]
    jr LEEC8                              ; $EEC3 [18 03]

.LEEC5
    ld a,(DriveSidesFlag)                 ; $EEC5 [3A FF EF]
.LEEC8
    ld b,a                                ; $EEC8 [47]
    dec b                                 ; $EEC9 [05]
    push de                               ; $EECA [D5]
    ld de,$10                             ; $EECB [11 10 00]
    ld hl,1                               ; $EECE [21 01 00]
.LEED1
    add hl,de                             ; $EED1 [19]
    djnz LEED1                            ; $EED2 [10 FD]
    pop de                                ; $EED4 [D1]
    ret                                   ; $EED5 [C9]

.drive_num_to_int
    ld a,(CurrentDrive)                   ; $EED6 [3A FE EF]
    res 2,a                               ; $EED9 [CB 97]
    ld (CurrentDrive),a                   ; $EEDB [32 FE EF]
    ret                                   ; $EEDE [C9]
    
.is_a_basic_program_in_mem    
    push hl                               ; $EEDF [E5]
    ld hl,($625A)                         ; $EEE0 [2A 5A 62]
    inc hl                                ; $EEE3 [23]
    ld a,h                                ; $EEE4 [7C]
    or l                                  ; $EEE5 [B5]
    pop hl                                ; $EEE6 [E1]
    ret                                   ; $EEE7 [C9]

.is_current_ram_drive   
    ld a,(CurrentDrive)                   ; $EEE8 [3A FE EF]
    and a                                 ; $EEEB [A7]
    jr nz,LEEF4                           ; $EEEC [20 06]
    ld a,(RamdiskEnabledFlag)             ; $EEEE [3A 65 63]
    and a                                 ; $EEF1 [A7]
    jr nz,LEEFA                           ; $EEF2 [20 06]
.LEEF4
    ld a,(drive_status_text+2)            ; $EEF4 [3A EF EF]
    cp $53                                ; $EEF7 [FE 53]
    ret nz                                ; $EEF9 [C0]
.LEEFA
    xor a                                 ; $EEFA [AF]
    ret                                   ; $EEFB [C9]

;--------- RAM-Disk Driver & Low-Level Sector I/O ($EF00 - $EFFF) ---------
.get_number_of_blocks_for_file
    ld a,($6044)                          ; $EEFC [3A 44 60]
    and a                                 ; $EEFF [A7]
    ld a,($6045)                          ; $EF00 [3A 45 60] 
    ret z                                 ; $EF03 [C8]
    inc a                                 ; $EF04 [3C]
    ret                                   ; $EF05 [C9]

.toggle_ramdisk_mode
    ld hl,str_copy_prompt                 ; $EF06 [21 2A EF]
    call ask_for_input                            ; $EF09 [CD 33 E4]
    ret c                                 ; $EF0C [D8]
    call LE5C1                            ; $EF0D [CD C1 E5]
    cp 3                                  ; $EF10 [FE 03]
    ret z                                 ; $EF12 [C8]
    ld sp,$61FF                           ; $EF13 [31 FF 61]
    ld a,1                                ; $EF16 [3E 01]
    ld ($6364),a                          ; $EF18 [32 64 63]
    call prepare_ctc_and_fdc              ; $EF1B [CD D8 E6]
    call entry_prep_index_load            ; $EF1E [CD 74 E5]
    call parse_file_name                  ; $EF21 [CD A2 EA]
    call crunch_actions                   ; $EF24 [CD 67 E6]
    jp LE626                              ; $EF27 [C3 26 E6]

.str_copy_prompt
    defb $1D                              ; $EF2A
    defm "copy"                           ; $EF2B
    defb $22                              ; $EF2F
    defb $00                              ; $EF30

.toggle_ramdisk
    ld a,(RamdiskSizeType)                ; $EF31 ; Controleer of RAM-disk hardware aanwezig is
    and a                                 ; $EF34 [A7]
    ret z                                 ; $EF35 [C8]
    ld a,(RamdiskEnabledFlag)             ; $EF36 [3A 65 63]
    xor 1                                 ; $EF39 [EE 01] ; Wissel tussen 0 (uit) en 1 (aan)
    ld (RamdiskEnabledFlag),a             ; $EF3B [32 65 63]
    and a                                 ; $EF3E [A7]
    jr z,msg_ramdisk_off                  ; $EF3F [28 05]
    ld hl,str_ramdisk_aan                 ; $EF41 [21 54 E9] ; Print "Ramdisk aan"
    jr print_ramdisk_msg                  ; $EF44 [18 03]
.msg_ramdisk_off
    ld hl,str_ramdisk_uit                 ; $EF46 [21 62 E9] ; Print "Ramdisk uit"
.print_ramdisk_msg
    jp RomPrintString                     ; $EF49 [C3 83 33]
.check_ramdisk_active
    ld a,(CurrentDrive)                   ; $EF4C [3A FE EF]
    and a                                 ; $EF4F [A7]
    ret nz                                ; $EF50 [C0] ; Alleen drive 0 gebruikt RAM-disk (=4)
    ld a,(RamdiskEnabledFlag)             ; $EF51 [3A 65 63]
    cp 1                                  ; $EF54 [FE 01]
    ret                                   ; $EF56 [C9]

.drive_prep_ctc_and_fdc
    call check_ramdisk_active             ; $EF57 [CD 4C EF]
    jp nz,prepare_ctc_and_fdc             ; $EF5A [C2 D8 E6]
    ret                                   ; $EF5D [C9]
;=== vdrive replacement for read IO state command
.command_readIOstate
    nop                                   ; $EF5E [CD 4C EF]
    nop
    nop
    nop                                   ; $EF61 [C2 62 0F]
    nop
    nop
    ; call check_ramdisk_active             ; $EF5E [CD 4C EF]
    ; jp nz,MonReadIOState                  ; $EF61 [C2 62 0F]
     ret                                   ; $EF64 [C9]
;-=== vdrive replacement ends
;=== vdrive replacement for seek track command
.command_seek_track                     
    nop                                   ; $EF65 [CD 4C EF]
    nop
    nop
    nop                                   ; $EF68 [C2 F2 E6]
    nop
    nop
    ;call check_ramdisk_active             ; $EF65 [CD 4C EF]
    ;jp nz,send_seek_track_command         ; $EF68 [C2 F2 E6]
    ret                                   ; $EF6B [C9]
;-=== vdrive replacement ends    
.command_fdc_init_reset
    call check_ramdisk_active             ; $EF6C [CD 4C EF]
    jp nz,fdc_ready_clr_interupts         ; $EF6F [C2 11 E7]
    ret                                   ; $EF72 [C9]
;=== vdrive replacement for goto track command
.command_goto_track
     nop                                   ; $EF73 [CD 4C EF]
     nop
     nop
     nop                                   ; $EF76 [C2 7D 0F]
     nop
     nop
;     call check_ramdisk_active             ; $EF73 [CD 4C EF]
;     jp nz,MonGoToTrack                    ; $EF76 [C2 7D 0F]
     ret                                   ; $EF79 [C9]
;-=== vdrive replacement ends

.command_sector_rw
    call check_ramdisk_active             ; $EF7A [CD 4C EF]
    jp nz,exec_disk_sector_rw             ; $EF7D [C2 1B E7] ; Val terug op floppy als RAM-disk uit staat

    ld hl,($6070)                         ; $EF80 [2A 70 60]
    ld a,(DiskTrackNr)                    ; $EF83 [3A 75 60]
    dec a                                 ; $EF86 [3D]
    out (RAMDiskTrack),a                  ; $EF87 [D3 95]
    ld a,(DiskSector)                     ; $EF89 [3A 77 60]
    out (RAMDiskSector),a                 ; $EF8C [D3 96]
    inc a                                 ; $EF8E [3C]
    ld (DiskSector),a                     ; $EF8F [32 77 60]
    ld c,$97                              ; $EF92 [0E 97]
    ld a,(DiskCommand)                    ; $EF94 [3A 73 60]
    res 7,a                               ; $EF97 [CB BF]
    cp $45                                ; $EF99 [FE 45] ; 'E' = Lezen van RAM-disk naar P2000 RAM
    jr z,ramdisk_write_sector             ; $EF9B [28 1B]
    ld b,0                                ; $EF9D [06 00] ; 256 bytes per sector
    ld a,e                                ; $EF9F [7B]
    cp 1                                  ; $EFA0 [FE 01]
    jr nz,ramdisk_read_bytes              ; $EFA2 [20 0B]
    ld a,($6362)                          ; $EFA4 [3A 62 63]
    bit 1,a                               ; $EFA7 [CB 4F]
    jr z,ramdisk_read_bytes               ; $EFA9 [28 04]
    ld a,($6044)                          ; $EFAB [3A 44 60]
    ld b,a                                ; $EFAE [47]
.ramdisk_read_bytes
    inir                                  ; $EFAF [ED B2] ; Lees 256 bytes uit RAM-disk poort $97 naar (HL)
.LEFB1
    dec e                                 ; $EFB1 [1D]
    ld ($6070),hl                         ; $EFB2 [22 70 60]
    jr nz,command_sector_rw               ; $EFB5 [20 C3]
    ret                                   ; $EFB7 [C9]
.ramdisk_write_sector
    otir                                  ; $EFB8 [ED B3] ; Schrijf 256 bytes van (HL) naar RAM-disk poort $97
    jr LEFB1                              ; $EFBA [18 F5]

.system_banner                            ; $EFBC
    defb  $0C, $86, $8D
.jws_banner_str
    defm "JWS WiFi SYSTEM"
    defb  $8C
    defm  "(c)-2026"
    defb  $04, $03, $02, $83
    defm  "versie 5.1"
    defb  $86
    defm  "NL"
    defb  $04, $05, $02, $86
    defb  $00

.drive_status_text   
    defb $1D, $82                         ; $EFED
    defm "DS 40Tr drive "                 ; $EFEF
    defb $00                              ; $EFFD

.current_drive
    defb $01, $29                         ; $EFFE ; Actieve drive / drive type
.image_end
