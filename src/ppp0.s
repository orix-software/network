; ppp0 : the modem (HLK-RM04) connected with the USB / RS232 cable, managed by the bank usbcore
;
; What is known about it is kept in this bank : ifcfg displays it without using the USB port, so
; without disturbing the files (the CH376 manages both).
; It is why the bank must be in RAM. In a ROM bank, everything works except ppp0.
;
; ppp0_update  : asks the modem (netchk at boot, "ifcfg ppp0 up")
; ppp0_display : displays what is known (ifcfg)
;
; The answers are kept as texts, as the modem sends them ("ip,mask,gateway").
;
; The exchanges with usbcore still use a malloc, freed at the end : a bank can't read another one.

.include "telestrat.inc"

.include "SDK_print.mac"
.include "SDK_conio.mac"
.include "SDK_memory.mac"

.include "network.inc"
.include "service.inc"
.include "usb_service.inc"
.include "at.inc"

.import at_open, call_service, set_buffer, leave_transparent_mode
.import str_ether, str_inet, str_mask, str_gw, str_dns

.export ppp0_update, ppp0_display, ppp0_print_ip
.export ppp0_state, ppp0_speed
.export ppp0_ask, ppp0_net, ppp0_dns    ; ppp0_dns.s
.export QUERY_MODE, QUERY_PROTOCOL, QUERY_REMOTE_IP, QUERY_REMOTE_PORT

.import ppp0_saved_mode, ppp0_saved_protocol, ppp0_saved_ip, ppp0_saved_port

PPP0_ANSWER_TIMEOUT = 10                ; 1/10 s

; After at_open, the speed and the line of "at" are free
ppp0_dest   := at_speed                 ; 2 bytes : where the answer is stored
ppp0_len    := at_speed + 2             ; 1 byte
ppp0_max    := at_speed + 3             ; 1 byte
ppp0_result := at_line                  ; 1 byte
ppp0_retry  := at_line + 1              ; 1 byte : 1 = leave the transparent mode if there is no answer

; ppp0_display
ppp0_ptr    := userzp                   ; 2 bytes
ppp0_pos    := userzp + 2               ; 1 byte
ppp0_label  := userzp + 3               ; 1 byte

.data

ppp0_speed:
    .dword  9600                        ; Changed by "ifcfg ppp0 up speed". "at" uses it too

.bss

ppp0_state:
    .res    1                           ; PPP0_NONE, PPP0_UP or PPP0_NO_ANSWER
ppp0_version:
    .res    32
ppp0_mac:
    .res    40                          ; Two addresses : mac1,mac2
ppp0_net:
    .res    48                          ; ip,mask,gateway
ppp0_dns:
    .res    32                          ; dns1,dns2
ppp0_bss_end:

.code

; A = 1 : if there is no answer, try to leave the transparent mode. 0 : only ask
; Returns A = SERVICE_OK, an error of the service "serial", or AT_ERR_*
.proc ppp0_update
    sta     ppp0_retry

    ; Is the bank in RAM ?
    lda     ppp0_state
    eor     #$FF
    sta     ppp0_state
    cmp     ppp0_state
    beq     @in_ram
    lda     #AT_ERR_ROM
    rts

@in_ram:
    ; Forget everything : at boot, the RAM bank contains the state of the last session
    ldx     #ppp0_bss_end - ppp0_state
    lda     #$00                        ; PPP0_NONE
@clear:
    sta     ppp0_state - 1,x
    dex
    bne     @clear

    malloc  #AT_BUFFER_SIZE, at_buf
    lda     at_buf
    ora     at_buf + 1
    bne     @malloc_ok
    lda     #AT_ERR_NO_MEMORY
    rts

@malloc_ok:
    ldx     #$03
@speed:
    lda     ppp0_speed,x
    sta     at_speed,x
    dex
    bpl     @speed
    jsr     at_open
    sta     ppp0_result
    bne     @free

    ldx     #QUERY_VERSION
    jsr     ppp0_ask
    bcc     @answer
    lda     ppp0_retry
    beq     @no_answer
    jsr     leave_transparent_mode
    bne     @no_answer
    ldx     #QUERY_VERSION
    jsr     ppp0_ask
    bcc     @answer

@no_answer:
    lda     #PPP0_NO_ANSWER
    sta     ppp0_state
    lda     #AT_ERR_NO_ANSWER
    sta     ppp0_result
    bne     @close

