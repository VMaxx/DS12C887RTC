; ******************************************************************************
;
; DS12C887 RTC - GEOS 2.0 (C64) clock driver for a DS12C887 RTC cartridge
;
; Hardware: DS12C887 at I/O1, $DE00 = address (register select) port,
;                                $DE01 = data port
;
; Built as a GEOS AUTO_EXEC file. Put it on your GEOS boot disk; at every
; boot GEOS runs it, it reads the date and time from the RTC and sets:
;
;   * the GEOS date/time variables (year, month, day, hour, minutes, seconds)
;   * the CIA #1 time-of-day clock, which GEOS uses to keep the time running
;
; then hands control back to the boot sequence (jmp EnterDeskTop, which GEOS
; points at the rest of the boot while it runs auto-exec files). If you
; double-click it on the deskTop it does the same and returns to the deskTop.
;
; If no RTC is found, or it holds an invalid date/time, nothing is changed.
;
; The RTC may be in BCD or binary mode, 12 or 24 hour mode (register B
; DM and 24/12 bits); all four combinations are handled. Read only - the RTC
; itself is never changed (one NVRAM byte is briefly tested and restored).
;
; Build:  64tass --nostart -o ds12c887rtc.cvt ds12c887rtc.asm
;
; The output is a GEOS Convert (.cvt) file. Import it into a disk image with
; DirMaster, convert it with geoConvert/Convert 2.5 under GEOS, or add it to
; a .d64 with:  python cvt2d64.py ds12c887rtc.cvt your-boot-disk.d64
;
; ******************************************************************************

        .cpu "6502"

; ------------------------------------------------------------------------------
; GEOS 2.0 (C64) symbols
; ------------------------------------------------------------------------------

EnterDeskTop    = $c22c         ; Jump table entry

year            = $8516         ; 0-99 (binary)
month           = $8517         ; 1-12
day             = $8518         ; 1-31
hour            = $8519         ; 0-23
minutes         = $851a         ; 0-59
seconds         = $851b         ; 0-59

CPU_DATA        = $01
IO_IN           = $35           ; RAM everywhere except I/O at $D000

AUTO_EXEC       = 14            ; GEOS file type
SEQUENTIAL      = 0             ; GEOS file structure
USR             = $83           ; CBM file type (closed USR)

APP_RAM         = $0400         ; Load address

; ------------------------------------------------------------------------------
; Hardware
; ------------------------------------------------------------------------------

RTC_ADDR        = $de00         ; DS12C887 register select
RTC_DATA        = $de01         ; DS12C887 data

RTC_SEC         = $00
RTC_MIN         = $02
RTC_HOUR        = $04
RTC_DATE        = $07
RTC_MONTH       = $08
RTC_YEAR        = $09
RTC_REGA        = $0a           ; Bit 7 = UIP (update in progress)
RTC_REGB        = $0b           ; Bit 2 = DM (1 = binary), bit 1 = 24/12
RTC_REGD        = $0d           ; Bit 7 = VRT (valid RAM and time), reads $80
RTC_TESTRAM     = $3f           ; Last NVRAM byte, used for detection

CIA1_TOD10      = $dc08         ; Tenths (writing this starts the clock)
CIA1_TODSEC     = $dc09         ; BCD
CIA1_TODMIN     = $dc0a         ; BCD
CIA1_TODHR      = $dc0b         ; BCD 1-12, bit 7 = PM (writing stops clock)
CIA1_CRB        = $dc0f         ; Bit 7 = 0: TOD writes set time, not alarm

; ------------------------------------------------------------------------------
; Directory-entry fields (used in the .cvt and by cvt2d64.py)
; ------------------------------------------------------------------------------

FILE_NAME       = "DS12C887 RTC"        ; Max 16 chars
CLASS_NAME      = "DS12C887 RTC"        ; Exactly 12 chars, then version
CLASS_VER       = "V1.0"
AUTHOR          = "Claude"

; ******************************************************************************
; CVT block 1: directory entry + signature (254 bytes)
; ******************************************************************************

        * = 0
cvt_dir
        .byte USR                       ; CBM file type
        .byte 0, 0                      ; First data track/sector (filled in)
        .text FILE_NAME
        .fill 16 - len(FILE_NAME), $a0  ; Name padded with shifted spaces
        .byte 0, 0                      ; Header track/sector (filled in)
        .byte SEQUENTIAL
        .byte AUTO_EXEC
        .byte 26, 12, 7, 12, 0          ; Date stamp: yy mm dd hh mm
        .word code_blocks + 1           ; Size in blocks (data + header)
        .text "PRG formatted GEOS file V1.0"
        .fill 254 - (* - cvt_dir), 0

