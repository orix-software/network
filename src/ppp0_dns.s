; ppp0_resolve : resolves a host name with the modem HLK-RM04 (ppp0), for dig
;
; The modem has no command to resolve a name. But it can send what it receives on the serial port to
; a server : it is set for a moment as an UDP client of the DNS server, then its settings are restored.
;
;   read mode, remotepro, remoteip, remoteport
;   mode=client, remotepro=udp, remoteip=DNS server, remoteport=53
;   at+reconn=1           the modem uses the settings, and goes at once into transparent mode
;   DNS query -> answer
;   +++ ESC ESC ESC       back to the commands
;   restore the 4 settings, at+reconn=1, +++ ESC ESC ESC
;
; Measured on a HLK-RM04 V1.95, times after the "ok" of at+reconn=1 :
;   - a query sent between 0.2 and 0.5 s has an answer (at about 0.7 s). Before 0.1 s or after 0.8 s,
;     it is lost, and so is any other query of the same connection ;
;   - +++ is ignored before 0.8 s.
;
; at+net_commit is never sent : it is the command which saves the settings.
;
; The query, the answer and the settings are in the bank (RAM) : ppp0 is never up in a ROM bank.

.include "telestrat.inc"

.include "SDK_memory.mac"

.include "network.inc"
.include "service.inc"
.include "usb_service.inc"
.include "at.inc"
.include "netdb.inc"

.import at_open, call_service, set_buffer, leave_transparent_mode
.import ppp0_ask, ppp0_speed, ppp0_net, ppp0_dns
.import QUERY_MODE, QUERY_PROTOCOL, QUERY_REMOTE_IP, QUERY_REMOTE_PORT

.export ppp0_resolve, ppp0_dns_server, ppp0_not_restored
.export ppp0_saved_mode, ppp0_saved_protocol, ppp0_saved_ip, ppp0_saved_port

DNS_HEADER_SIZE     = 12
DNS_NAME_MAX        = 42                ; The query has 60 bytes at most : the modem sends 64 bytes per packet
DNS_ANSWER_SIZE     = 512
DNS_MAX_JUMPS       = 16
VIA_T1CH            = $0305             ; Read without side effect, for the ID

; 1/10 s
DNS_FIRST_TIMEOUT   = 30
DNS_NEXT_TIMEOUT    = 3                 ; The answer is finished
SET_TIMEOUT         = 20
QUERY_DELAY         = 4                 ; 0.3 to 0.4 s : see above
ESCAPE_DELAY        = 10                ; 0.9 to 1 s

ZP_SAVED            = 25                ; userzp used by "at"

dns_ptr   := at_speed                   ; 2 bytes : free after at_open
dns_src   := at_line                    ; 2 bytes
dns_jumps := at_line + 2                ; 1 byte
dns_left  := at_line + 3                ; 1 byte  : length of the label

.bss

zp_saved:           .res ZP_SAVED
result_ptr:         .res 2
name_ptr:           .res 2
query_length:       .res 1
query:              .res DNS_HEADER_SIZE + DNS_NAME_MAX + 2 + 4
answer_length:      .res 2
answer:             .res DNS_ANSWER_SIZE
record_count:       .res 1
error:              .res 1
attempt:            .res 1
value_ptr:          .res 2
first_char:         .res 1
ppp0_dns_server:    .res 16             ; Text : server of the last query
ppp0_not_restored:  .res 1              ; 1 : the settings of the modem could not be restored

ppp0_saved_mode:     .res 16
ppp0_saved_protocol: .res 16
ppp0_saved_ip:       .res 64            ; It can be a name
ppp0_saved_port:     .res 16

.code

; A/X = name, RESB = result (NETDB_RESULT_SIZE bytes : ip and name are written)
; Returns A = 0, or an error : NETDB_xxx (netdb.inc) or AT_ERR_xxx, SERIAL_ERR_xxx
.proc ppp0_resolve
    sta     name_ptr
    stx     name_ptr + 1
    lda     RESB
    sta     result_ptr
    lda     RESB + 1
    sta     result_ptr + 1
    ldx     #ZP_SAVED - 1
