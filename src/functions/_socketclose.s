.export _socketclose

; A id of the socket

.proc _socketclose
    tax
    lda     #$00
    sta     socket_state,x
    rts
.endproc
