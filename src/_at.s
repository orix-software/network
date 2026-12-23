; at : sends a command to the modem connected with an USB / RS232 cable, and displays the answer
;
; Usage : at [-e] [-b speed] [command]
;
;   at                      sends "at+ver=?"
;   at at+netmode=?         sends "at+netmode=?"
;   at -b 115200 AT+GMR       the speed of ppp0 by default (9600, see ifcfg)
;   at -e at+ver=?          leaves the transparent mode of the HLK-RM04 first
;
; Written for the HLK-RM04 (Hi-Link), and works with the modems which end with "OK" or "ERROR".
;
; The cable is managed by the bank usbcore, with its service "serial" (kernel : docs/services.md).
; The end of the answer is a line "ok", "error" or "fail" (any case), or a timeout : the HLK-RM04
; sends no "ok" after the value of a question (at+ver=?). Ctrl+C stops.
;
; The data are in a malloc and in userzp : usbcore can't read this bank.

.include "telestrat.inc"

.include "SDK_print.mac"
.include "SDK_conio.mac"
.include "SDK_memory.mac"

.include "network.inc"
.include "service.inc"
.include "usb_service.inc"
.include "at.inc"

.import ppp0_speed

.export _at
.export at_open, call_service, set_buffer, leave_transparent_mode ; ppp0.s
.export parse_speed, skip_spaces                                  ; _ifcfg.s

.proc _at
    ; The command line is read directly : the quotes must be sent to the modem (AT+CWJAP="ssid",...)
    sta     at_cmdline
    sty     at_cmdline + 1

    malloc  #AT_BUFFER_SIZE, at_buf
    lda     at_buf
    ora     at_buf + 1
    bne     @malloc_ok
    print   str_at_oom
    rts

@malloc_ok:
    jsr     parse_command_line
    bcc     @parsed
    print   str_at_usage
    jmp     @free

@parsed:
    jsr     at_open
    beq     @opened
    jsr     print_error
    jmp     @free

@opened:
    lda     at_escape
    beq     @send
    jsr     leave_transparent_mode
    beq     @send
    jsr     print_error
    jmp     @close

@send:
    lda     #AT_TX
    ldx     at_length
    jsr     set_buffer
    lda     #SERIAL_WRITE
    jsr     call_service
    beq     @sent
    jsr     print_error
    jmp     @close

@sent:
    jsr     display_answer

@close:
    lda     #SERIAL_CLOSE
    jsr     call_service

@free:
    mfree   (at_buf)
    rts
.endproc

; Read the options, and copy the command in AT_TX with CR LF
; Returns C = 1 if the command line is wrong
.proc parse_command_line
    ldx     #$03
@default:
    lda     ppp0_speed,x
    sta     at_speed,x
    dex
    bpl     @default

    ldy     #$00
    sty     at_query
    sty     at_escape
@skip_name:
    lda     (at_cmdline),y
    beq     @copy_command
    cmp     #' '
    beq     @options
    iny
    bne     @skip_name

@options:
    jsr     skip_spaces
    cmp     #'-'
    bne     @copy_command
    iny
    lda     (at_cmdline),y
    cmp     #'e'
    beq     @option_escape
    cmp     #'b'
    bne     @usage
    iny
    lda     (at_cmdline),y
    cmp     #' '
    bne     @usage
    jsr     skip_spaces
    jsr     parse_speed
    bcc     @options
@usage:
    sec
    rts

@option_escape:
    iny
    lda     (at_cmdline),y
    beq     @escape_set
    cmp     #' '
    bne     @usage
@escape_set:
    inc     at_escape
    bne     @options

@copy_command:
    sty     at_pos                  ; Position in the command line
    lda     #AT_TX
    sta     at_count                ; Position in the buffer
    lda     (at_cmdline),y
    bne     @copy

    ; No command : ask the version
    ldx     #$00
    ldy     #AT_TX
@copy_default:
    lda     default_command,x
    beq     @default_copied
    sta     (at_buf),y
    inx
    iny
    bne     @copy_default
@default_copied:
    sty     at_count
    bne     @end_of_command

@copy:
    ldy     at_pos
    lda     (at_cmdline),y
    beq     @end_of_command
    inc     at_pos
    ldy     at_count
    sta     (at_buf),y
    inc     at_count
    lda     at_count
    cmp     #AT_BUFFER_SIZE - 2     ; Keep 2 bytes for CR LF
    bne     @copy
    beq     @usage

@end_of_command:
    ldy     at_count
    dey
    lda     (at_buf),y
    iny
    cmp     #'?'
    bne     @not_a_query
    inc     at_query
