; ============================================================================
; Philips P2000T FTP-Send Disk Image track by track 
; copyright (c) Bart Eversdijk 2026
;
; Compile with z80asm.exe
; https://www.ticalc.org/archives/files/fileinfo/168/16866.html
; ============================================================================
module ftpclient

; --- PART 1: P2000T .CAS HEADER (256 bytes) ---
org $6447               ; 256 bytes ($0100) before the BASIC startaddress ($6547)

.header_start
defs $30                ; Reserved ($30 bytes)
defw $6547              ; Basic load address: $6547 (default BASIC NL start address) (2 bytes)
defw program_end - program_start  ; Exact length of the generated program (2 bytes)
defw program_end - program_start  ; Exact length of this datablok: max 1024 bytes ($0400) if smaller than 1024 bytes the real length will be used (2 bytes)
defm "ftp-send"         ; First 8 bytes of the filename on tape filled with spaces if shorter than 8 bytes (8 bytes)
defm "BAS"              ; File extension (3 bytes)
defm "B"                ; File type: 'B' for BASIC (1 byte)
defm "N"                ; Land code (1 byte)
defw program_end - program_start  ; Length of the  program (2 bytes)
defw $6547              ; Load address of stand-alone program (no Basic module) (2 bytes)
defm "disk    "         ; Second 8 bytes of the filename on tape filled with spaces if shorter than 8 bytes (8 bytes)
defb $02                ; Number of blocks (1 byte)
.header_end
defs $100 - header_end ; Fill up to 256 bytes for the header

; --- PART 2: BASIC POROGRAM (start on $6547) ---
.program_start          ; At $6547

.line_10
; 10 DEF USR=&H6600:X=USR(0)  65D0
defw line_20            ; Pointer to next BASIC-line (2 bytes)
defw 10                 ; Linenumber 10 (2 bytes) "
defb $A3, $B5, $CA      ; BASIC code for: "DEF USR="(3 bytes)
defm "&H65D0:"          ; Startadres van de machinecode + colon (8 bytes)
defm "X"                ; "X" (2 bytes)
defb $CA, $B5           ; codes for "=USR" (2 bytes)
defm "(0)"              ; "(0)" (3 bytes)
defb $00                ; End of  BASIC-line 00 (1 byte)

.line_20
; REM FTP hele disk via M2009-emulator
defw line_30            ; Pointer to next BASIC-line (2 bytes)
defw  20                ; Linenumber (2 bytes)
defb $8e                ; BASIC code for: "REM" (1 byte)
defm " FTP hele disk via M2009-emulator"
defb $00                ; End of  BASIC-line 00 (1 byte)

.line_30
; REM Version-information
defw line_40            ; Pointer to next BASIC-line (2 bytes)
defw  30                ; Linenumber (2 bytes)
defb $8e                ; BASIC code for: "REM" (1 byte)
defm " Versie: 1.2"
defb $00                ; End of  BASIC-line 00 (1 byte)

.line_40
; REM Date-information
defw line_50            ; Pointer to next BASIC-line (2 bytes)
defw  40                ; Linenumber (2 bytes)
defb $8e                ; BASIC code for: "REM" (1 byte)
defm " Datum : 30-11-2026"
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

; Fill from $6547 until $65D0 = 137 bytes ($89)
defs $89 - (basic_end - program_start) ; Vul vanaf program_start aan tot $6600

; --- PART 3: Z80 MACHINE CODE BOOTLOADER (start from $65D0) ---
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
;           bit 7: + number 0-29 is speed dial Phonebook entry 'number'
defc    SSCStatusA           = $40     ; Port for SSC status channel A (0x40) and B (0x42)
defc    SSCDataA             = $41     ; Port for SSC data channel A (0x41) and B (0x43)
defc    SSCStatusB           = $42     ; Port for SSC status channel A (0x40) and B (0x42)
defc    SSCDataB             = $43     ; Port for SSC data channel A (0x41) and B (0x43)
defc    LineControl          = $44     ; Port for phone line control
defc    SpecialCmds          = $47     ; Port for speed dial phonebook entry

defc    CTCCH0               = $88     ; Port for CTC channel 0
defc    CTCCH1               = $89     ; Port for CTC channel 1
defc    CTCCH2               = $8A     ; Port for CTC channel 2
defc    CTCCH3               = $8B     ; Port for CTC channel 3
defc    DSKIO                = $8D     ; Port for disk I/O
defc    DSKCTRL              = $90     ; Port for disk controller
	
