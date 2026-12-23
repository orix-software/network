; ping : sends ICMP echo requests and displays the replies
;
; Usage : ping [-c count] host
;         host : ip (ex : 192.168.1.1) or name (resolved with netdblib)
;
; The socket is reserved in the kernel (socketlib : SOCKET/CLOSE_SOCKET), then it's
; configured in IP RAW mode with the ICMP protocol, and driven directly with ch395lib
; (the kernel sockets do not handle IP RAW : see the note below).
;
; Note : the socket is asked to the kernel as SOCK_DGRAM, not SOCK_RAW : SOCK_RAW is
; CH395_PROTO_TYPE_IP_RAW = 0, and the kernel stores the type of the socket into its list,
; where 0 means "free socket". A SOCK_RAW socket would be seen as free by the next SOCKET call.
;
; The time of the round trip is not displayed (no timer available yet).

.include "telestrat.inc"

.include "SDK_print.mac"
.include "SDK_conio.mac"
.include "SDK_mainargs.mac"
.include "SDK_memory.mac"

.include "network.inc"

; ch395.inc must be included before socket.inc (SOCK_xxx = CH395_PROTO_TYPE_xxx)
.include "ch395.inc"
.include "socket.inc"
.include "socket.mac"
.include "netdb.inc"

.import gethostbyname_r

.import ch395_set_proto_type_sn
.import ch395_set_ipraw_pro_sn
.import ch395_set_ip_addr_sn
.import ch395_open_socket_sn
.import ch395_get_cmd_status
.import ch395_write_send_buf_sn
.import ch395_get_int_status_sn
.import ch395_get_recv_len_sn
.import ch395_read_recv_buf_sn

.import print_dec8

.export _ping

IPPROTO_ICMP          = 1   ; Protocol field of the IP header

ICMP_ECHO_REPLY       = 0
ICMP_DEST_UNREACHABLE = 3
ICMP_ECHO_REQUEST     = 8

PING_DEFAULT_COUNT    = 4
PING_ID               = $4F52 ; "OR"
PING_HEADER_SIZE      = 8
PING_DATA_SIZE        = 32
PING_PACKET_SIZE      = PING_HEADER_SIZE + PING_DATA_SIZE  ; 40 bytes (ICMP)
PING_IP_PACKET_SIZE   = PING_PACKET_SIZE + 20              ; 60 bytes (with the IP header)
PING_RX_OFFSET        = 64                                 ; Receive buffer : ping_buf + 64
PING_RX_SIZE          = 128
PING_BUFFER_SIZE      = PING_RX_OFFSET + PING_RX_SIZE      ; One malloc : send buffer + receive buffer
PING_TIMEOUT_HIGH     = $0C                                ; Number of polls (high byte) before timeout : 3072 polls, about 3 s

; Values returned by wait_reply
PING_REPLY_OK         = 0
PING_REPLY_TIMEOUT    = 1
PING_REPLY_UNREACH    = 2