@not_a_query:
    lda     #$0D
    sta     (at_buf),y
    iny
    lda     #$0A
    sta     (at_buf),y
    iny
    tya
    sec
    sbc     #AT_TX
    sta     at_length
    clc
    rts
.endproc

; Y = position in the command line. Returns A = first character which is not a space
skip_spaces:
    lda     (at_cmdline),y
    cmp     #' '
    bne     @end
    iny
    bne     skip_spaces
@end:
    rts

; Read a decimal number in at_speed. Y = position in the command line, updated
; Returns C = 1 if it is not a number
.proc parse_speed
    lda     #$00
    sta     at_speed
    sta     at_speed + 1
    sta     at_speed + 2
    sta     at_speed + 3

@next_digit:
    lda     (at_cmdline),y
    beq     @end
    cmp     #' '
    beq     @end
    sec
    sbc     #'0'
    cmp     #10
    bcs     @out                    ; C = 1
    pha

    ; at_speed = (at_speed * 4 + at_speed) * 2 + digit
    ldx     #$03
@save:
    lda     at_speed,x
    sta     at_tmp,x
    dex
    bpl     @save
    jsr     double
    jsr     double
    ldx     #$00
    clc
@add:
    lda     at_speed,x
    adc     at_tmp,x
    sta     at_speed,x
    inx
    txa
    eor     #$04                    ; C is not modified
    bne     @add
    jsr     double

    pla
    clc
    adc     at_speed
    sta     at_speed
    ldx     #$01
@carry:
    bcc     @added
    lda     at_speed,x
    adc     #$00
    sta     at_speed,x
    inx
    txa
    eor     #$04
    bne     @carry
@added:
    iny
    bne     @next_digit

@end:
    ; 0, or no digit : wrong
    lda     at_speed
    ora     at_speed + 1
    ora     at_speed + 2
    ora     at_speed + 3
    cmp     #$01                    ; C = 0 if A = 0
    lda     #$00
    rol
    eor     #$01
    lsr                             ; C = 1 if the speed is 0
@out:
    rts

double:
    asl     at_speed
    rol     at_speed + 1
    rol     at_speed + 2
    rol     at_speed + 3
    rts
.endproc

; Open the cable. at_buf : malloc, at_speed : bauds
; Returns A = result, Z = 1 if A = SERVICE_OK
.proc at_open
    ldx     #(str_serial - service_names)
    jsr     find_service
    bne     @found
    lda     #AT_ERR_NO_SERVICE
    rts

@found:
    ldx     #$03
    ldy     #AT_CALL + usb_service_call::speed + 3
@copy_speed:
    lda     at_speed,x
    sta     (at_buf),y
    dey
    dex
    bpl     @copy_speed
    lda     #SERIAL_OPEN
    jmp     call_service
.endproc

; X = offset of the name in service_names. The handle is stored in the parameters
; Returns Z = 1 if there is no bank with this service
.proc find_service
    ; The name must be in the main RAM : the other banks can't read this one
    ldy     #AT_NAME
@copy:
    lda     service_names,x
    sta     (at_buf),y
    beq     @copied
    inx
    iny
    bne     @copy

@copied:
    lda     at_buf + 1
    tay
    clc
    lda     at_buf
    adc     #AT_NAME
    tax
    bcc     @no_carry
    iny
@no_carry:
    lda     #KERNEL_SERVICE_FIND
    BRK_TELEMON KERNEL_XBANK

    ; A kernel without services returns A unchanged : the status is checked by call_service
    ldy     #AT_CALL + kernel_service_call::handle
    sta     (at_buf),y
    cmp     #$00
    rts
.endproc

; A = function. Returns A = result, Y = value of the service, Z = 1 if A = SERVICE_OK
.proc call_service
    ldy     #AT_CALL + kernel_service_call::function
    sta     (at_buf),y
    iny                             ; status
    lda     #$FF
    sta     (at_buf),y

    ldx     at_buf                  ; AT_CALL = 0
    ldy     at_buf + 1
    lda     #KERNEL_SERVICE_CALL
    BRK_TELEMON KERNEL_XBANK
    sta     at_tmp
    sty     at_tmp + 1

    ldy     #AT_CALL + kernel_service_call::status
    lda     (at_buf),y
    beq     @called
    lda     #AT_ERR_NO_SERVICE
    rts
@called:
    ldy     at_tmp + 1
    lda     at_tmp
    rts
.endproc