;Monitor ROM routines
defc    SetInt              = $0FB7    ; Set interrupt routine
defc    DiskInit            = $0EE2    ; Initialize disk
defc    SetMotorOn          = $0F88    ; Motor on routine
defc    GoToTrack           = $0F7D    ; Go to track routine
defc    ReadTrack           = $0F19    ; Read track routine
defc    RomDiskIOHeader     = $0FE8    ; Disk I/O header in ROM ($0FE8-$0FEF)

defc    Wait342ms           = $0EFF    ; Wait 342 ms routine
defc    EmptyHandler        = $0FD6    ; Handle empty CTC interrupt routine
defc    SendDriveCmd        = $0FA5    ; Send command routine
defc    ReadIOState         = $0F62    ; Read I/O status routine
defc    DiskRecalibrate     = $0F08    ; Disk recalibrate routine -> seek track 0

; BASIC NL routines
;defc    PrintA              = $1386   ; Print character in A
defc    NewLine             = $1A2A   ; New line routine
defc    CursorOn            = $1Add   ; Set cursor on routine
defc    PrintA              = $104A   ; Print character in A
defc    WaitForKey          = $104D   ; Wait for key routine
defc    PrintStr            = $3383   ; Print string starting at HL until 0 byte
defc    PrintCasError       = $1053   ; Print Cassette error in A >= 64 (page 147 P3505)
defc    PrintBasicError     = $247D   ; Print Basic NL error in E < 64  (page 149 P3505)
defc    Return2basic        = $1FC6   ; Return to BasicNL routine
;defc    OverwriteFile       = $1560   ; Address to handle file overwrite
defc    YesNoAnswer         = $1D0E   ; Address of ? Yes/No string
defc    NoText              = $14E0   ; Address of "No" string
defc    EnterString         = $1911   ; Address of "Enter string" routine

; Addresses in RAM for Basic NL and ROM module
defc    Usr0                = $623E   ; Address of USR0 routine in RAM
defc    SlowList            = $6013   ; Address of SlowList $40 enable slow listing
defc    KladblokMem         = $6151   ; Start address of "Kladblok" memory
defc    StartAdrProgram     = $625C   ; Start address of the Basic program in RAM (default: $6547)
defc    EndAdrProgram       = $6405   ; End address of the Basic program in RAM
defc    CommandHook         = $60D0   ; Address of command hook routine "call $E983" or 00, 00, 00
defc    InputBuffer         = $6260   ; Address of input buffer in RAM

defc    CursorPos           = $60B1   ; Address of cursor position in Video RAM
defc    CursorXpos          = $60B3   ; Address of cursor line in RAM
defc    CursorYpos          = $60B4   ; Address of cursor column in RAM

defc    CTCIntCH0           = $6020   ; Address of CTC interrupt ch 0 routine, disk ready
defc    CTCIntCH1           = $6022   ; Address of CTC interrupt ch 1 routine, disk not read error
defc    CTCIntCH2           = $6024   ; Address of CTC interrupt ch 2 routine, communication interrupt
defc    CTCIntCH3           = $6026   ; Address of CTC interrupt ch 3 routine, keyboard interrupt

; Disk header defines in RAM  $6070-$6086 (copy from ROM disk header)
defc	RamDiskIOHeader     = $6070
; Read/write track command header 
defc    RdTrkLoadAddress    = $6070
defc    RdTrkCmdHeader      = $6072
defc	RdTrkCmdLength      = $6072
defc	RdTrkCommand        = $6073   ; 42 = Read track, 45 = Write track
defc	RdTrkDriveAndSide   = $6074
defc	RdTrkTrack          = $6075
defc	RdTrkSide           = $6076
defc	RdTrkSector         = $6077   ; 0-15 
defc    RdTrkSpeed          = $6078   ; always 1
defc    RdTrkSectorSize     = $6079   ; Sectors per track always 16
defc    RdTrkGapLength      = $607A
defc    RdTrkDataLenght     = $607B

; Step command header
defc    StpCmdHeader        = $607C
defc    StpCmdLength        = $607C
defc    StpCommand          = $607D
defc    StpDrive            = $607E
defc	StpTrack            = $607F    ; is 1 less then the actual track number, updated by gotrack ($0F7D)