; Zero page (the ROM can't use variables in its own space : it can be in a read only bank)
ping_argv    := userzp      ; 2 bytes
ping_argc    := userzp + 2  ; 1 byte
ping_host    := userzp + 3  ; 2 bytes : ptr to the host string (argv)
ping_ip      := userzp + 5  ; 4 bytes : destination ip (network order)
ping_sock    := userzp + 9  ; 1 byte  : socket id
ping_buf     := userzp + 10 ; 2 bytes : send buffer (malloc)
ping_rx      := userzp + 12 ; 2 bytes : receive buffer (ping_buf + PING_RX_OFFSET)
ping_count   := userzp + 14 ; 1 byte  : number of requests to send
ping_seq     := userzp + 15 ; 1 byte  : current icmp_seq
ping_sent    := userzp + 16 ; 1 byte
ping_recv    := userzp + 17 ; 1 byte
ping_sum     := userzp + 18 ; 2 bytes : checksum
ping_wait    := userzp + 20 ; 2 bytes : timeout counter
ping_len     := userzp + 22 ; 2 bytes : length received
ping_off     := userzp + 24 ; 1 byte  : offset of the ICMP message in the receive buffer
ping_ttl     := userzp + 25 ; 1 byte
ping_flags   := userzp + 26 ; 1 byte  : bit 7 = ttl is known (IP header received)
ping_tmp     := userzp + 27 ; 3 bytes
ping_rest    := ping_tmp + 1 ; 2 bytes : length which does not fit in the receive buffer (wait_reply)
ping_ptr     := userzp + 30 ; 2 bytes : string ptr for parse_dec/parse_ip
ping_icmplen := userzp + 32 ; 1 byte  : length of the ICMP message received

.proc _ping
    lda     #$00
    sta     ping_buf
    sta     ping_buf + 1

    lda     #PING_DEFAULT_COUNT
    sta     ping_count

    initmainargs ping_argv, ping_argc, 0

    lda     ping_argc
    cmp     #$02
    beq     @one_arg
    cmp     #$04
    beq     @option_count

@usage:
    print   str_usage
    rts

@option_count:
    ; ping -c count host
    getmainarg #1, (ping_argv)
    sta     ping_ptr
    sty     ping_ptr + 1

    ldy     #$00
    lda     (ping_ptr),y
    cmp     #'-'
    bne     @usage
    iny
    lda     (ping_ptr),y
    cmp     #'c'
    bne     @usage
    iny
    lda     (ping_ptr),y
    bne     @usage

    getmainarg #2, (ping_argv)
    sta     ping_ptr
    sty     ping_ptr + 1

    ldy     #$00
    jsr     parse_dec
    bcs     @usage
    sta     ping_count
    lda     (ping_ptr),y ; Nothing after the number
    bne     @usage
    lda     ping_count
    beq     @usage       ; -c 0 is not allowed

    ldx     #$03
    bne     @get_host

@one_arg:
    ldx     #$01

@get_host:
    getmainarg X, (ping_argv)
    sta     ping_host
    sty     ping_host + 1
    sta     ping_ptr
    sty     ping_ptr + 1

    jsr     parse_ip
    bcc     @ip_found

    ; Not an ip : resolve the name with netdblib. gethostbyname_r with RESB = NULL : only the
    ; ip (registers), nothing is written into the ROM
    lda     #$00
    sta     RESB
    sta     RESB + 1
    lda     ping_host
    ldx     ping_host + 1
    jsr     gethostbyname_r
    cmp     #$00
    bne     @resolved

    ; A = 0 : X contains the error
    stx     ping_tmp + 2
    print   str_ping_prefix
    jsr     print_host
    lda     ping_tmp + 2
    cmp     #NETDB_HOST_NOT_FOUND
    bne     @other_resolv_error
    print   str_unknown_host
    rts

@other_resolv_error:
    print   str_cannot_resolve
    lda     ping_tmp + 2
    jsr     print_dec8
    print   #')'
    crlf
    rts

@resolved:
    ; ip : A, Y, X, TR1
    sta     ping_ip
    sty     ping_ip + 1
    stx     ping_ip + 2
    lda     TR1
    sta     ping_ip + 3

@ip_found:
    ; PING host (ip) 32(60) bytes of data.
    print   str_ping_header
    jsr     print_host
    print   #' '
    print   #'('
    jsr     print_ip
    print   str_ping_header_end

    ; Reserve a socket in the kernel
    SOCKET  #AF_INET, #SOCK_DGRAM, #$00
    cmp     #INVALID_SOCKET
    bne     @socket_ok

    print   str_no_socket
    rts

@socket_ok:
    sta     ping_sock

    ; IP RAW, protocol ICMP, destination ip
    lda     ping_sock
    ldx     #CH395_PROTO_TYPE_IP_RAW
    jsr     ch395_set_proto_type_sn

    lda     ping_sock
    ldx     #IPPROTO_ICMP
    jsr     ch395_set_ipraw_pro_sn

    lda     ping_sock
    ldy     #<ping_ip
    ldx     #>ping_ip
    jsr     ch395_set_ip_addr_sn

    lda     ping_sock
    jsr     ch395_open_socket_sn
    jsr     wait_cmd_status
    cmp     #CH395_ERR_SUCCESS
    beq     @socket_opened

    print   str_cannot_open_socket
    jmp     @close

@socket_opened:
    malloc  #PING_BUFFER_SIZE, ping_buf
    lda     ping_buf
    ora     ping_buf + 1
    bne     @malloc_ok

    print   str_oom
    jmp     @close

@malloc_ok:
    clc
    lda     ping_buf
    adc     #PING_RX_OFFSET
    sta     ping_rx
    lda     ping_buf + 1
    adc     #$00
    sta     ping_rx + 1

    lda     #$00
    sta     ping_seq
    sta     ping_sent
    sta     ping_recv

@next_request:
    inc     ping_seq
    jsr     build_packet

    ; Send the ICMP echo request
    lda     ping_buf
    sta     RES
    lda     ping_buf + 1
    sta     RES + 1
    lda     ping_sock
    ldy     #PING_PACKET_SIZE
    ldx     #$00
    jsr     ch395_write_send_buf_sn
    inc     ping_sent

    jsr     wait_reply
    cmp     #PING_REPLY_OK
    beq     @display_reply
    cmp     #PING_REPLY_UNREACH
    beq     @display_unreachable

    ; Request timeout for icmp_seq N
    print   str_timeout
    lda     ping_seq
    jsr     print_dec8
    crlf
    jmp     @request_done

@display_unreachable:
    ; From ip icmp_seq=N Destination Host Unreachable
    print   str_from
    jsr     print_ip
    print   str_icmp_seq
    lda     ping_seq
    jsr     print_dec8
    print   str_unreachable
    jmp     @request_done

@display_reply:
    ; 40 bytes from ip: icmp_seq=N ttl=T
    inc     ping_recv
    lda     ping_icmplen
    jsr     print_dec8
    print   str_bytes_from
    jsr     print_ip
    print   #':'
    print   str_icmp_seq
    lda     ping_seq
    jsr     print_dec8
    bit     ping_flags
    bpl     @no_ttl
    print   str_ttl
    lda     ping_ttl
    jsr     print_dec8

@no_ttl:
    crlf

@request_done:
    lda     ping_seq
    cmp     ping_count
    beq     @statistics
    jsr     delay
    jmp     @next_request

@statistics:
    ; --- host ping statistics ---
    ; N packets transmitted, M received, P% packet loss
    crlf
    print   str_stats_begin
    jsr     print_host
    print   str_stats_end
    lda     ping_sent
    jsr     print_dec8
    print   str_transmitted
    lda     ping_recv
    jsr     print_dec8
    print   str_received
    jsr     compute_loss
    jsr     print_dec8
    print   str_loss

@close:
    CLOSE_SOCKET ping_sock

    lda     ping_buf
    ora     ping_buf + 1
    beq     @exit
    mfree   (ping_buf)

@exit:
    rts
.endproc

.proc build_packet
    ;;@brief Build the ICMP echo request into ping_buf (header, data, checksum)
    ldy     #$00
    lda     #ICMP_ECHO_REQUEST ; Type
    sta     (ping_buf),y
    iny
    lda     #$00               ; Code
    sta     (ping_buf),y
    iny
    sta     (ping_buf),y       ; Checksum (computed below)
    iny
    sta     (ping_buf),y
    iny
    lda     #>PING_ID          ; Identifier (network order)
    sta     (ping_buf),y
    iny
    lda     #<PING_ID
    sta     (ping_buf),y
    iny
    lda     #$00               ; Sequence number (network order)
    sta     (ping_buf),y
    iny
    lda     ping_seq
    sta     (ping_buf),y
    iny

    ; Data : abcdefghijklmnopqrstuvwxyzabcdef
    ldx     #$00

@data:
    txa
    cmp     #26
    bcc     @letter
    sbc     #26     ; C = 1

@letter:
    clc
    adc     #'a'
    sta     (ping_buf),y
    iny
    inx
    cpx     #PING_DATA_SIZE
    bne     @data

    ; Checksum : one's complement of the one's complement sum of the 16 bits words
    ; iny, dey and dex do not modify the carry : the carry of a word is added to the next one
    lda     #$00
    sta     ping_sum
    sta     ping_sum + 1
    ldy     #$00
    ldx     #PING_PACKET_SIZE / 2
    clc

@sum:
    iny
    lda     ping_sum
    adc     (ping_buf),y    ; Low byte of the word
    sta     ping_sum
    dey
    lda     ping_sum + 1
    adc     (ping_buf),y    ; High byte of the word
    sta     ping_sum + 1
    iny
    iny
    dex
    bne     @sum

@fold:
    ; Add the last carry (end around carry)
    lda     ping_sum
    adc     #$00
    sta     ping_sum
    lda     ping_sum + 1
    adc     #$00
    sta     ping_sum + 1
    bcs     @fold

    ldy     #$02
    lda     ping_sum + 1
    eor     #$FF
    sta     (ping_buf),y
    iny
    lda     ping_sum
    eor     #$FF
    sta     (ping_buf),y
    rts
.endproc

.proc wait_reply
    ;;@brief Wait for the echo reply of the current request
    ;;@returnsA PING_REPLY_OK, PING_REPLY_TIMEOUT or PING_REPLY_UNREACH
    lda     #$00
    sta     ping_wait
    sta     ping_wait + 1

@poll:
    lda     ping_sock
    jsr     ch395_get_int_status_sn
    sta     ping_tmp
    and     #CH395_SINT_STAT_TIM_OUT  ; ARP failed : host unreachable
    beq     @received
    lda     #PING_REPLY_UNREACH
    rts

@next_poll:
    jsr     wait_1ms                  ; Let the CH395 work between two polls
    inc     ping_wait
    bne     @poll
    inc     ping_wait + 1
    lda     ping_wait + 1
    cmp     #PING_TIMEOUT_HIGH
    bne     @poll
    lda     #PING_REPLY_TIMEOUT
    rts

@received:
    ; The length is read even without CH395_SINT_STAT_RECV : this bit is cleared when it is read, it
    ; can be lost if the data were not ready yet
    lda     ping_sock
    jsr     ch395_get_recv_len_sn
    sta     ping_len
    stx     ping_len + 1
    ora     ping_len + 1
    beq     @next_poll

    ; Keep at most PING_RX_SIZE bytes
    lda     #$00
    sta     ping_rest
    sta     ping_rest + 1
    lda     ping_len + 1
    bne     @clamp
    lda     ping_len
    cmp     #PING_RX_SIZE + 1
    bcc     @read

@clamp:
    sec
    lda     ping_len
    sbc     #PING_RX_SIZE
    sta     ping_rest
    lda     ping_len + 1
    sbc     #$00
    sta     ping_rest + 1
    lda     #PING_RX_SIZE
    sta     ping_len
    lda     #$00
    sta     ping_len + 1

@read:
    lda     ping_rx
    sta     RES
    lda     ping_rx + 1
    sta     RES + 1
    lda     ping_sock
    ldy     ping_len
    ldx     #$00
    jsr     ch395_read_recv_buf_sn

    ; Read and drop the rest. Don't use CH395_CLEAR_RECV_BUF_SN : it moves the read pointer of the
    ; CH395 to the head of its buffer, on a real chip only the first reply was received
    jsr     drop_rest

    ; If the IP header is in the buffer (version 4), skip it and keep the ttl
    lda     #$00
    sta     ping_off
    sta     ping_flags

    ldy     #$00
    lda     (ping_rx),y
    and     #$F0
    cmp     #$40
    bne     @icmp
    lda     ping_len
    cmp     #20
    bcc     @icmp
    lda     (ping_rx),y
    and     #$0F
    asl
    asl
    sta     ping_off   ; IHL * 4
    ldy     #$08
    lda     (ping_rx),y
    sta     ping_ttl
    lda     #$80
    sta     ping_flags

@icmp:
    sec
    lda     ping_len
    sbc     ping_off
    bcc     @ignore
    sta     ping_icmplen
    cmp     #PING_HEADER_SIZE
    bcc     @ignore

    ldy     ping_off
    lda     (ping_rx),y   ; Type
    cmp     #ICMP_DEST_UNREACHABLE
    bne     @not_unreachable
    lda     #PING_REPLY_UNREACH
    rts

@not_unreachable:
    cmp     #ICMP_ECHO_REPLY
    bne     @ignore

    ; Identifier and sequence number must be the ones of the request
    iny
    iny
    iny
    iny
    lda     (ping_rx),y
    cmp     #>PING_ID
    bne     @ignore
    iny
    lda     (ping_rx),y
    cmp     #<PING_ID
    bne     @ignore
    iny
    lda     (ping_rx),y
    bne     @ignore
    iny
    lda     (ping_rx),y
    cmp     ping_seq
    bne     @ignore

    lda     #PING_REPLY_OK
    rts

@ignore:
    ; Not the reply of this request : keep waiting
    jmp     @next_poll
.endproc

.proc drop_rest
    ;;@brief Read ping_rest bytes in the receive buffer of the CH395, and drop them
    ;;@modifyA
    ;;@modifyY
    lda     ping_rest
    ora     ping_rest + 1
    beq     @out

    ldy     #CH395_READ_RECV_BUF_SN
    sty     CH395_COMMAND_PORT
    lda     ping_sock
    sta     CH395_DATA_PORT
    lda     ping_rest
    sta     CH395_DATA_PORT
    lda     ping_rest + 1
    sta     CH395_DATA_PORT

@read:
    lda     CH395_DATA_PORT
    lda     ping_rest
    bne     @no_borrow
    dec     ping_rest + 1

@no_borrow:
    dec     ping_rest
    lda     ping_rest
    ora     ping_rest + 1
    bne     @read

@out:
    rts
.endproc

.proc wait_cmd_status
    ;;@brief Wait the end of the last CH395 command
    ;;@returnsA CH395_ERR_xxx (CH395_ERR_BUSY if the command is still running after the loop)
    ; Datasheet : wait at least 2 ms before each CH395_GET_CMD_STATUS
    ldx     #250 ; About 1 s

@loop:
    jsr     wait_1ms
    jsr     wait_1ms
    jsr     wait_1ms
    jsr     wait_1ms
    jsr     ch395_get_cmd_status
    cmp     #CH395_ERR_BUSY
    bne     @out
    dex
    bne     @loop

@out:
    rts
.endproc

.proc wait_1ms
    ;;@brief Wait about 1 ms (software loop, 1 MHz)
    ;;@modifyY
    ldy     #200

@loop:
    dey
    bne     @loop ; 5 cycles
    rts
.endproc

.proc compute_loss
    ;;@brief Compute the percentage of lost packets : (sent - received) * 100 / sent
    ;;@returnsA percentage
    sec
    lda     ping_sent
    sbc     ping_recv
    sta     ping_tmp + 2

    lda     #$00
    sta     ping_tmp
    sta     ping_tmp + 1

    ; ping_tmp = lost * 100
    ldx     #100

@mul:
    clc
    lda     ping_tmp
    adc     ping_tmp + 2
    sta     ping_tmp
    bcc     @no_carry
    inc     ping_tmp + 1

@no_carry:
    dex
    bne     @mul

    ; X = ping_tmp / ping_sent
@div:
    lda     ping_tmp + 1
    bne     @sub
    lda     ping_tmp
    cmp     ping_sent
    bcc     @done

@sub:
    sec
    lda     ping_tmp
    sbc     ping_sent
    sta     ping_tmp
    lda     ping_tmp + 1
    sbc     #$00
    sta     ping_tmp + 1
    inx
    bne     @div

@done:
    txa
    rts
.endproc

.proc delay
    ;;@brief Wait about one second between two requests
    lda     #$03
    sta     ping_tmp
    ldx     #$00
    ldy     #$00

@loop:
    dey
    bne     @loop
    dex
    bne     @loop
    dec     ping_tmp
    bne     @loop
    rts
.endproc

.proc parse_dec
    ;;@brief Read a decimal number (0 to 255) at (ping_ptr),y
    ;;@inputY position in the string
    ;;@returnsA value
    ;;@returnsY position of the first char after the number
    ;;@returnsC 1 if there is no digit, more than 3 digits, or if the value is greater than 255
    lda     #$00
    sta     ping_tmp
    sta     ping_tmp + 1  ; Number of digits

@digit:
    lda     (ping_ptr),y
    sec
    sbc     #'0'
    cmp     #10
    bcs     @end

    pha
    lda     ping_tmp + 1
    cmp     #$03
    bcs     @error_pla
    lda     ping_tmp
    cmp     #26           ; 26 * 10 > 255
    bcs     @error_pla
    asl                   ; * 2
    sta     ping_tmp
    asl
    asl                   ; * 8
    clc
    adc     ping_tmp      ; * 10
    sta     ping_tmp
    pla
    clc
    adc     ping_tmp
    bcs     @error
    sta     ping_tmp
    inc     ping_tmp + 1
    iny
    bne     @digit

@end:
    lda     ping_tmp + 1
    beq     @error
    lda     ping_tmp
    clc
    rts

@error_pla:
    pla

@error:
    sec
    rts
.endproc

.proc parse_ip
    ;;@brief Convert the string at ping_ptr ("192.168.1.1") into ping_ip (network order)
    ;;@returnsC 1 if the string is not an ip
    ldy     #$00
    ldx     #$00

@next:
    jsr     parse_dec
    bcs     @error
    sta     ping_ip,x
    inx
    lda     (ping_ptr),y
    cpx     #$04
    beq     @last
    cmp     #'.'
    bne     @error
    iny
    bne     @next

@last:
    cmp     #$00
    bne     @error
    clc
    rts

@error:
    sec
    rts
.endproc

.proc print_ip
    ;;@brief Display ping_ip
    lda     ping_ip
    jsr     print_dec8
    print   #'.'
    lda     ping_ip + 1
    jsr     print_dec8
    print   #'.'
    lda     ping_ip + 2
    jsr     print_dec8
    print   #'.'
    lda     ping_ip + 3
    jmp     print_dec8
.endproc

.proc print_host
    ;;@brief Display the host given on the command line
    lda     ping_host
    ldy     ping_host + 1
    BRK_TELEMON XWSTR0
    rts
.endproc

str_usage:
    .byte "usage: ping [-c count] host", $0D, $0A, 0

str_ping_prefix:
    .asciiz "ping: "

str_unknown_host:
    .byte ": Name or service not known", $0D, $0A, 0

str_cannot_resolve:
    .asciiz ": cannot resolve (error "

str_ping_header:
    .asciiz "PING "

str_ping_header_end:
    .byte ") ", .sprintf("%d(%d)", PING_DATA_SIZE, PING_IP_PACKET_SIZE), " bytes of data.", $0D, $0A, 0

str_no_socket:
    .byte "ping: no socket : network not started (netchk) or no free socket", $0D, $0A, 0

str_cannot_open_socket:
    .byte "ping: can not open the socket", $0D, $0A, 0

str_oom:
    .byte "ping: out of memory", $0D, $0A, 0

str_bytes_from:
    .asciiz " bytes from "

str_icmp_seq:
    .asciiz " icmp_seq="

str_ttl:
    .asciiz " ttl="

str_timeout:
    .asciiz "Request timeout for icmp_seq "

str_from:
    .asciiz "From "

str_unreachable:
    .byte " Destination Host Unreachable", $0D, $0A, 0

str_stats_begin:
    .asciiz "--- "

str_stats_end:
    .byte " ping statistics ---", $0D, $0A, 0

str_transmitted:
    .asciiz " packets transmitted, "

str_received:
    .asciiz " received, "

str_loss:
    .byte "% packet loss", $0D, $0A, 0
