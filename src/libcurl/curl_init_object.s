.proc curl_init_object
    sta     RES
    sty     RES+1

    ldy     #curl_struct::hostname
    lda     #$00
    sta     (RES),y

    ldy     #curl_struct::uri
    lda     #$00
    sta     (RES),y

    ldy     #curl_struct::dest_port
    lda     #<80
    sta     (RES),y
    iny
    lda     #>80
    sta     (RES),y

    ; init to ip 0.0.0.0
    ldy     #curl_struct::ip_dest
    lda     #$00
    sta     (RES),y
    iny
    sta     (RES),y
    iny
    sta     (RES),y
    iny
    sta     (RES),y
    ; A = 0
    ldy     #curl_struct::curl_opt
    sta     (RES),y



    rts
.endproc
