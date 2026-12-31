; JWS Basic Loader Hook for JWS Disk System  V5.0 NL
; Copyright (c) 1986 - J.W Strikkers

module jwsbasicloader
defc    SSCStatusA           = $40     ; Port for SSC status channel A (0x40) and B (0x42)
defc    SSCDataA             = $41     ; Port for SSC data channel A (0x41) and B (0x43)
defc    SSCStatusB           = $42     ; Port for SSC status channel A (0x40) and B (0x42)
defc    SSCDataB             = $43     ; Port for SSC data channel A (0x41) and B (0x43)
defc    LineControl          = $44     ; Port for phone line control
defc    SpecialCmds          = $47     ; Port for speed dial phonebook entry

defc    RAMBankControl       = $94     ; Port for RAM bank control
defc    KeyboardPort         = $00     ; Port for keyboard input

defc    MonWait342ms        = $0EFF    ; Wait 342 ms routine
defc    MonWaitBC1_34ms     = $0F02    ; Wait BC * 1.34 ms routine

;--------- JWS Basic Loader Initialization Routine ---------
org $4EE9                    ; Called from Basic NL address 0x1FA6 (original instruction ld hl,$1019)
.boot
    jp boot_from_m2009      ; Do NOT use call here (Stack pointer is in Bank 0 we switch to bank 1, so returning with RET would be incorrect after switching banks)
    nop                     ; Add nop to keep rest of the instruction same as original JWS boot loader

; -- originally part of the JWS boot loader ----------------------------------------
    ; ld a, $01               ; Switch to RAM BANK 1  (0 is for programs)
    ; out (RAMBankControl),a
;--  JWS boot loader maar wordt allen uitgevoerd als er Geen JWS disk is gevonden
;-- het laadt function keys als:
; - cload
; - csave
; - edit
; - ?usr(0)
.check_if_jws_is_loaded
    ld A, $20               ; Check if JWS was loaded (either from disk or M2009)
    ld hl, $E000            ; Start address of JWS dos in memory
    cp (hl)
    jp z, $E002             ; Init JWS dos if already in memory 

.no_modem_or_no_jws_return_to_basic
    ld hl, key_table_0x4F1A
    ld ($6094), hl         ; Store the address of the keyboard translation table in memory at 0x6094
    ld hl, label_0x4F10
    ld de, $60E9           ; chr$(1)...chr$(31) sofware hook address (can be used for function key hooks)
    ld bc, $0003
    ldir

    xor a
    out (RAMBankControl), a ; Switch back to RAM BANK 0
    ld hl, $1019            ; Original instruction on call address to JWS hook
    jp $1FA9                ; Return to original Basic NL initialization routines

.label_0x4F10
    jp function_key_hook_0x4F13         ; C3 13 4F

.function_key_hook_0x4F13
    cp $88
    ret c
    ld hl, jump_table_function_keys
    ret

; Keyboard translation table (aangewezen door 0x4F1A)
.key_table_0x4F1A  
    defb $04, $78, $8A, $8B, $8D, $88, $8C, $82, $8B

; Adres-/pointertabel jump tabel (aangewezen door 0x4F23)
.jump_table_function_keys
    defw ret_label_0x4F5C
    defw ret_label_0x4F5C
    defw put_usr_0_cmd_in_kb_buffer_0x4F4D
    defw put_edit_cmd_in_kb_buffer_0x4F6A
    defw put_csave_cmd_in_kb_buffer_0x4F65
    defw put_cload_cmd_in_kb_buffer_0x4F5D

; Datablokken voor LDIR-kopieeracties (0x4F2F - 0x4F4C)
.keyboard_data_0x4F2F  
    defb $85, $26, $0B, $27, $7E, $2D, $71, $00, $00, $00, $0A ; ?usr(0)  cursor position -3

.keyboard_data_0x4F3A
    defb $1C, $41, $31, $22, $0C, $87, $06                  ; cload"

.keyboard_data_0x4F41  
    defb $1C, $0B, $22, $1F, $24, $87, $06                  ; csave"

.keyboard_data_0x4F48 
    defb $24, $0C, $46, $25, $04                            ; edit

.put_usr_0_cmd_in_kb_buffer_0x4F4D
    ld hl, keyboard_data_0x4F2F
    ld bc, $000A
.copy_keyboard_data_in_buffer_0x4F53
    ld de, $6000       ; Start of keyboard buffer
    ldir
    ld a, (hl)
    ld ($600C), a      ; Update keyboard buffer counter
.ret_label_0x4F5C
    ret

.put_cload_cmd_in_kb_buffer_0x4F5D
    ld hl, keyboard_data_0x4F3A
.copy_kb_data_in_buf_0x4F60
    ld bc, $0006
    jr copy_keyboard_data_in_buffer_0x4F53

.put_csave_cmd_in_kb_buffer_0x4F65
    ld hl, keyboard_data_0x4F41
    jr copy_kb_data_in_buf_0x4F60

.put_edit_cmd_in_kb_buffer_0x4F6A
    ld hl, keyboard_data_0x4F48
    ld bc, $0004
    jr copy_keyboard_data_in_buffer_0x4F53

; --- JWS boot loader from M2009 Wifi -----------------------------------
.boot_from_m2009
    ld a, $01               ; Switch to RAM BANK 1  (0 is for programs)
    out (RAMBankControl),a

    in  a,(KeyboardPort)    ; When a key is pressed, the port will not return $FF
    cp  a, $ff              ; Skip Wifi check if a key is pressed
    jp  nz, check_if_jws_is_loaded

    ld hl, zoek_wifi_str    ; Print "Zoek M2009 wifi module" message
    ld de, $50A1            ; Regel 3             
    ld bc, 18                 
    ldir
    ld de, $50F1            ; Regel 4
    ld bc, 32             
    ldir                                  

    ld a,$20
    out (LineControl),a
    call MonWait342ms
    ld a,$A0
    out (SpecialCmds),a

    ld e,$08

.connecting
    call MonWait342ms        ; Wait for 342 milliseconds before retrying connection

    in a,(SSCStatusA)        ; Read SSC status to check connection status
    bit 3,a                  ; Check if connection is established 3 is set (DCD flag)
    jr nz,connected          ; Retry if not connected
    dec e
    jr nz,connecting
    jp check_if_jws_is_loaded ;  No modem maybe jws is loaded from disk

.connected
    ld hl,$E000             ; Destination address in memory

.receive_loop               
    in a,(SSCStatusA)
    bit 0,a                 ; Next byte ready?
    jr nz,receive_next_byte
                            
    ld bc, $0010            ; Wait 20 ms (10h) 16 times 1.34 ms = ~20 ms
    call MonWaitBC1_34ms
    
    bit 3,a                 ; Check if connection is still there (DCD flag)
    jr nz,receive_loop

.receive_done               ; loop until DCD drops! (do not rely on fixed length)
    ld a,$0                 ; Close communication with M2009
    out (LineControl),a
    jp check_if_jws_is_loaded

.receive_next_byte
    in a,(SSCDataA)         ; Read next byte from input port
    ld (hl),a
    inc hl
    jr receive_loop

.zoek_wifi_str
    defb $03                ; Yellow text
    defm "M2009 wifi zoeken"
    defb $03                ; Yellow text
    defm "Sla over als toets is ingedrukt"