@save:
    lda     userzp,x
    sta     zp_saved,x
    dex
    bpl     @save

    lda     #$00
    sta     ppp0_not_restored
    jsr     resolve
    sta     error

    ldx     #ZP_SAVED - 1
@restore:
    lda     zp_saved,x
    sta     userzp,x
    dex
    bpl     @restore
    lda     error
    rts
.endproc

.proc resolve
    jsr     build_query
    bcc     @query_ok
    lda     #NETDB_NO_RECOVERY
    rts

@query_ok:
    malloc  #AT_BUFFER_SIZE, at_buf
    lda     at_buf
    ora     at_buf + 1
    bne     @malloc_ok
    lda     #NETDB_NO_MEMORY
    rts

@malloc_ok:
    ldx     #$03
@speed:
    lda     ppp0_speed,x
    sta     at_speed,x
    dex
    bpl     @speed
    jsr     at_open
    sta     error
    bne     @free

    jsr     exchange
    sta     error

    lda     #SERIAL_CLOSE
    jsr     call_service
@free:
    mfree   (at_buf)
    lda     error
    bne     @end
    jmp     parse_answer
@end:
    rts
.endproc

; Send the query, receive the answer. Returns A = 0 or an error
.proc exchange
    ; Read the settings. Nothing is changed if one of them can't be restored after
    ldx     #<QUERY_MODE
    jsr     ppp0_ask
    bcc     @at_mode
    jsr     leave_transparent_mode
    ldx     #<QUERY_MODE
    jsr     ppp0_ask
    bcs     @no_answer
@at_mode:
    ldx     #<QUERY_PROTOCOL
    jsr     ppp0_ask
    bcs     @no_answer
    lda     #$00
    sta     ppp0_saved_ip + 62
    ldx     #<QUERY_REMOTE_IP
    jsr     ppp0_ask
    bcs     @no_answer
    lda     ppp0_saved_ip + 62          ; Perhaps truncated
    bne     @no_answer
    ldx     #<QUERY_REMOTE_PORT
    jsr     ppp0_ask
    bcc     @settings_ok
@no_answer:
    lda     #AT_ERR_NO_ANSWER
    rts

@settings_ok:
    jsr     choose_server
    lda     #$02
    sta     attempt

    ldx     #SET_MODE
    lda     #<str_client
    ldy     #>str_client
    jsr     set_value
    bcs     @failed
    ldx     #SET_PROTOCOL
    lda     #<str_udp
    ldy     #>str_udp
    jsr     set_value
    bcs     @failed
    ldx     #SET_PORT
    lda     #<str_53
    ldy     #>str_53
    jsr     set_value
    bcs     @failed

@next_server:
    ldx     #SET_IP
    lda     #<ppp0_dns_server
    ldy     #>ppp0_dns_server
    jsr     set_value
    bcs     @failed
    jsr     reconnect
    bcs     @failed
    lda     #QUERY_DELAY
    jsr     wait_ticks
    jsr     send_query
    jsr     receive_answer
    jsr     leave_transparent_mode

    lda     answer_length
    ora     answer_length + 1
    bne     @restore

    ; No answer : try the second server
    dec     attempt
    beq     @restore
    ldx     #str_second_server_end - str_second_server - 1
@second_server:
    lda     str_second_server,x
    sta     ppp0_dns_server,x
    dex
    bpl     @second_server
    bmi     @next_server

@failed:
    lda     #$00
    sta     answer_length
    sta     answer_length + 1

