.proc  curl_easy_perform
    sta     curl_lib_ptr1
    sty     curl_lib_ptr1+1
    sty     curl_src_port+1
    sty     curl_dest_port+1
    sty     curl_ip_dest+1


    lda     #$00
    ldx     #AF_INET
    ldy     #SOCK_DGRAM
    jsr     socket

    sta     curl_current_socket
    cmp     #INVALID_SOCKET
    bne     @continue
    ; Invalid socket here

    rts
@continue:

    ; Let's compute
    lda     #curl_struct::ip_dest
    clc
    adc     curl_lib_ptr1
    bcc     @skip_inc_ip_dest
    inc     curl_ip_dest+1
@skip_inc_ip_dest:
    sta     curl_ip_dest

    lda     #curl_struct::dest_port
    clc
    adc     curl_lib_ptr1
    bcc     @skip_inc_dest_port
    inc     curl_dest_port+1
@skip_inc_dest_port:
    sta     curl_dest_port

    ; A contains the id of the socket
    lda     curl_current_socket
    socket_connect 202, (curl_dest_port), (curl_ip_dest)
    cmp     #$00
    beq     @opened
    cmp     #EISCONN
    bne     @is_busy

    rts
@is_busy:
    ; manage_error
    rts
@opened:
    print str_ok



    ldx     curl_current_socket
    jsr     socket_close

    rts
str_ok:
    .asciiz "OK"
.endproc
