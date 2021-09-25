

; SOCKET sock = socket(AF_INET, SOCK_STREAM, 0);


; unsigned char socket(unsigned char domain, unsigned char type, unsigned char protocol);
; protocol : A 
; type : X
; domain : Y

.proc _socket
    stx     type
    sta     protocol
    ; Looking for free socket
    ldx     #$00
@loop:    
    lda     socket_state,x
    beq     @found
    inx
    cpx     #NETWORK_MAX_SOCKET
    bne     @loop
    lda     #<INVALID_SOCKET
    ;ldx     #$00
@found:
    lda     #$01
    sta     socket_state,x

    lda     socket_addr_high,x
    sta     __modify+1
    sta     __modify2+1
    lda     socket_addr_low,x
    sta     __modify+2
    sta     __modify2+2

    ldy     #_SOCKET::type
    lda     type
__modify:
    sta     $dead,y

    ldy     #_SOCKET::protocol
    lda     protocol
__modify2:
    sta     $dead,y


    txa ; return id of the socket
    ; Return ptr of the socket
    

    rts
type:
    .res 1    
protocol:
    .res 1        
.endproc

socket_state:
    .res NETWORK_MAX_SOCKET

socket_addr_low:
    .byte <socket_0
    .byte <socket_1
    .byte <socket_2
    .byte <socket_3
    .byte <socket_4
    .byte <socket_5
    .byte <socket_6
    .byte <socket_7
socket_addr_high:
    .byte >socket_0
    .byte >socket_1
    .byte >socket_2
    .byte >socket_3
    .byte >socket_4
    .byte >socket_5
    .byte >socket_6
    .byte >socket_7    


socket_0:
    .tag _SOCKET
socket_1:
    .tag _SOCKET
socket_2:
    .tag _SOCKET
socket_3:
    .tag _SOCKET
socket_4:
    .tag _SOCKET
socket_5:
    .tag _SOCKET
socket_6:
    .tag _SOCKET
socket_7:
    .tag _SOCKET