; ******************************************************************************
; CVT block 2: GEOS file header (info block bytes 2-255, 254 bytes)
; ******************************************************************************

cvt_hdr                                 ; = header offset 2
        .byte 3                         ; Icon width in bytes
        .byte 21                        ; Icon height in lines
        .byte $80 + 63                  ; 63 bytes of uncompacted bitmap

icon_row .macro
        .byte (\1 >> 16) & $ff, (\1 >> 8) & $ff, \1 & $ff
        .endm

        #icon_row %111111111111111111111111
        #icon_row %100000000000000000000001
        #icon_row %100000001111111100000001
        #icon_row %100000110000100011000001
        #icon_row %100001000000100000100001
        #icon_row %100010000000100000010001
        #icon_row %100100000000100000001001
        #icon_row %100100000000100000001001
        #icon_row %101110000000100000011101
        #icon_row %100100000000111110001001
        #icon_row %100100000000000000001001
        #icon_row %100010000000000000010001
        #icon_row %100001000000100000100001
        #icon_row %100000110000100011000001
        #icon_row %100000001111111100000001
        #icon_row %100000000000000000000001
        #icon_row %100111001111101110000001
        #icon_row %100100100010010000000001
        #icon_row %100111000010010000000001
        #icon_row %100100100010001110000001
        #icon_row %111111111111111111111111

        .byte USR                       ; Offset 68: CBM file type
        .byte AUTO_EXEC                 ; Offset 69: GEOS file type
        .byte SEQUENTIAL                ; Offset 70: structure
        .word start                     ; Offset 71: load address
        .word code_end - 1              ; Offset 73: end address
        .word start                     ; Offset 75: start (init) address

hdr_class .text CLASS_NAME, CLASS_VER     ; Offset 77: class name (20 bytes)
        .fill 20 - (* - hdr_class), 0

hdr_author .text AUTHOR                    ; Offset 97: author (20 bytes)
        .fill 20 - (* - hdr_author), 0

        .fill $a0 - 2 - (* - cvt_hdr), 0

info    .text "Sets the GEOS clock at boot from "  ; Offset $a0: info text
        .text "a DS12C887 RTC at $DE00/$DE01.", 0
        .cerror * - info > 96, "Info text too long"
        .fill 254 - (* - cvt_hdr), 0

; ******************************************************************************
; CVT data blocks: the program
; ******************************************************************************

code_file
        .logical APP_RAM

start
        php
        sei
        lda CPU_DATA
        pha
        lda #IO_IN
        sta CPU_DATA

        jsr detect
        bcs done                        ; No RTC

        jsr readrtc
        jsr convert
        bcs done                        ; Invalid date/time

        jsr setgeos
        jsr settod

done
        pla
        sta CPU_DATA
        plp
        jmp EnterDeskTop                ; Next auto-exec / deskTop

; ------------------------------------------------------------------------------
; detect: C = 0 if a DS12C887 answers at $DE00/$DE01
;
; Register D must read $80 (VRT set, rest zero) and the last NVRAM byte must
; hold two test patterns. The NVRAM byte is restored afterwards.
; ------------------------------------------------------------------------------

detect
        ldx #RTC_REGD
        jsr rd
        cmp #$80
        bne nortc

        ldx #RTC_TESTRAM
        jsr rd
        sta tmp                         ; Save the NVRAM byte

        lda #$a5
        jsr wr
        jsr rd
        cmp #$a5
        bne restore
        lda #$5a
        jsr wr
        jsr rd
        cmp #$5a
restore
        php
        lda tmp
        jsr wr                          ; Put the NVRAM byte back
        plp
        bne nortc
        clc
        rts
nortc
        sec
        rts

; ------------------------------------------------------------------------------
; readrtc: copy the raw time/date registers (and register B) into rsec..regb
;
; Waits for UIP = 0, which guarantees at least 244us before the next update,
; then reads everything. Repeats if the seconds changed while reading.
; ------------------------------------------------------------------------------

readrtc
-       ldx #RTC_REGA
        jsr rd
        bmi -                           ; Update in progress

        ldy #NREGS - 1
-       ldx regnums,y
        jsr rd
        sta regs,y
        dey
        bpl -

        ldx #RTC_SEC
        jsr rd
        cmp rsec
        bne readrtc                     ; Seconds rolled over: read again
        rts

regnums .byte RTC_SEC, RTC_MIN, RTC_HOUR, RTC_DATE, RTC_MONTH, RTC_YEAR
        .byte RTC_REGB

