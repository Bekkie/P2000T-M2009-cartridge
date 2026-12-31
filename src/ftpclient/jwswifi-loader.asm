; ============================================================================
; Philips P2000T FTP-client 
; copyright (c) Bart Eversdijk 2026
;
; Compile with z80asm.exe
; https://www.ticalc.org/archives/files/fileinfo/168/16866.html
;
; ============================================================================
module jwswifiloader

; --- PART 1: P2000T .CAS HEADER (256 bytes) ---
org $6447               ; 256 bytes ($0100) before the BASIC startaddress ($6547)

.header_start
defs $30                ; Reserved ($30 bytes)
defw $6547              ; Basic load address: $6547 (default BASIC NL start address) (2 bytes)
defw program_end - program_start ; Exact length of the generated program (2 bytes)
defw program_end - program_start ; Exact length of this datablok: max 1024 bytes ($0400) if smaller than 1024 bytes the real length will be used (2 bytes)
defm "jwswifi-"         ; First 8 bytes of the filename on tape filled with spaces if shorter than 8 bytes (8 bytes)
defm "BAS"              ; File extension (3 bytes)
defm "B"                ; File type: 'B' for BASIC (1 byte)
defm "N"                ; Land code (1 byte)
defw program_end - program_start  ; Exact length of the generated program (2 bytes)
defw $6547              ; Load address of stand-alone program (no Basic module) (2 bytes)
defm "loader  "         ; Second 8 bytes of the filename on tape filled with spaces if shorter than 8 bytes (8 bytes)
defb $01                ; Number of blocks (1 byte)
.header_end
defs $100 - header_end ; Fill up to 256 bytes for the header

.program_start          ; At $6547
; --- PART 2: BASIC POROGRAM (start on $6547) ---
.line_10
; 10 DEF USR=&H6600:X=USR(0)  
defw line_20            ; Pointer to next BASIC-line (2 bytes)
defw 10                 ; Linenumber 10 (2 bytes) "
defb $A3, $B5, $CA      ; BASIC code for: "DEF USR="(3 bytes)
defm "&H6600:"          ; Startadres van de machinecode + colon (8 bytes)
defm "X"                ; "X" (2 bytes)
defb $CA, $B5           ; codes for "=USR" (2 bytes)
defm "(0)"              ; "(0)" (3 bytes)
defb $00                ; End of  BASIC-line 00 (1 byte)

.line_20
; REM Laad JWs-WiFi uit M2009 Wifi module
defw line_30            ; Pointer to next BASIC-line (2 bytes)
defw  20                ; Linenumber (2 bytes)
defb $8e                ; BASIC code for: "REM" (1 byte)
defm " Laad JWS-WiFi uit M2009W module"
defb $00                ; End of  BASIC-line 00 (1 byte)

.line_30
; REM Version-information
defw line_40            ; Pointer to next BASIC-line (2 bytes)
defw  30                ; Linenumber (2 bytes)
defb $8e                ; BASIC code for: "REM" (1 byte)
defm " Versie: 1.0"
defb $00                ; End of  BASIC-line 00 (1 byte)

.line_40
; REM Date-information
defw line_50            ; Pointer to next BASIC-line (2 bytes)
defw  40                ; Linenumber (2 bytes)
defb $8e                ; BASIC code for: "REM" (1 byte)
defm " Datum : 23-12-2026"
defb $00                ; End of  BASIC-line 00 (1 byte)

.line_50
; REM Copyright-information
defw einde_basic        ; Pointer to next BASIC-line (2 bytes)
defw  50                ; Linenumber (2 bytes)
defb $8e                ; BASIC code for: "REM" (1 byte)
defm " (c) Bart Eversdijk"
defb $00                ; End of  BASIC-line 00 (1 byte)

.einde_basic
defw $0000              ; End  BASIC-programma (2 bytes)
.basic_end

; Fill from $6547 until $6600 = 185 bytes ($B9)
defs $B9 - (basic_end - program_start) ; Vul vanaf program_start aan tot $6600

; --- PART 3: Z80 MACHINE CODE BOOTLOADER (start from $6610) ---
; M20009 IO portsPorts:
;   40-43 Z8630 - Z80SCC (Serial Communication Controller)
;         40: cmd/status channel A  
;         41: data in/out channel A --> Sending to outside world 75 Baud2
;         42: cmd/status channel B
;         43: data in/out channel B --> Receiving from outside world 1200 Baud
   
;       De status registers (0x40 ch-A en 0x42 ch-B)
;       1    bit 0: Rx char available
;       2    bit 1: Zero count (not used)
;       4    bit 2: Tx buffer empty
;       8    bit 3: Data Carrier Detect (Valid host or client connection found)
;      10    bit 4: SYNC Hunt (used when dialing ??)
;      20    bit 5: Clear To Send
;      40    bit 6: Tx underrun (EOM) (not used)
;      80    bit 7: Break abort (not used)
;   Channel A appears to be used for data carrier detection 

