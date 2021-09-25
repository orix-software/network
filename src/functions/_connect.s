
.export _connect
;if(connect(sock,(SOCKADDR *) &sin, sizeof(SOCKADDR)) == SOCKET_ERROR)

; A & Y sin
; X socket

.proc _connect
    stx     save_fd_sock
    sta     @__sin_addr_modify+1
    sta     @__sin_family_modify+1
    sta     @__sin_port_modify+1
    sta     RESB

    sty     @__sin_addr_modify+2
    sty     @__sin_family_modify+2
    sty     @__sin_port_modify+2
    sty     RESB

    lda     socket_addr_high,x
    sta     RES
    lda     socket_addr_low,x
    sta     RES+1
    
    ldx     #_SIN::sin_addr
    ldy     #_SOCKET::sin_addr
@__sin_addr_modify:    
    lda     $dead,x
    sta     (RES),y
    iny
    inx
    cpx     #_SIN::sin_addr+4
    bne     @__sin_addr_modify

.ifdef WITH_NETWORK_DEBUG
    BRK_KERNEL XCRLF
    print   network_debug_str
    ldy     #_SOCKET::sin_addr
    lda     (RES),y
    ldx     #$03
    ldy     #$00
    BRK_KERNEL XDECIM
    
.endif
    ; set ip addr
    ldy     #_SOCKET::sin_addr+1
    lda     (RES),y
    tax
    dey
    lda     (RES),y
    tay
    lda     save_fd_sock
    jsr     _ch395_set_ip_addr_sn

    ldx     #_SIN::sin_family
    ldy     #_SOCKET::sin_family
@__sin_family_modify:    
    lda     $dead,x
    sta     (RES),y
    tax
    ; Set proto
    lda     save_fd_sock
    jsr     _ch395_set_proto_type_sn

    ldx     #_SIN::sin_port
    ldy     #_SOCKET::sin_port
@__sin_port_modify:    
    lda     $dead,x
    sta     (RES),y
    iny
    inx
    cpx     #$02
    bne     @__sin_port_modify

    ; dest port
    ldy     #_SOCKET::sin_port ; socket 0
    lda     (RES),y
    tax
    iny
    lda     (RES),y
    tay
    jsr     _ch395_set_des_port_sn
    
    ; source port
    lda     #CH395_SOCKET1 ; socket 0
    ldx     #>201
    ldy     #<201
    jsr     _ch395_set_sour_port_sn    
    
    ; Open socket
    lda     #CH395_SOCKET1 ; socket 0
    jsr     _ch395_open_socket_sn


    ; Waiting status 
@waiting_for_socket:
    jsr     _ch395_get_cmd_status
    pha
    ldx     #$02
    ldy     #$00
    BRK_KERNEL XDECIM

    
    pla
    cmp     #CH395_ERR_USE
    beq     @socket_used
    cmp     #CH395_ERR_BUSY
    bne     @check_socket_others_err

    print   str_socket_busy

    jmp     @waiting_for_socket
@error:
    rts    
@socket_used:
    print   str_socket_use
    rts
@check_socket_others_err:    
    cmp     #CH395_ERR_SUCCESS
    bne     @waiting_for_socket



    rts
saveY:    
    .res 1
save_fd_sock:
    .res 1    
    
.endproc
.ifdef WITH_NETWORK_DEBUG
network_debug_str:
    .byte "Ip address to connect : ",0
.endif

;sin.sin_addr = *(IN_ADDR *) hostinfo->h_addr; /* l'adresse se trouve dans le champ h_addr de la structure hostinfo */
;sin.sin_port = htons(PORT); /* on utilise htons pour le port */
;sin.sin_family = AF_INET;