; ------------------------------------------------------------------------------
; convert: raw registers -> binary, 24-hour; C = 1 if out of range
; ------------------------------------------------------------------------------

convert
        lda rhour                       ; Split off the 12-hour PM flag
        and #$80
        sta pm
        lda regb
        and #%00000010
        beq +                           ; 12-hour mode: bit 7 = PM
        lda #0
        sta pm                          ; 24-hour mode: no PM flag
+       lda rhour
        and #$7f
        sta rhour

        lda regb
        and #%00000100
        bne +                           ; DM = 1: already binary

        ldy #NREGS - 2                  ; BCD -> binary (not register B)
-       lda regs,y
        jsr bcd2bin
        sta regs,y
        dey
        bpl -
+
        lda regb
        and #%00000010
        bne chkrange                       ; 24-hour mode

        lda rhour                       ; 12-hour: 1-12 -> 0-23
        beq hour24
        cmp #13
        bcc hour12
hour24  bit pm                          ; 0 or 13+ without PM: the chip is
        bpl chkrange                    ; really keeping 24-hour time (VICE
        bmi bad                         ; does this with register B = $00)

hour12  cmp #12
        bne +
        lda #0                          ; 12 AM = 0, 12 PM = 12
+       bit pm
        bpl +
        clc
        adc #12
+       sta rhour

chkrange ldy #NREGS - 2                  ; Range checks
-       lda regs,y
        cmp minval,y
        bcc bad
        cmp maxval,y
        bcs bad
        dey
        bpl -
        clc
        rts
bad
        sec
        rts

;               sec min hour date month year
minval  .byte   0,  0,  0,   1,   1,    0
maxval  .byte   60, 60, 24,  32,  13,   100   ; Exclusive

; ------------------------------------------------------------------------------
; setgeos: store the date and time in the GEOS kernal variables
; ------------------------------------------------------------------------------

setgeos
        lda ryear
        sta year
        lda rmonth
        sta month
        lda rdate
        sta day
        lda rhour
        sta hour
        lda rmin
        sta minutes
        lda rsec
        sta seconds
        rts

; ------------------------------------------------------------------------------
; settod: set the CIA #1 TOD clock (BCD, 12-hour + PM flag), which GEOS reads
; in its interrupt to keep the time variables up to date
; ------------------------------------------------------------------------------

settod
        lda CIA1_CRB
        and #$7f
        sta CIA1_CRB                    ; TOD writes set the time, not alarm

        lda #0
        sta pm
        lda rhour                       ; 0-23 -> 1-12 + PM
        cmp #12
        bcc +
        sbc #12
        ldx #$80
        stx pm
+       cmp #0
        bne +
        lda #12
+       jsr bin2bcd
        ora pm
        cmp #$12                        ; The 6526 flips the PM flag when
        beq +                           ; hour 12 is written, so pre-flip it
        cmp #$92
        bne ++
+       eor #$80
+       sta CIA1_TODHR                  ; Stops the TOD clock

        lda rmin
        jsr bin2bcd
        sta CIA1_TODMIN
        lda rsec
        jsr bin2bcd
        sta CIA1_TODSEC
        lda #0
        sta CIA1_TOD10                  ; Restarts the TOD clock
        rts

; ------------------------------------------------------------------------------
; Helpers
; ------------------------------------------------------------------------------

rd                                      ; A = RTC register X
        stx RTC_ADDR
        lda RTC_DATA
        rts

wr                                      ; RTC register X = A
        stx RTC_ADDR
        sta RTC_DATA
        rts

bcd2bin                                 ; A = BCD 00-99 -> binary
        pha
        and #$f0
        lsr
        sta tmp                         ; tens * 8
        lsr
        lsr                             ; tens * 2
        clc
        adc tmp
        sta tmp                         ; tens * 10
        pla
        and #$0f
        clc
        adc tmp
        rts

bin2bcd                                 ; A = binary 0-99 -> BCD
        ldx #0
-       cmp #10
        bcc +
        sbc #10
        inx
        bne -
+       sta tmp
        txa
        asl
        asl
        asl
        asl
        ora tmp
        rts

; ------------------------------------------------------------------------------
; Variables
; ------------------------------------------------------------------------------

regs                                    ; Same order as regnums
rsec    .byte 0
rmin    .byte 0
rhour   .byte 0
rdate   .byte 0
rmonth  .byte 0
ryear   .byte 0
regb    .byte 0
NREGS   = * - regs

pm      .byte 0
tmp     .byte 0

code_end
        .endlogical

code_len    = code_end - start
code_blocks = (code_len + 253) / 254