;     44-47  Phone Line control (official just only port 44 but the M2009 ignores A0 en A1 so practical 0x44-0x47)
;         bit 0-4: MC0-MC4 speed config (can be ignored)
;         bit 5: Phone off hook (Line open)
;         bit 6: Dial active (line short with resistor)
;         bit 7: Dial pulse  (line short)
;
;     47: Special function 
;         bit 7: + number 0-29 is speed dial Phonebook entry 'number'
defc    SSCStatusA           = $40     ; Port for SSC status channel A (0x40) and B (0x42)
defc    SSCDataA             = $41     ; Port for SSC data channel A (0x41) and B (0x43)
defc    SSCStatusB           = $42     ; Port for SSC status channel A (0x40) and B (0x42)
defc    SSCDataB             = $43     ; Port for SSC data channel A (0x41) and B (0x43)
defc    LineControl          = $44     ; Port for phone line control
defc    SpecialCmds          = $47     ; Port for speed dial phonebook entry
defc    RAMBankControl       = $94     ; Port for RAM bank control

; Monitor routines
defc    MonWait342ms        = $0EFF    ; Wait 342 ms routine
defc    MonWaitBC1_34ms     = $0F02    ; Wait BC * 1.34 ms routine

; BASIC NL routines
defc    PrintA              = $1386   ; Print character in A
defc    PrintStr            = $3383   ; Print string starting at HL until 0 byte
defc    Return2basic        = $1FC6   ; Return to BasicNL routine
defc    WaitForKey          = $193A   ; Wait for key press routine and convert key to ASCII in A
defc    EvaluateKeyYN       = $1577   ; Evaluate key press in A (after WaitForKey) Y returns if 'J' or 'j', otherwise back to BASIC

; Addresses in RAM for Basic NL and ROM module
defc    Usr0                = $623E   ; Address of USR0 routine in RAM

; SAA5050 color codes
defc    ColorRed             = $81     ; Color code for red text
defc    ColorGreen           = $82     ; Color code for green text
defc    ColorYellow          = $83     ; Color code for yellow text
defc    ColorBlue            = $84     ; Color code for blue text
defc    ColorMagenta         = $85     ; Color code for magenta text
defc    ColorCyan            = $86     ; Color code for cyan text
defc    ColorWhite           = $87     ; Color code for white text


.loader_start                         ; We start at $6610
    ld a, $9C                         ; Remove USR(0) call
    ld (Usr0),a                       ; Replace by original USR(0) Basic NL code $9C $28
    ld a, $28                         
    ld (Usr0+1),a

    in a,(SSCStatusA)                 ; Check if we have a M2009-wifi module present
    cp $ff   
    jr z, m2009_not_found             ; An empty IO-port will return 255

    ld a,$2                           ; Check if we have M2009-wifi module present
    out (SSCStatusA),a                ; Store $7 in SSCStatus WREG 2 (which is mirrored to RREG 2)
    call wait20ms                     ; Allow the M2009 to settle between I/O operations
    ld a,$7                     
    out (SSCStatusA),a  
    call wait20ms
    ld a,$2                          ; Select again WREG 2 again
    out (SSCStatusA),a
    call wait20ms
    in a,(SSCStatusA)                
    cp $7                            ; Read back LineControl to ensure the output has taken effect
    jr z, check_for_upper_memory

.m2009_not_found
    ld hl, not_found_text
    call PrintStr
    ret

.check_for_upper_memory
    ld  a, $40
    ld  hl, $E000
    ld  (hl),a
    cp  (hl),a
    jr z, boot_from_m2009

    ld hl, not_enough_memory_text
    call PrintStr
    jp Return2basic

.boot_from_m2009
    ld a, $01               ; Switch to RAM BANK 1  (0 is for programs)
    out (RAMBankControl),a

    ld a,$20
    out (LineControl),a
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

    ld hl, no_connection_text
    call PrintStr
    jp jws_not_loaded       ;  No modem connection

; ------ load JWS from M2009 wifi module into memory
.connected
    ld hl,$E000             ; Destination address in memory

.receive_loop               
    in a,(SSCStatusA)
    bit 0,a                 ; Next byte ready?
    jr nz,receive_next_byte
                            
    call wait20ms           ; Wait 20 ms (10h) 16 times 1.34 ms = ~20 ms
    
    bit 3,a                 ; Check if connection is still there (DCD flag)
    jr nz,receive_loop

.receive_done               ; loop until DCD drops! (do not rely on fixed length)
    ld a,$0                 ; Close communication with M2009
    out (LineControl),a

    ld a, $20               ; Check if JWS was loaded 
    ld hl, $E000            ; Start address of JWS dos in memory
    cp (hl)
    jp z, $E002             ; Init JWS dos if is in memory 

    ld hl, not_loaded_text  ; Not loaded give message to user and return to basic
    call PrintStr
.jws_not_loaded
    ld a, $00               ; Switch to back to RAM BANK 0
    out (RAMBankControl),a
    jp Return2basic

.receive_next_byte
    in a,(SSCDataA)         ; Read next byte from input port
    ld (hl),a
    inc hl
    jr receive_loop

.wait20ms
    ld bc, $0010            ; Wait 20 ms (10h) 16 times 1.34 ms = ~20 ms
    call MonWaitBC1_34ms
    ret

.not_enough_memory_text
    defb ColorMagenta
    defm "JWS-Wifi heeft minimaal 48k RAM nodig"
    defb 0              ; String End

.not_found_text
    defb ColorMagenta
    defm "Geen M2009-wifi module gevonden"
    defb 0              ; String End

.not_loaded_text
    defb ColorMagenta
    defm "JWS WiFi kon niet geladen worden"
    defb 0              ; String End

.no_connection_text
    defb ColorMagenta
    defm "Geen verbinding met M2009 module"
    defb 0              ; String End


.program_end

defs $400 + $100 - program_end  ; Fill up to 1024 bytes (+ 256 bytes for header) 