@restore:
    ldx     #SET_MODE
    lda     #<ppp0_saved_mode
    ldy     #>ppp0_saved_mode
    jsr     restore_value
    ldx     #SET_PROTOCOL
    lda     #<ppp0_saved_protocol
    ldy     #>ppp0_saved_protocol
    jsr     restore_value
    ldx     #SET_IP
    lda     #<ppp0_saved_ip
    ldy     #>ppp0_saved_ip
    jsr     restore_value
    ldx     #SET_PORT
    lda     #<ppp0_saved_port
    ldy     #>ppp0_saved_port
    jsr     restore_value
    jsr     reconnect
    bcc     @reconnected
    inc     ppp0_not_restored
@reconnected:
    ; Back to the commands, for "at" and ifcfg. Checked with a question
    lda     #$02
    sta     attempt
@leave:
    lda     #ESCAPE_DELAY
    jsr     wait_ticks
    jsr     leave_transparent_mode
    ldx     #<QUERY_MODE
    jsr     ppp0_ask
    bcc     @commands
    dec     attempt
    bne     @leave
@commands:
    lda     answer_length
    ora     answer_length + 1
    beq     @try_again
    lda     #$00
    rts
@try_again:
    lda     #NETDB_TRY_AGAIN
    rts
.endproc

; Same parameters as set_value. Tries twice
.proc restore_value
    stx     first_char
    pha
    tya
    pha
    txa
    pha
    tsx
    lda     $0103,x
    ldy     $0102,x
    ldx     first_char
    jsr     set_value
    pla
    tax
    pla
    tay
    pla
    bcc     @end
    jsr     set_value
    bcc     @end
    inc     ppp0_not_restored
@end:
    rts
.endproc

.proc reconnect
    ldx     #SET_RECONNECT
    lda     #<str_1
    ldy     #>str_1
    ; set_value
.endproc

; Send "at+name=value". X = name (offset in setting_names), A/Y = value
; Returns C = 0 if the modem answers "ok"
.proc set_value
    sta     value_ptr
    sty     value_ptr + 1
    txa
    pha

    lda     #AT_TX
    sta     at_pos
    lda     #<str_at
    ldy     #>str_at
    jsr     append
    pla
    tax
    lda     setting_names,x
    ldy     setting_names + 1,x
    jsr     append
    lda     #<str_equal
    ldy     #>str_equal
    jsr     append
    lda     value_ptr
    ldy     value_ptr + 1
    jsr     append
    lda     #<str_crlf
    ldy     #>str_crlf
    jsr     append

    lda     at_pos
    sec
    sbc     #AT_TX
    tax
    lda     #AT_TX
    jsr     set_buffer
    lda     #SERIAL_WRITE
    jsr     call_service
    bne     @error

    ; The echo (at+...), then "ok" or "ERROR"
    lda     #$00
    sta     first_char
    lda     #SET_TIMEOUT
    jsr     start_timeout
@read:
    jsr     receive
    bcs     @error
@next_char:
    ldy     at_pos
    lda     (at_buf),y
    cmp     #$0D
    beq     @ignore
    cmp     #$0A
    beq     @end_of_line
    ldx     first_char
    bne     @ignore
    sta     first_char
@ignore:
    inc     at_pos
    dec     at_count
    bne     @next_char
    beq     @read

@end_of_line:
    lda     first_char
    cmp     #'o'
    beq     @ok
    cmp     #'E'
    beq     @error
    lda     #$00
    sta     first_char
    beq     @ignore

@ok:
    clc
    rts
@error:
    sec
    rts
.endproc

; Add the string A/Y in the malloc, at at_pos
.proc append
    sta     at_cmdline
    sty     at_cmdline + 1
    ldy     #$00
@copy:
    lda     (at_cmdline),y
    beq     @end
    sty     at_count
    ldy     at_pos
    sta     (at_buf),y
    inc     at_pos
    ldy     at_count
    iny
    bne     @copy
@end:
    rts
.endproc

; Wait between A - 1 and A tenths of a second
.proc wait_ticks
    jsr     start_timeout
@wait:
    sec
    lda     at_last
    sbc     TIMEUD
    cmp     at_timeout
    bcc     @wait
    rts
.endproc

; A = timeout, 1/10 s
.proc start_timeout
    sta     at_timeout
    lda     TIMEUD
    sta     at_last
    rts