; Calibration command header  
defc    CalCmdHeader        = $6080
defc    CalCmdLength        = $6080
defc    CalCommand          = $6081   ; Head to track 0 command
defc    CalDrive            = $6082 

; Specify timming command header
defc    SpcCmdHeader        = $6083
defc    SpcCmdLength        = $6083
defc    SpcCommand          = $6084
defc    SpcStepRate         = $6085
defc    SpcHeadLoad         = $6086
	
; JWS addresses
defc    JWSDiskStr          = $EFEE  ; JWS disk string
defc    JWSNewLineDiskStr   = $EFED  ; JWS new line + disk string
defc    JWSTracks	        = $EFFF  ; Amount of tracks on selected drive +1
defc    JWSSides            = $EFEF  ; JWS sides S=single D=double
defc    JWSDriveNumber	    = $EFFE  ; JWS drive no 1-4 


defc    BufferStart         = $8000   ; Start address of track buffer in RAM

; Own definitions - free Masic NL memory space
defc    SaveCommandPtr      = $61E0   ; Address to save HL register
defc    Counter             = $61E2   ; Address to save de Counter

; SAA5050 color codes
defc    ColorRed             = $81     ; Color code for red text
defc    ColorGreen           = $82     ; Color code for green text
defc    ColorYellow          = $83     ; Color code for yellow text
defc    ColorBlue            = $84     ; Color code for blue text
defc    ColorMagenta         = $85     ; Color code for magenta text
defc    ColorCyan            = $86     ; Color code for cyan text
defc    ColorWhite           = $87     ; Color code for white text

.start                                ; We start at $65D0
    ld a, $9C                         ; Remove USR(0) call
    ld (Usr0),a                       ; Replace by original USR(0) Basic NL code $9C $28
    ld a, $28                         
    ld (Usr0+1),a

    in a,(SSCStatusA)                 ; Check if we have a M2009-wifi module present
    cp $ff   
    jr z, m2009_not_found             ; An empty IO-port will return 255

    ld a,$2                           ; Check if we have M2009-wifi module present
    out (SSCStatusA),a                ; Store $7 in SSCStatus WREG 2 (which is mirrored to RREG 2)
    call wait50ms_init                ; Allow the M2009 to settle between I/O operations
    ld a,$7                     
    out (SSCStatusA),a  
    call wait50ms_init
    ld a,$2                          ; Select again WREG 2 again
    out (SSCStatusA),a
    call wait50ms_init
    in a,(SSCStatusA)                
    cp $7                            ; Read back LineControl to ensure the output has taken effect
    jr z, m2009_found

.m2009_not_found
    ld hl, notfound_text
    call PrintStr
    ret

.m2009_found
    ld   hl, send_disk_text
    call PrintStr
    call print_jws_drive_string

    call yes_or_no_prompt   
    jr nc, ask_for_image_name   ; C means no (or stop)
    jp Return2basic

.ask_for_image_name
    ld  hl,name_text
    call PrintStr
    call EnterString
    jp c, Return2basic          ; Stop key pressed, return to Basic

.start_connection
    ld   a,$1D                 ; New line
    call PrintA

    ld  a,$20                 ; Set bit 5 in A, line "off hook"
    out (LineControl),a 
    ld a, $80+$1F            ; Speed dial entry 31 (special FTP server)
    out (SpecialCmds),a
    call wait200ms           ; Give the M2009 time to process before retrying

    ld  a,(JWSSides)
    ld  (ftp_command_sides),a
    ld  a,(JWSTracks)
    ld  (ftp_command_tracks),a 

    ; Send disk command to FTP server
    ld   hl, ftp_command_begin
    call send_command
    ld   hl,InputBuffer         ; Get name of the image from the input buffer
    inc  hl
    call send_command
    ld   hl, ftp_command_end
    call send_command

    call receive_byte          ; The first byte of the FTP server is a command code
    ld   e,a                   ; Store the received command code in E 
    cp   'P'                   ; P or lower means we have an error
    jp   c, error_close_connection  ; Jump to close connection if error

    cp   'U'                   ; U = send an image, "Overschrijven (J/N)?"
    jr   nz, check_for_send_image

    call receive_text         ; Get the text from the FTP server
    call yes_or_no_prompt      
    jp c, error_close_connection  ; C means Stop or No
    jp   start_sending_tracks

.check_for_send_image
    cp 'Q'                   ; Q = dump image
    jp z, start_sending_tracks

    call receive_text        ; All the rest indicates text from the FTP server
    jp Return2basic     