@answer:
    lda     #PPP0_UP
    sta     ppp0_state

    ldx     #QUERY_MAC
    jsr     ppp0_ask
    ; The address received by the modem (DHCP), or else the one which is configured.
    ; at+net_dns returns the DNS of the configuration : they are not used with the DHCP
    ldx     #QUERY_WANIP
    jsr     ppp0_ask
    lda     ppp0_net
    beq     @no_wanip
    cmp     #','                        ; ",," : no address
    bne     @close
@no_wanip:
    ldx     #QUERY_IP
    jsr     ppp0_ask
    ldx     #QUERY_DNS
    jsr     ppp0_ask

@close:
    lda     #SERIAL_CLOSE
    jsr     call_service
@free:
    mfree   (at_buf)
    lda     ppp0_result
    rts
.endproc

; Send the question X (offset in the table queries), and store the value.
; The modem sends : the echo of the question, then the value, on the same line or on the next one.
; Returns C = 1 if there is no value (the text is then empty)
.proc ppp0_ask
    lda     queries + 2,x
    sta     ppp0_dest
    lda     queries + 3,x
    sta     ppp0_dest + 1
    lda     queries + 4,x
    sta     ppp0_max
    lda     queries + 1,x
    pha
    lda     queries,x
    tax
    pla
    stx     at_cmdline
    sta     at_cmdline + 1

    ; The question, with CR LF
    lda     #AT_TX
    sta     at_pos
    ldy     #$00
    sty     ppp0_len
    sty     at_query                    ; 0 : the echo is not finished
@copy:
    lda     (at_cmdline),y
    beq     @copied
    sty     at_count
    ldy     at_pos
    sta     (at_buf),y
    inc     at_pos
    ldy     at_count
    iny
    bne     @copy
@copied:
    ldy     at_pos
    lda     #$0D
    sta     (at_buf),y
    iny
    lda     #$0A
    sta     (at_buf),y
    iny
    tya
    sec
    sbc     #AT_TX
    tax
    lda     #AT_TX
    jsr     set_buffer
    lda     #SERIAL_WRITE
    jsr     call_service
    bne     @end

    lda     TIMEUD
    sta     at_last

@read:
    lda     #AT_RX
    ldx     #AT_RX_SIZE
    jsr     set_buffer
    lda     #SERIAL_READ
    jsr     call_service
    bne     @end
    sty     at_count
    cpy     #$00
    bne     @received

    sec
    lda     at_last
    sbc     TIMEUD
    cmp     #PPP0_ANSWER_TIMEOUT
    bcc     @read
    bcs     @end

@received:
    lda     TIMEUD
    sta     at_last
    lda     #AT_RX
    sta     at_pos
@next_char:
    ldy     at_pos
    lda     (at_buf),y
    ldx     at_query
    bne     @value
    cmp     #'?'
    bne     @ignore
    inc     at_query
    bne     @ignore

@value:
    cmp     #$0D
    beq     @end_of_line
    cmp     #$0A
    beq     @end_of_line
    cmp     #' '
    bcc     @ignore
    bne     @store
    ldy     ppp0_len                    ; Spaces before the value
    beq     @ignore
@store:
    ldy     ppp0_len
    iny
    cpy     ppp0_max                    ; Keep one byte for the 0
    bcs     @ignore
    dey
    sta     (ppp0_dest),y
    inc     ppp0_len
@ignore:
    inc     at_pos
    dec     at_count
    bne     @next_char
    beq     @read

@end_of_line:
    lda     ppp0_len
    beq     @ignore

@end:
    ; The error or the timeout can come before the end of the line
    ; "ERROR" is not a value (unknown question)
    ldy     ppp0_len
    cpy     #$02
    bcc     @value_ok
    ldy     #$01
    lda     (ppp0_dest),y
    cmp     #'R'
    bne     @value_ok
    dey
    sty     ppp0_len
@value_ok:
    lda     #$00
    ldy     ppp0_len
    sta     (ppp0_dest),y
    cpy     #$01                        ; C = 1 if there is a value
    lda     #$00
    rol
    eor     #$01
    lsr
    rts
.endproc

; Display ppp0 if it is known. Nothing is read on the USB port
.proc ppp0_display
    lda     ppp0_state
    cmp     #PPP0_UP
    beq     @up
    cmp     #PPP0_NO_ANSWER
    bne     @end
    print   str_ppp0_no_answer
@end:
    rts