.endproc

; Wait for some bytes. Returns at_pos = first one in the malloc, at_count = number of bytes
; C = 1 : timeout or error
.proc receive
    lda     #AT_RX
    sta     at_pos
    ldx     #AT_RX_SIZE
    jsr     set_buffer
@wait:
    lda     #SERIAL_READ
    jsr     call_service
    bne     @error
    sty     at_count
    cpy     #$00
    bne     @received
    sec
    lda     at_last
    sbc     TIMEUD
    cmp     at_timeout
    bcc     @wait
@error:
    sec
    rts
@received:
    lda     TIMEUD
    sta     at_last
    clc
    rts
.endproc

.proc send_query
    ldx     #$00
    ldy     #AT_TX
@copy:
    lda     query,x
    sta     (at_buf),y
    iny
    inx
    cpx     query_length
    bne     @copy
    lda     #AT_TX
    jsr     set_buffer
    lda     #SERIAL_WRITE
    jmp     call_service
.endproc

.proc receive_answer
    lda     #$00
    sta     answer_length
    sta     answer_length + 1
    lda     #<answer
    sta     dns_ptr
    lda     #>answer
    sta     dns_ptr + 1
    lda     #DNS_FIRST_TIMEOUT
    jsr     start_timeout

@read:
    jsr     receive
    bcs     @end
    lda     #DNS_NEXT_TIMEOUT
    sta     at_timeout
@next_byte:
    lda     answer_length + 1
    cmp     #>DNS_ANSWER_SIZE
    beq     @read                       ; Full : ignore the end
    ldy     at_pos
    lda     (at_buf),y
    ldy     #$00
    sta     (dns_ptr),y
    inc     dns_ptr
    bne     @no_carry
    inc     dns_ptr + 1
@no_carry:
    inc     answer_length
    bne     @no_carry2
    inc     answer_length + 1
@no_carry2:
    inc     at_pos
    dec     at_count
    bne     @next_byte
    beq     @read
@end:
    rts
.endproc

; The DNS of the configuration if it is used (no DHCP), or else the gateway : it is usually the DNS
; server of the network, and the modem does not give the one received with the DHCP
.proc choose_server
    ldx     #$00
    lda     ppp0_dns
    beq     @gateway
@copy_dns:
    lda     ppp0_dns,x
    beq     @end
    cmp     #','
    beq     @end
    sta     ppp0_dns_server,x
    inx
    cpx     #15
    bne     @copy_dns
    beq     @end

@gateway:
    ldy     #$FF
    lda     #$02                        ; ip,mask,gateway
    sta     at_count
@skip:
    iny
    lda     ppp0_net,y
    beq     @end
    cmp     #','
    bne     @skip
    dec     at_count
    bne     @skip
@copy_gateway:
    iny
    lda     ppp0_net,y
    beq     @end
    sta     ppp0_dns_server,x
    inx
    cpx     #15
    bne     @copy_gateway
@end:
    lda     #$00
    sta     ppp0_dns_server,x
    txa
    bne     @out
    ldx     #str_second_server_end - str_second_server - 1
@second_server:
    lda     str_second_server,x
    sta     ppp0_dns_server,x
    dex
    bpl     @second_server
@out:
    rts
.endproc

; Returns C = 1 if the name is wrong
.proc build_query
    lda     name_ptr
    sta     at_cmdline
    lda     name_ptr + 1
    sta     at_cmdline + 1

    ldx     #DNS_HEADER_SIZE - 1
@header:
    lda     dns_header,x
    sta     query,x
    dex
    bpl     @header
    lda     VIA_T1CH
    sta     query
    lda     TIMEUD
    sta     query + 1

    ; "www.oric.org" -> 3,"www",4,"oric",3,"org",0
    ldx     #DNS_HEADER_SIZE
    stx     at_pos                      ; Position of the length of the label
    inx
    ldy     #$00