;------------------------------------
.start_sending_tracks
    ld hl,RomDiskIOHeader
    ld de,RamDiskIOHeader
    ld bc,$18
    ldir

    ld a,(JWSDriveNumber)
    ld (CalDrive),a
    ld (StpDrive),a
    ld (RdTrkDriveAndSide),a

    call fdc_init
    call DiskRecalibrate

    call set_interrupt_vector

    ld   hl, BufferStart              ; Load the start address of the RAM buffer into HL
    ld   (RdTrkLoadAddress),hl        

    ld   a,(JWSDriveNumber)           ; Use the drive number from JWS selection
    ld   (RdTrkDriveAndSide),a
    ld   (StpDrive),a
   
    xor a
    ld   (RdTrkSide),a               ; Start with side 0
    ld   (track_counter),a
    
.next_side
    ld   a,$1D                 ; New line
    call PrintA
    
    ld   hl,(save_cursor)            ; Restore cursor position before printing drive and side info
    ld   de,80
    or   a
    sbc  hl,de                        ; Move cursor back one line up
    ld   (Cursorpos),hl
    ld   hl, Drive_text
    call PrintStr
    call print_jws_drive_string
    call print_jws_side_string
    ld   hl,(Cursorpos)
    ld   (save_cursor),hl


    ld   a,1                         ; Tracks start at 1 !!!
.next_track
    ld   (RdTrkTrack),a

    call update_track_no_on_scr     ; Track on screen???
    call GoToTrack                  ; Move to the selected track on the disk

    call read_track_in_buffer       ; Load the selected track into RAM buffer
    call ReadIOState                ; Read FD controller status after reading the track

.continue_after_error
    call send_track_2_server        ; Send the loaded track over FTP   

    ld  a,(RdTrkTrack)              ; Read back the current track number
    ld  hl,JWSTracks                ; Load the address of the total number of tracks for the current disk
    inc a                           ; Next Track
    cp  (hl)                        ; Compare with total number of tracks
    jr  nz,next_track               ; If not reached the last track, continue with the next track

    ld  a,(JWSSides)               ; Read back the current side number
    cp  'S'                         ; "S" is single-sided disk, go next side if double-sided
    jr  z, stop_fdc  
    
    ld  a,(RdTrkSide)
    cp  1
    jr  z, stop_fdc

    inc a
    ld  (RdTrkSide),a
    
    ld  a,(RdTrkDriveAndSide)       ; Load the current drive number into A register
    xor $4                          ; toggle side bit 
    ld  (RdTrkDriveAndSide),a       ; Set the drive number for the next side
    ld  (StpDrive),a

    ld  a,1
    ld  (RdTrkTrack),a
    
    call DiskRecalibrate
    ; call GoToTrack                  ; Move to the selected track on the disk
    jr   next_side
    
; --- Stop FDC and return to BASIC after processing all sides of the disk or on error
.stop_fdc
    ld   a,$03
	out  (CTCCH0),A
	Rst  $20
	xor  A
	out  (DSKCTRL),A
	ei   
    
.error_close_connection
    xor a
    out (LineControl),a      ;  "On hook" to close connection
    ld a,e                   ; Do we need to report an error?
    or a                     ; Set zero flag if A is zero (no error) or not (error)
    call nz,PrintCasError
 
    jp Return2basic 

; --- Initialize FDC and CTC
.fdc_init
    di   
    ; Initialize CTC channels with value $01
    ld   a,$01
    out  (CTCCH0),a
    out  (CTCCH1),a
    out  (CTCCH2),a
    out  (CTCCH3),a

    ; Initialize disk controller and motor
    call DiskInit
    call SetMotorOn
    call Wait342ms
    ret

; --- Set interrupt vector for CTC channels ---
.set_interrupt_vector
    ld   hl,EmptyHandler            ; Install empty handler for CTC channel 0 interrupt
    ld   (CTCIntCH0),hl
    ld   HL,ISR2_disk_error         ; Install error handler for CTC channel 1 interrupt
    ld   (CTCIntCH1),hl
    ret  

