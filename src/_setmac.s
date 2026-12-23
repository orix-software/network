; setmac : displays or changes the mac address of the CH395
;
; Usage : setmac                      displays the current address
;         setmac xx:xx:xx:xx:xx:xx    writes a new address (a confirmation is asked)
;
; The address is stored by the CH395 in its EEPROM : it is kept when the Oric is switched off. It
; is needed when the address was lost (FF everywhere) : the switches drop all the frames sent.
;
; ROM : nothing is written into the bank, only in userzp and in a malloc.

.include "telestrat.inc"

.include "SDK_print.mac"
.include "SDK_conio.mac"
.include "SDK_memory.mac"
.include "SDK_mainargs.mac"

.include "ch395.inc"
.include "network.inc"

.import search_chip
.import ch395_get_mac_adress
.import ch395_set_mac_adress

.export _setmac

SETMAC_SIZE        = 6                        ; Bytes of a mac address

; Offsets in the buffer
SETMAC_CURRENT     = 0                        ; Address read in the CH395
SETMAC_NEW         = SETMAC_SIZE              ; Address given by the user
SETMAC_BUFFER_SIZE = SETMAC_SIZE + SETMAC_SIZE

.proc _setmac
    setmac_argv   := userzp     ; 2 bytes
    setmac_argc   := userzp + 2 ; 1 byte
    setmac_arg    := userzp + 3 ; 2 bytes : ptr to the address given by the user
    setmac_buf    := userzp + 5 ; 2 bytes : malloc (SETMAC_BUFFER_SIZE)
    setmac_index  := userzp + 7 ; 1 byte  : offset in the buffer
    setmac_pos    := userzp + 8 ; 1 byte  : offset in the argument
    setmac_digit  := userzp + 9 ; 1 byte

    initmainargs setmac_argv, setmac_argc, 0

    lda     setmac_argc
    cmp     #$03
    bcc     @check_card
    print   str_setmac_usage
    rts

@check_card:
    jsr     search_chip
    cmp     #CH395_DETECTED
    beq     @card_detected
    print   str_setmac_no_card
    rts

@card_detected:
    malloc  #SETMAC_BUFFER_SIZE, setmac_buf
    lda     setmac_buf
    ora     setmac_buf + 1
    bne     @malloc_ok
    print   str_setmac_oom
    rts

@malloc_ok:
    lda     setmac_argc
    cmp     #$02
    beq     @read_argument

    ; No argument : display only
    jsr     read_current
    print   str_setmac_current
    lda     #SETMAC_CURRENT
    jsr     print_mac
    jmp     @free

@read_argument:
    getmainarg #1, (setmac_argv)
    sta     setmac_arg
    sty     setmac_arg + 1

    jsr     parse_mac
    bcc     @valid
    print   str_setmac_bad
    jmp     @free

@valid:
    jsr     read_current
    print   str_setmac_current
    lda     #SETMAC_CURRENT
    jsr     print_mac
    print   str_setmac_new
    lda     #SETMAC_NEW
    jsr     print_mac

    print   str_setmac_confirm
    cgetc
    pha
    crlf
    pla
    and     #%11011111            ; Uppercase
    cmp     #'Y'
    beq     @write
    print   str_setmac_cancelled
    jmp     @free

@write:
    clc
    lda     setmac_buf
    adc     #SETMAC_NEW
    pha
    lda     setmac_buf + 1
    adc     #$00
    tax
    pla
    jsr     ch395_set_mac_adress

    ; The CH395 needs 100 ms to write its EEPROM
    ldx     #$03
@wait_eeprom:
    txa
    pha
    jsr     wait_100ms
    pla
    tax
    dex
    bne     @wait_eeprom

    ; Read it again
    jsr     read_current
    lda     #$00
    sta     setmac_index

@compare:
    ldy     setmac_index
    lda     (setmac_buf),y        ; SETMAC_CURRENT = 0
    pha
    tya
    clc
    adc     #SETMAC_NEW
    tay
    pla
    cmp     (setmac_buf),y
    bne     @not_confirmed
    inc     setmac_index
    lda     setmac_index
    cmp     #SETMAC_SIZE
    bne     @compare

    print   str_setmac_done
    jmp     @free

@not_confirmed:
    print   str_setmac_not_confirmed

@free:
    mfree   (setmac_buf)
    rts

read_current:
    ; Reads the address of the CH395 in the buffer
    lda     setmac_buf            ; SETMAC_CURRENT = 0
    ldx     setmac_buf + 1
    jmp     ch395_get_mac_adress