@next_char:
    lda     (at_cmdline),y
    beq     @last_label
    cpy     #DNS_NAME_MAX
    bcs     @wrong
    iny
    cmp     #'.'
    beq     @dot
    sta     query,x
    inx
    bne     @next_char
@dot:
    jsr     @end_of_label
    bcc     @next_char
@wrong:
    sec
    rts

@last_label:
    jsr     @end_of_label
    bcs     @wrong
    ldy     #$00
@copy_type:
    lda     dns_type,y
    sta     query - 1,x                 ; X is after the byte of the next length
    inx
    iny
    cpy     #$05
    bne     @copy_type
    dex
    stx     query_length
    clc
    rts

@end_of_label:
    txa
    clc                                 ; - 1 : byte of the length
    sbc     at_pos
    beq     @wrong                      ; Empty label
    stx     at_count
    ldx     at_pos
    sta     query,x
    ldx     at_count
    stx     at_pos
    inx
    clc
    rts
.endproc

; Find the first A record. Returns A = 0, or NETDB_xxx
.proc parse_answer
    ; dns_ptr = first record
    lda     answer_length + 1
    bne     @length_ok
    lda     answer_length
    cmp     #DNS_HEADER_SIZE
    bcc     @malformed
@length_ok:
    lda     answer
    cmp     query
    bne     @malformed
    lda     answer + 1
    cmp     query + 1
    bne     @malformed
    lda     answer + 2                  ; QR = 1 : answer
    bpl     @malformed
    lda     answer + 3
    and     #$0F
    beq     @no_error
    cmp     #$03
    beq     @not_found
    cmp     #$02
    bne     @malformed
    lda     #NETDB_TRY_AGAIN
    rts
@not_found:
    lda     #NETDB_HOST_NOT_FOUND
    rts
@malformed:
    lda     #NETDB_NO_RECOVERY
    rts

@no_error:
    lda     answer + 7                  ; Less than 256 records in 512 bytes
    sta     record_count
    lda     #<(answer + DNS_HEADER_SIZE)
    sta     dns_ptr
    lda     #>(answer + DNS_HEADER_SIZE)
    sta     dns_ptr + 1

    ; The question
    jsr     skip_name
    bcs     @malformed
    lda     #$04
    jsr     advance

@next_record:
    lda     record_count
    beq     @no_data
    dec     record_count
    lda     dns_ptr
    sta     dns_src
    lda     dns_ptr + 1
    sta     dns_src + 1
    jsr     skip_name
    bcs     @malformed

    ; TYPE (2), CLASS (2), TTL (4), RDLENGTH (2), RDATA
    ldy     #$03
@check_type:
    lda     (dns_ptr),y
    cmp     dns_type_a,y
    bne     @other_record
    dey
    bpl     @check_type
    ldy     #$09
    lda     (dns_ptr),y
    cmp     #$04
    beq     @found

@other_record:
    ldy     #$08
    lda     (dns_ptr),y
    clc
    adc     dns_ptr + 1
    sta     dns_ptr + 1
    iny
    lda     (dns_ptr),y
    jsr     advance
    lda     #10
    jsr     advance
    jmp     @next_record

@no_data:
    lda     #NETDB_NO_DATA
    rts

@found:
    lda     #10
    jsr     advance
    lda     result_ptr
    sta     at_cmdline
    lda     result_ptr + 1
    sta     at_cmdline + 1
    ; All the address must be received
    ldy     #$03
    jsr     check_end
    bcs     @malformed
@copy_ip:
    lda     (dns_ptr),y
    sta     (at_cmdline),y              ; NETDB_RESULT_ADDR = 0
    dey
    bpl     @copy_ip
    jsr     read_name
    lda     #$00
    rts
.endproc

.assert NETDB_RESULT_ADDR = 0, error, "ppp0_dns : the ip must be the first field of the result"