;--- handle disk error interrupt
.ISR2_disk_error
    call ReadIOState                ; Read I/O state from diskcontroller after disk error

    ; Ask continue after disk error (send track with 0 bytes on error)
	ld   a,$03
	out  (CTCCH0),A
    rst $20
    ei
    
    ld   hl,disk_error_text
	call PrintStr
    call yes_or_no_prompt   
    jr c, stop_fdc   ; C means no (or stop)

    ld   hl,(save_cursor)      ; Restore cursor position from saved value and clear the line
    ld   (Cursorpos),hl
    ld   bc,79
.clear_char    
    ld  (hl),' '
    inc hl
    djnz clear_char
    xor a
    ld (CursorXpos),a

    ; Could not read track, but user chose to continue sent track found data
    
    call fdc_init       ; reinitialize interrupts, CTC and FDC
    jp  continue_after_error

; --- Read track from disk into buffer ---
.read_track_in_buffer
	call  set_interrupt_vector

	ld   hl,RdTrkCmdHeader
	call SendDriveCmd
	
	ld   a,$C5
	out  (CTCCH1),A
	ld   a,$01
	out  (CTCCH1),A
	
    ld   c,DSKIO
    ld   e,$10
    ld   b,$0
    ld   hl,BufferStart

    ld   a,$0D
    out  (DSKCTRL),a

.read_byte_from_fdc
    in   a,(DSKCTRL)
    rra  
    jr   nc,read_byte_from_fdc
    ini                     ;In (hl),(C) Inc HL Dec B
    jr   nz,read_byte_from_fdc
    dec  e
    jr   nz,read_byte_from_fdc

    ld   a,$0E
    out  (DSKCTRL),A
    ret  

; --- screen handling routines	
.print_jws_drive_string
    ld   hl,JWSDiskStr                ; Load the text of JWS drive string "aS xxTr drive n"
    call PrintStr                     ; Print the JWS disk string on screen
    
    ld   hl, JWSDriveNumber           ;  add drive number and side: number
    ld   a,(hl)
    and  a                            ; if 0 carry to 4
    jr   nz, not_drive_4
    set  2,a                          ; Set bit 2 if drive is 4
.not_drive_4    
    add  a,'0'
    Call PrintA
    ret 

.print_jws_side_string
    ld   hl, side_txt
    ld   a,(RdTrkSide)
    add  a,'0'
    ld   (side_no_txt),a
    call PrintStr
    ret

.update_track_no_on_scr
    ld  hl, BufferStart   ; Clear buffer first, to make sure no old data remains
    ld  de, BufferStart+1 
    ld  bc, $0FFF        ; (0x1000 - 1)
    ld  (hl), 0          
    ldir                

    ld   hl,(save_cursor)
    ld   de,80-11
    or a                             ; clear carry for SBC
    sbc hl,de                        ; track # is one line up on Xpos 11
    ld   a,(hl)
 	cp   a,'0'
 	jr   nz,track_not_null_digit

    dec hl
 	ld   a,(hl)
 	dec  a
 	ld   (hl),A
    inc hl

 	ld   a,'9'+1
   
 .track_not_null_digit
    dec  a
 	ld   (hl),a
 	ret 
    
; --- yes or no prompt routine ---
.yes_or_no_prompt    
    ld   hl, YesNoAnswer
    call PrintStr

.wait_for_key    
    call WaitForKey

    cp  $03                   ; Stop key pressed, return to Basic
    jr z, user_says_no         
    cp  $0d                   ; enter key pressed
    ret z

    res 5,a                   ; lower to upper case
    cp  'J'
    ret  z
    cp  'Y'
    ret  z
    cp  'N'
    jr z, user_says_no

    jr wait_for_key

.user_says_no    
    ld   a, ColorMagenta
    call PrintA
    ld   hl, NoText
    call PrintStr
    scf                     ; Set carry flag to indicate user said no
    ret

; --- Send file to FTP-sever via M2009  ---
.send_track_2_server
    ld   hl,track_counter       ; The trackcounter in the header counts over both sides
    call send_byte
    inc  (hl)              
    
    ld   hl,$1000                ; HL = end address - start address
    ld   (Counter),hl
    ld   hl,Counter
    call send_byte               ; Send Track length, little-endian
    inc  hl
    call send_byte

    ld   hl,Xbyte                ; Send 'X' byte indicating start of file
    call send_byte

    ld  hl,BufferStart
    ld  de,(Counter)
.send_file_loop
    ld  a,d
    or  e
    ret  z                       ; Done sending file

    push de
    call send_byte
    pop de
    inc hl
    dec de
    jr send_file_loop