; A = offset of the data in the malloc, X = length
.proc set_buffer
    clc
    adc     at_buf
    ldy     #AT_CALL + usb_service_call::buffer
    sta     (at_buf),y
    iny
    lda     at_buf + 1
    adc     #$00
    sta     (at_buf),y
    iny
    txa
    sta     (at_buf),y              ; length
    rts
.endproc

; Display what is received until the end of the answer
.proc display_answer
    lda     #$00
    sta     at_line_len
    lda     #AT_TIMEOUT_FIRST
    sta     at_timeout
    lda     TIMEUD
    sta     at_last

@read:
    asl     KBDCTC                  ; Ctrl+C
    bcc     @no_ctrl_c
    crlf
    rts

@no_ctrl_c:
    lda     #AT_RX
    ldx     #AT_RX_SIZE
    jsr     set_buffer
    lda     #SERIAL_READ
    jsr     call_service
    beq     @read_ok
    jmp     print_error

@read_ok:
    sty     at_count
    cpy     #$00
    bne     @received

    ; TIMEUD is decremented 10 times per second
    sec
    lda     at_last
    sbc     TIMEUD
    cmp     at_timeout
    bcc     @read
    lda     at_timeout
    cmp     #AT_TIMEOUT_FIRST
    beq     @no_answer
    lda     at_line_len             ; The last line is not finished
    beq     @end
    crlf
    rts
@no_answer:
    print   str_at_timeout
    rts

@received:
    lda     TIMEUD
    sta     at_last
    lda     at_timeout
    cmp     #AT_TIMEOUT_FIRST
    bne     @timeout_set
    ldx     #AT_TIMEOUT_NEXT
    lda     at_query
    beq     @set_timeout
    ldx     #AT_TIMEOUT_QUERY
@set_timeout:
    stx     at_timeout
@timeout_set:

    lda     #AT_RX
    sta     at_pos
@next_char:
    ldy     at_pos
    lda     (at_buf),y
    jsr     display_char
    bcs     @end                    ; Last line of the answer
    inc     at_pos
    dec     at_count
    bne     @next_char
    beq     @read

@end:
    rts
.endproc

; Display A, and look for the last line of an answer. Returns C = 1 at the end of this line
.proc display_char
    cmp     #$0A
    beq     @end_of_line
    cmp     #$0D
    beq     @display
    cmp     #' '
    bcc     @out                    ; Other control characters : ignored, C = 0
    cmp     #$7F
    bcs     @ignore

    pha
    cmp     #' '
    bne     @store
    ; After the echo of the command (at+...), the result can be on the same line
    ldx     at_line_len
    cpx     #$02
    bcc     @store
    jsr     is_echo
    bne     @store
    lda     #$00
    sta     at_line_len
    beq     @stored

@store:
    cmp     #'a'
    bcc     @upper
    cmp     #'z' + 1
    bcs     @upper
    and     #$DF
@upper:
    ldx     at_line_len
    cpx     #AT_LINE_SIZE
    bcs     @too_long
    sta     at_line,x
@too_long:
    inc     at_line_len
    bne     @stored
    dec     at_line_len             ; 255 max
@stored:
    pla
@display:
    BRK_TELEMON XWR0
@ignore:
    clc
@out:
    rts

@end_of_line:
    BRK_TELEMON XWR0

    ldx     #$00
@next_word:
    ; X = first character of the word
    ldy     #$00
@compare:
    lda     last_lines,x
    beq     @end_of_word
    cpy     at_line_len
    bcs     @different
    cmp     at_line,y
    bne     @different
    inx
    iny
    bne     @compare

@end_of_word:
    cpy     at_line_len
    beq     @found
@different:
    ; Go to the next word
    lda     last_lines,x
    beq     @skip_zero
    inx
    bne     @different
@skip_zero:
    inx
    lda     last_lines,x
    bne     @next_word

    ; A question : the value is received, "ok" is perhaps never sent
    lda     at_query
    beq     @next_line
    lda     at_line_len
    beq     @next_line
    jsr     is_echo
    beq     @next_line
    lda     #AT_TIMEOUT_VALUE
    sta     at_timeout

@next_line:
    lda     #$00
    sta     at_line_len
    clc
    rts

@found:
    sec
    rts
.endproc

; Returns Z = 1 if the current line starts with "AT". A is kept
.proc is_echo
    ldx     at_line
    cpx     #'A'
    bne     @end
    ldx     at_line + 1
    cpx     #'T'
@end:
    rts
.endproc