; Returns C = 1 if dns_ptr + Y is after the end of the answer. Y is kept
.proc check_end
    tya
    clc
    adc     dns_ptr
    tax
    lda     dns_ptr + 1
    adc     #$00
    pha
    txa
    sec
    sbc     #<answer
    tax
    pla
    sbc     #>answer
    cpx     answer_length
    sbc     answer_length + 1
    rts
.endproc

; dns_ptr = dns_ptr + A
.proc advance
    clc
    adc     dns_ptr
    sta     dns_ptr
    bcc     @end
    inc     dns_ptr + 1
@end:
    rts
.endproc

; dns_ptr = first byte after the name. C = 1 : after the end of the answer
.proc skip_name
    ldy     #$00
    jsr     check_end
    bcs     @end
    lda     (dns_ptr),y
    beq     @last
    cmp     #$C0
    bcs     @pointer                    ; It always ends the name
    sec
    adc     #$00                        ; Length + 1
    jsr     advance
    jmp     skip_name
@pointer:
    lda     #$02
    bne     @advance
@last:
    lda     #$01
@advance:
    jsr     advance
    clc
@end:
    rts
.endproc

; Decode the name at dns_src in the result, with the compression (RFC 1035, 4.1.4)
.proc read_name
    clc
    lda     result_ptr
    adc     #NETDB_RESULT_NAME
    sta     at_cmdline
    lda     result_ptr + 1
    adc     #$00
    sta     at_cmdline + 1
    lda     #DNS_MAX_JUMPS
    sta     dns_jumps
    ldx     #$00                        ; Length of the result

@next_label:
    ldy     #$00
    lda     (dns_src),y
    beq     @end
    cmp     #$C0
    bcs     @jump
    sta     dns_left
    txa
    beq     @next_char
    lda     #'.'
    jsr     store
@next_char:
    jsr     next_byte
    jsr     store
    dec     dns_left
    bne     @next_char
    jsr     next_byte
    jmp     @next_label

@jump:
    dec     dns_jumps
    beq     @end
    and     #$01                        ; The answer has 512 bytes at most
    pha
    iny
    lda     (dns_src),y
    clc
    adc     #<answer
    sta     dns_src
    pla
    adc     #>answer
    sta     dns_src + 1
    jmp     @next_label

@end:
    txa
    tay
    lda     #$00
    sta     (at_cmdline),y
    rts

; Returns the byte after dns_src
next_byte:
    inc     dns_src
    bne     @no_carry
    inc     dns_src + 1
@no_carry:
    ldy     #$00
    lda     (dns_src),y
    rts

store:
    cpx     #NETDB_H_NAME_SIZE - 1
    bcs     @full
    pha
    txa
    tay
    pla
    sta     (at_cmdline),y
    inx
@full:
    rts
.endproc

.rodata

dns_header:
    .byte   0, 0                        ; ID
    .byte   $01, $00                    ; Recursion desired
    .byte   0, 1, 0, 0, 0, 0, 0, 0      ; One question
dns_type:
    .byte   0                           ; End of the name
dns_type_a:
    .byte   0, 1, 0, 1                  ; A, IN

setting_names:
SET_MODE      = * - setting_names
    .addr   str_mode
SET_PROTOCOL  = * - setting_names
    .addr   str_remotepro
SET_IP        = * - setting_names
    .addr   str_remoteip
SET_PORT      = * - setting_names
    .addr   str_remoteport
SET_RECONNECT = * - setting_names
    .addr   str_reconn

str_at:
    .asciiz "at+"
str_equal:
    .asciiz "="
str_crlf:
    .byte   $0D, $0A, 0
str_mode:
    .asciiz "mode"
str_remotepro:
    .asciiz "remotepro"
str_remoteip:
    .asciiz "remoteip"
str_remoteport:
    .asciiz "remoteport"
str_reconn:
    .asciiz "reconn"
str_client:
    .asciiz "client"
str_udp:
    .asciiz "udp"
str_53:
    .asciiz "53"
str_1:
    .asciiz "1"
str_second_server:
    .asciiz "8.8.8.8"
str_second_server_end:
