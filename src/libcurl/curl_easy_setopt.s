; A & Y ptr
; HRS1 option ID
; RES ptr last arg

.proc  curl_easy_setopt
    sta     curl_lib_ptr1
    sty     curl_lib_ptr1+1

    ldy     #curl_struct::curl_opt
    lda     (curl_lib_ptr1),y
    ora     HRS1
    sta     (curl_lib_ptr1),y

    ; store fp
    ldy     #curl_struct::curl_opt_ptr
    lda     RES
    sta     (curl_lib_ptr1),y
    iny
    lda     RES+1
    sta     (curl_lib_ptr1),y
    rts
.endproc