; HLK-RM04 : "+++", 500 ms (400 to 600), 3 ESC, with more than 10 ms between the bytes.
; It works only if the module was configured with at+escape=1.
; Returns A = result of the service, Z = 1 if A = SERVICE_OK
.proc leave_transparent_mode
    ; Start just after a tick of the clock : the 4 ticks below and the waits are then about 460 ms
    lda     TIMEUD
@wait_tick:
    cmp     TIMEUD
    beq     @wait_tick

    lda     #'+'
    jsr     send_3_times
    bne     escape_end

    lda     TIMEUD
    sta     at_last
@wait_500_ms:
    sec
    lda     at_last
    sbc     TIMEUD
    cmp     #$04
    bcc     @wait_500_ms

    lda     #$1B
    jsr     send_3_times
    bne     escape_end

    ; If the module was already in AT mode, these bytes are the start of a wrong command : end it,
    ; and ignore the answer
    lda     #$0D
    ldx     #$01
    jsr     send_x_times
    bne     escape_end
    lda     TIMEUD
    sta     at_last
@ignore:
    lda     #AT_RX
    ldx     #AT_RX_SIZE
    jsr     set_buffer
    lda     #SERIAL_READ
    jsr     call_service
    bne     escape_end
    sec
    lda     at_last
    sbc     TIMEUD
    cmp     #$04
    bcc     @ignore
    lda     #SERVICE_OK
    rts

send_3_times:
    ldx     #$03
send_x_times:
    stx     at_count
    ldy     #AT_RX
    sta     (at_buf),y
@send:
    jsr     wait_20_ms
    lda     #AT_RX
    ldx     #$01
    jsr     set_buffer
    lda     #SERIAL_WRITE
    jsr     call_service
    bne     escape_end
    dec     at_count
    bne     @send
    jsr     wait_20_ms
    lda     #SERVICE_OK
escape_end:
    rts

wait_20_ms:
    ldx     #16
    ldy     #$00
@wait:
    dey
    bne     @wait
    dex
    bne     @wait
    rts
.endproc

; Display the error A of the service "serial"
.proc print_error
    cmp     #AT_ERR_NO_SERVICE
    bne     @check_no_device
    print   str_at_no_service
    rts

@check_no_device:
    cmp     #SERIAL_ERR_NO_DEVICE
    bne     @check_not_supported
    print   str_at_no_device
    rts

@check_not_supported:
    cmp     #SERIAL_ERR_NOT_SUPPORTED
    beq     @not_supported
@usb_error:
    pha
    print   str_at_error
    pla
    jsr     print_hex
    crlf
    rts

@not_supported:
    ; Ask to the service "usb" what is connected
    ldx     #(str_usb - service_names)
    jsr     find_service
    lda     #AT_RX
    ldx     #AT_RX_SIZE
    jsr     set_buffer
    iny                             ; index
    lda     #$00
    sta     (at_buf),y
    lda     #USB_GET_DEVICE
    jsr     call_service
    bne     @usb_error

    print   str_at_not_supported
    ldy     #AT_RX + AT_DEVICE_VENDOR
    jsr     print_hex16
    print   #':'
    ldy     #AT_RX + AT_DEVICE_PRODUCT
    jsr     print_hex16
    crlf
    rts

; Y = offset of a little endian value in the malloc
print_hex16:
    sty     at_pos
    iny
    lda     (at_buf),y
    jsr     print_hex
    ldy     at_pos
    lda     (at_buf),y

print_hex:
    pha
    lsr
    lsr
    lsr
    lsr
    jsr     @digit
    pla
    and     #$0F
@digit:
    tax
    lda     hex_digits,x
    BRK_TELEMON XWR0
    rts
.endproc

default_command:
    .asciiz "at+ver=?"

hex_digits:
    .byte   "0123456789abcdef"

service_names:
str_serial:
    .asciiz "serial"
str_usb:
    .asciiz "usb"

; In upper case. An empty word ends the list
last_lines:
    .byte   "OK", 0, "ERROR", 0, "FAIL", 0, 0

str_at_usage:
    .byte "usage: at [-e] [-b speed] [command]", $0D, $0A, 0

str_at_no_service:
    .byte "at: bank usbcore not found", $0D, $0A, 0

str_at_no_device:
    .byte "at: no USB device", $0D, $0A, 0

str_at_not_supported:
    .byte "at: not a PL2303 cable: ", 0

str_at_error:
    .byte "at: USB error ", 0

str_at_timeout:
    .byte "at: no answer", $0D, $0A, 0

str_at_oom:
    .byte "at: out of memory", $0D, $0A, 0