@up:
    print   str_ppp0_up
    print   ppp0_version
    crlf

    lda     #<ppp0_mac
    ldy     #>ppp0_mac
    ldx     #LABEL_ETHER
    jsr     print_list
    lda     #<ppp0_net
    ldy     #>ppp0_net
    ldx     #LABEL_INET
    jsr     print_list
    lda     #<ppp0_dns
    ldy     #>ppp0_dns
    ldx     #LABEL_DNS

; A/Y = values separated with ',', X = label of the first one. One line for each value, except if
; it is empty or 0.0.0.0
print_list:
    sta     ppp0_ptr
    sty     ppp0_ptr + 1
    stx     ppp0_label
    lda     #$00
    sta     ppp0_pos

@next_value:
    ldy     ppp0_pos
    lda     (ppp0_ptr),y
    beq     @list_end
    cmp     #','
    beq     @skip_comma
    cmp     #'0'
    bne     @print
    iny
    lda     (ppp0_ptr),y
    cmp     #'.'
    beq     @skip_value

@print:
    ldx     ppp0_label
    lda     labels,x
    ldy     labels + 1,x
    BRK_TELEMON XWSTR0
    jsr     print_value
    crlf

@skip_value:
    ldy     ppp0_pos
    lda     (ppp0_ptr),y
    beq     @list_end
    cmp     #','
    beq     @skip_comma
    inc     ppp0_pos
    bne     @skip_value

@skip_comma:
    inc     ppp0_pos
    inc     ppp0_label
    inc     ppp0_label
    lda     ppp0_label
    cmp     #labels_end - labels
    bcc     @next_value
@list_end:
    rts
.endproc

; Display the ip of ppp0
.proc ppp0_print_ip
    lda     #<ppp0_net
    sta     ppp0_ptr
    lda     #>ppp0_net
    sta     ppp0_ptr + 1
    lda     #$00
    sta     ppp0_pos
    ; print_value
.endproc

; Display the value at ppp0_pos, until ',' or the end
.proc print_value
@next:
    ldy     ppp0_pos
    lda     (ppp0_ptr),y
    beq     @end
    cmp     #','
    beq     @end
    BRK_TELEMON XWR0
    inc     ppp0_pos
    bne     @next
@end:
    rts
.endproc

.rodata

; Question, destination, size
queries:
QUERY_VERSION = * - queries
    .addr   str_query_version, ppp0_version
    .byte   ppp0_mac - ppp0_version
QUERY_MAC     = * - queries
    .addr   str_query_mac, ppp0_mac
    .byte   ppp0_net - ppp0_mac
QUERY_WANIP   = * - queries
    .addr   str_query_wanip, ppp0_net
    .byte   ppp0_dns - ppp0_net
QUERY_IP      = * - queries
    .addr   str_query_ip, ppp0_net
    .byte   ppp0_dns - ppp0_net
QUERY_DNS     = * - queries
    .addr   str_query_dns, ppp0_dns
    .byte   ppp0_bss_end - ppp0_dns
; Settings changed by ppp0_resolve, sizes : see ppp0_dns.s
QUERY_MODE        = * - queries
    .addr   str_query_mode, ppp0_saved_mode
    .byte   16
QUERY_PROTOCOL    = * - queries
    .addr   str_query_protocol, ppp0_saved_protocol
    .byte   16
QUERY_REMOTE_IP   = * - queries
    .addr   str_query_remote_ip, ppp0_saved_ip
    .byte   64
QUERY_REMOTE_PORT = * - queries
    .addr   str_query_remote_port, ppp0_saved_port
    .byte   16

str_query_version:
    .asciiz "at+ver=?"
str_query_mac:
    .asciiz "at+Get_MAC=?"
str_query_wanip:
    .asciiz "at+net_wanip=?"
str_query_ip:
    .asciiz "at+net_ip=?"
str_query_mode:
    .asciiz "at+mode=?"
str_query_protocol:
    .asciiz "at+remotepro=?"
str_query_remote_ip:
    .asciiz "at+remoteip=?"
str_query_remote_port:
    .asciiz "at+remoteport=?"
str_query_dns:
    .asciiz "at+net_dns=?"

labels:
LABEL_ETHER = * - labels
    .addr   str_ether, str_ether
LABEL_INET  = * - labels
    .addr   str_inet, str_mask, str_gw
LABEL_DNS   = * - labels
    .addr   str_dns, str_dns
labels_end:

str_ppp0_up:
    .asciiz "ppp0: up, modem "

str_ppp0_no_answer:
    .byte   "ppp0: no answer from the modem", $0D, $0A, 0