; --- Send byte routine ---
.send_byte
    ld b,$20                 ; Set B for timeout of 9 seconds

.send_byte_loop
    in a,(SSCStatusA)        ; Read SSC B status to check for carrier status
    bit 3,a                  ; Check if bit 3 is set (still Data Carrier Detect flag)
    jr z, receive_error      ; Jump to receive error if carrier lost

    ld c,0
.send_byte_poll
    in a,(SSCStatusB)        ; Read SSC B status to check if ready to send
    bit 2,a                  ; Check if bit 2 is set (Tx buffer empty)
    jr nz, send_char_ready
    dec c
    jr nz, send_byte_poll
    call wait200ms           ; Give the M2009 time to process before retrying
    djnz send_byte_loop      ; Retry until timeout

    ld e,'I'                 ; Generate "Terugspoeltijd voorbij" (timeout) code "I"
    jp stop_fdc              ; stop FDC, close connection and return to BASIC

.send_char_ready
    ld a,(hl)
    out (SSCDataB),a         ; Send character to FTP server
    ret 


;--- receive byte routine ---
.receive_byte
    ld b,$40                ; Set B for timeout of 10 seconds
    in a,(SSCStatusA)       ; Read SSC status to check if data is available
    bit 0,a                 ; Check if bit 0 is set (Rx buffer full)
    jr z, no_byte_yet

    in a,(SSCDataA)         ; Read a byte from the FTP server
    ret

.no_byte_yet
    call wait200ms          ; Give the M2009 time to process before retrying
    
    in a,(SSCStatusA)       ; Read a byte from the FTP server
    bit 3,a                 ; Check if bit 3 is set (still Data Carrier Detect flag)
    jr z, receive_error 

    djnz receive_byte       ; Retry until timeout
    ld e,'L'                ; Generate "Einde van de band bij lezen" (timeout) code "L"
    jp stop_fdc             ; stop FDC, close connection and return to BASIC

.receive_error              ; Fall through to close connection
    ld e,'C'                ; Generate "Leesfout" (carrier lost) code "C"
    jp stop_fdc

; --- Send string routine ---
.send_command
    ; HL points to start of command after :#
    ld a,(hl)               ; Load character from HL
    or a                    ; Check for end of string
    ret z

    call send_byte
    inc hl                  ; Move to next character in HL
    jr send_command

;--- receive string routine ---
.receive_text
    ld e,0 
    call receive_byte       ; Receive a byte from the FTP server
    or a                    ; Check for end of string
    ret z

    call PrintA             ; Print the received character in screen
    jr receive_text         ; Continue receiving text until end of string

     
;------------ wait routines ------------
.wait200ms
    push bc
    ld b,63
    jr wait50ms_outer

.wait50ms_init
    push bc
    ld b,31
.wait50ms_outer
    ld c,$0                 ; loop is 1.636 ms per iteration
.wait50ms_inner
    dec c
    jr nz, wait50ms_inner
    djnz wait50ms_outer
    pop bc
    ret

; --- various variable and string definitions ---
.ftp_command_begin
    defm "FDUMP"
    defb '"'
    defb 0
 
.ftp_command_end
    defb '"'
.ftp_command_sides
    defb  'D'    
.ftp_command_tracks
    defb 0
    defb $0d        ; end of command (carriage return) mark
    defb 0

.Xbyte
    defb 'X'

.notfound_text
    defb ColorMagenta
    defm "Geen M2009-wifi module gevonden"
    defb 0              ; String End

.disk_error_text   
    defb ColorMagenta
    defm "Disk fout! Doorgaan"
    defb 0              ; String End

.send_disk_text
    defb ColorYellow
    defm "Copy disk naar FTP-server"
    defb $1D, ColorYellow
    defm "stuur"
    defb 0              ; String End

.name_text
    defb $1D
    defm " Naam"
    defb '"'
    defb 0              ; String End

.drive_text
    defb ColorYellow
    defm "Disk:"
    defb 0              ; String End

.side_txt
    defm " side "
.side_no_txt
    defb 0              
    defb $0d
    defb $0a
    defb $1d            ; new line
    defb 0              ; String End

.track_counter
    defb 0              ; Track counter initialized to 0

.save_cursor
    defw 0              ; Cursor position, copy from $60B1

.program_end
defs $400  + $100 - program_end  ; Fill up to 1024 bytes (+ 256 bytes for header) 