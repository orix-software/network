.define telnet_size_buffer 100
.define MAX_LENGTH_TELNETD_COMMAND 100

.proc _telnetd

    telnetd_length_recv := userzp ; 2 bytes


    lda     stack_ip_started_flag
    bne     @start

    print   str_no_networking
    rts

@start:
    ; Close socket

    print starting_telnet
    crlf
    lda     #$00
    sta     current_socket

    malloc 100, ptr3

    ; lda     #TELNET_SOCKET_ID ; socket 0
    ; jsr     _ch395_close_socket_sn

    SOCKET AF_INET, SOCK_STREAM, 0
    sta     current_socket

    print   str_waiting_for_client

    BIND current_socket, 23

    ACCEPT current_socket


; @wait_connection:

;     lda     current_socket ; socket 0
;     jsr     _ch395_get_int_status_sn

;     and     #CH395_SINT_STAT_CONNECT
;     cmp     #CH395_SINT_STAT_CONNECT ; Success
;     bne     @wait_connection

    print   str_connexion_from
    ldx     #>@remote_ip_info
    ldy     #<@remote_ip_info

    lda     current_socket
    jsr     _ch395_get_remot_ipp_sn

    ; Displays remote ip
    ldx     #$00

@L1:
    stx     saveX
    lda     @remote_ip_info,x
    ldy     #$00
    ldx     #$01
    BRK_KERNEL XDECIM

    ldx     saveX
    inx

    cpx     #4
    beq     @out

    php
    print   #'.'
    plp

    bne     @L1

@out:
    print   #':'

    ; Display dest port
    lda     @remote_ip_info+4
    ldy     @remote_ip_info+5
    ldx     #$03
    BRK_KERNEL XDECIM

    crlf

; Sending auth (login)
@start_transaction:
    ; lda     auth_disabled
    ; beq     @launch_prompt
    ; jmp     @no_auth

@launch_prompt:
    SENDTO current_socket, prompt, 1
    ;SENDTO current_socket, str_login, 14

@listen_login:
    print   @str_listening
    crlf
    lda     current_socket
    jsr     _ch395_get_socket_status_sn
    cpx     #CH395_TCP_ESTABLISHED
    bne     @problem_not_established

    RECVFROM current_socket, buffer, NOT_USED

    cpy     #EOK
    beq     @login_inserted
    cpy     #ETIMEDOUT
    beq     @listen_login

    SOCKETCLOSE current_socket
    ; FIXME FREE !
    print str_unknown
    crlf
    rts

@is_timeout:
    print str_tmout
    crlf
    rts

@problem_not_established:
    txa
;    lda     #12 ; 12
    ldy     #00 ; 0 because the number is 12 (from A)
    print_int  ,2, 2

    print @str_disconnected
    rts


; @waiting_for_login_output:
;     lda     current_socket ; socket 0
;     jsr     _ch395_get_int_status_sn
;     and     #CH395_SINT_STAT_SENBUF_FREE
;     cmp     #CH395_SINT_STAT_SENBUF_FREE
;     bne     @waiting_for_login_output

; @waiting_for_login:
;     jsr     @read_telnet_socket  ; read login
;     cmp     #$00
;     beq     @exit
;     cmp     #$01
    ;beq     @login_inserted


    ; Copy login inserted
@login_inserted:
    ; Write command
    sta     telnetd_length_recv
    stx     telnetd_length_recv+1

    ldx     #$00
@copy_login:
    lda     buffer,x
    BRK_KERNEL XWR0
    inx
    cpx     telnetd_length_recv
    bne     @copy_login
    jmp     @listen_login


    SENDTO current_socket, str_password, 11


@waiting_for_password:
    jsr     @read_telnet_socket  ; read login
    cmp     #$00
    beq     @exit
    cmp     #$01
    beq     @password_inserted

@password_inserted:
    ldx     #$FF
@check_char:
    inx
    cpx     #08
    beq     @good_login
    lda     login_send,x

    cmp     login,x
    bne     @authorization_failed
    beq     @check_char

@good_login:
    ldx     #$FF

@check_char_pwd:
    inx
    cpx     #08
    beq     @good_password
    lda     buffer,x
    cmp     pwd,x
    bne     @authorization_failed
    beq     @check_char_pwd


@good_password:

@no_auth:
   ; jmp     @exit
    lda     #$83   ; WRITE socket
    BRK_KERNEL     XOP0

@restart_line:
    jsr     @displays_prompt