parse_mac:
    ; Converts the argument (6 * 2 hexadecimal digits, separated by ':' or '-') into SETMAC_NEW.
    ; Returns C = 1 if it is not a valid address for a card
    lda     #SETMAC_NEW
    sta     setmac_index
    lda     #$00
    sta     setmac_pos

@next_byte:
    jsr     parse_digit
    bcs     @invalid
    asl
    asl
    asl
    asl
    sta     setmac_digit
    jsr     parse_digit
    bcs     @invalid
    ora     setmac_digit
    ldy     setmac_index
    sta     (setmac_buf),y

    inc     setmac_index
    ldy     setmac_pos
    inc     setmac_pos
    lda     setmac_index
    cmp     #SETMAC_BUFFER_SIZE
    beq     @end_of_string

    lda     (setmac_arg),y
    cmp     #':'
    beq     @next_byte
    cmp     #'-'
    beq     @next_byte

@invalid:
    sec
    rts

@end_of_string:
    lda     (setmac_arg),y
    bne     @invalid

    ; Bit 0 of the first byte : multicast address (FF:FF:FF:FF:FF:FF too), not valid for a card
    ldy     #SETMAC_NEW
    lda     (setmac_buf),y
    lsr
    bcs     @invalid

    ; 00:00:00:00:00:00 is not valid
    lda     #$00
@or_bytes:
    ora     (setmac_buf),y
    iny
    cpy     #SETMAC_BUFFER_SIZE
    bne     @or_bytes
    cmp     #$00
    beq     @invalid
    clc
    rts

parse_digit:
    ; Reads the next hexadecimal digit of the argument. Returns its value in A, C = 1 if it is bad
    ldy     setmac_pos
    lda     (setmac_arg),y
    inc     setmac_pos
    cmp     #'0'
    bcc     @bad_digit
    cmp     #'9' + 1
    bcc     @decimal
    and     #%11011111            ; Uppercase
    cmp     #'A'
    bcc     @bad_digit
    cmp     #'F' + 1
    bcs     @bad_digit
    sbc     #'A' - 10 - 1         ; C = 0
    clc
    rts

@decimal:
    and     #$0F                  ; C = 0
    rts

@bad_digit:
    sec
    rts

print_mac:
    ; A : offset of the address in the buffer. Displays it and a new line
    sta     setmac_index
    ldx     #SETMAC_SIZE

@next_mac_byte:
    txa
    pha
    ldy     setmac_index
    lda     (setmac_buf),y
    jsr     print_hex8
    inc     setmac_index
    pla
    tax
    dex
    beq     @mac_done
    txa
    pha
    print   #':'
    pla
    tax
    jmp     @next_mac_byte

@mac_done:
    crlf
    rts

print_hex8:
    ; Displays A in hexadecimal (2 lowercase digits)
    pha
    lsr
    lsr
    lsr
    lsr
    jsr     print_nibble
    pla
    and     #$0F

print_nibble:
    cmp     #10
    bcc     @digit
    adc     #'a' - 10 - 1 ; C = 1
    bne     @out          ; Always

@digit:
    adc     #'0'          ; C = 0

@out:
    BRK_TELEMON XWR0
    rts

wait_100ms:
    ; Software loop (1 MHz), same as netchk
    ldy     #78
    ldx     #$00

@loop:
    dex
    bne     @loop ; 256 * 5 cycles
    dey
    bne     @loop
    rts
.endproc

str_setmac_usage:
    .byte "usage: setmac [xx:xx:xx:xx:xx:xx]", $0D, $0A, 0

str_setmac_no_card:
    .byte "setmac: no network card (CH395)", $0D, $0A, 0

str_setmac_oom:
    .byte "setmac: out of memory", $0D, $0A, 0

str_setmac_bad:
    .byte "setmac: invalid mac address", $0D, $0A
    .byte "example: setmac 02:4f:52:49:43:02", $0D, $0A, 0

str_setmac_current:
    .asciiz "current "

str_setmac_new:
    .asciiz "new     "

str_setmac_confirm:
    .asciiz "Write it in the CH395 (y/n) ? "

str_setmac_cancelled:
    .byte "Cancelled", $0D, $0A, 0

str_setmac_done:
    .byte "Done. Switch the Oric off and on", $0D, $0A, 0

str_setmac_not_confirmed:
    .byte "Not confirmed. Switch the Oric off and", $0D, $0A
    .byte "on, then check with setmac", $0D, $0A, 0