@read_commands:
    jsr     @read_telnet_socket
    cmp     #$00
    beq     @exit
    cmp     #$01
    beq     @execute

    bne     @read_commands
@exit:



@execute:
    ldy     #$00

@prepare_for_exec:
    lda     buffer,y
    cmp     #$0A
    beq     @end_of_copy_exec
    cmp     #$0D
    beq     @end_of_copy_exec
    cmp     #$00
    beq     @end_of_copy_exec
    sta     (ptr3),y
    sta     $bb80+80,y

    iny
    cpy     #MAX_LENGTH_TELNETD_COMMAND
    bne     @prepare_for_exec

@end_of_copy_exec:
    lda     #$00
    sta     (ptr3),y

    lda     ptr3
    ldy     ptr3+1
    ldx     #$00
    BRK_KERNEL XEXEC

    cmp    #EOK
    beq    @restart_line
    ;cmp    #EOK
    bne    @restart_line
    cmp    #ENOMEM
    bne    @check_too_many_open_files
    print  @str_oom
    jmp    @restart_line


@authorization_failed:
    jmp     @start_transaction

@check_too_many_open_files:
   cmp    #EMFILE
   bne    @check_i_o_error
   print  @str_too_many_open_files
   jmp    @restart_line

@check_i_o_error:
   cmp    #EIO
   bne    @check_format_error
   print  @str_i_o_error
   jmp    @restart_line

@check_format_error:
    cmp    #ENOEXEC
    bne    @close_and_exit
    print  @str_enoexec
    jmp    @restart_line

@close_and_exit:
    jsr    @close_socket
    rts

@read_telnet_socket:
    BRK_KERNEL XRD0
    asl     KBDCTC
    bcc     @no_ctrl

@close_socket:
    ; Close socket
    lda     current_socket
    jsr     _ch395_close_socket_sn
    lda     #$00 ; Send exit value
    rts

    ; exit
@no_ctrl:
    lda     current_socket ; socket 0
    jsr     _ch395_get_recv_len_sn
    cmp     #$00
    beq     @read_telnet_socket

    sta     length_receveived
    stx     length_receveived+1

    ; Read buffer

    lda     #<buffer
    sta     ptr1
    lda     #>buffer
    sta     ptr1+1

    lda     current_socket ; socket 0
    ldx     #>telnet_size_buffer
    ldy     #<telnet_size_buffer

    jsr     _ch395_read_recv_buf_sn

    lda     #$01 ; Normal execution
    rts

@displays_prompt:
    lda     current_socket ; socket 0
    ldx     #>prompt
    stx     ptr1+1
    ldx     #<prompt
    stx     ptr1
    ldy     #<2
    ldx     #>2
    jsr     _ch395_write_send_buf_sn

@waiting_for_prompt_output:
    lda     current_socket ; socket 0
    jsr     _ch395_get_int_status_sn
    and     #CH395_SINT_STAT_SEND_OK
    cmp     #CH395_SINT_STAT_SEND_OK
    bne     @waiting_for_prompt_output
    rts

@remote_ip_info:
    .res 6

@str_disconnected:
    .asciiz "Disconnected"

@str_i_o_error:
    .byte "I/O error",$0D,$0A,$00

@str_too_many_open_files:
    .byte "Too many open files",$0D,$0A,$00

@str_oom:
    .byte "OOM",$0D,$0A,$00

@str_enoexec:
    .byte "enoexec",$0D,$0A,$00

@str_listening:
    .asciiz "Listening ..."

str_authorization_failed:
    .byte "Authorization failed",$0A,$0D,00

str_connexion_from:
    .byte "Connection established from ",$00

str_waiting_for_client:
    .byte "Waiting for client ...",$0D,$0A,$00

str_no_networking:
    .byte "Network is not started",$0D,$0A,$00

str_tmout:
    .asciiz "socket timeout"

str_unknown:
    .asciiz "unknown network socket error"

login_send:
    .res 9



password_send:
    .res 9

str_login:
    .byte "Orix Login : ",0

str_password:
    .byte "Password : ",0

login:
    .asciiz "networks"

pwd:
    .asciiz "tototiti"

saveX:
    .res 1

buffer:
    .res    telnet_size_buffer

length_receveived:
    .res 2

starting_telnet:
    .asciiz "Starting telnetd"

prompt:
    .byte "/#",0

auth_disabled:
    .byte 0

current_socket:
    .res 1

.endproc
