ICMP_HEAD_REPLY = 0
ICMP_HEAD_CODE  = 0
ICMP_HEAD_ID    = 512
ICMP_SOKE_CON	= 0
ICMP_SEND_ERR	= 1
ICMP_SEND_SUC   = 2
ICMP_RECV_ERR   = 3
ICMP_RECV_SUC   = 4
ICMP_UNRECH	    = 5
ICMP_REPLY	    = 6
ICMP_REPLY_SUC	= 7
ICMP_KEEP_NO	= 10
ICMP_HEAD_TYPE	= 8

ICMP_HEAD_SEQ	= 100
ICMP_DATA_BYTES	= 32

.struct icmpheader
    i_type     .byt
    i_code     .byt
    i_cksum    .word
    i_id       .word
    i_seq      .word
    i_data .res 32
.endstruct

.proc _ping

    ping_main_argsv := userzp   ; 2 bytes
    ping_main_argsc := userzp+2 ; 1 byte
    ping_IcmpSeq    := userzp+3 ; 1 byte
    ping_ptr1       := userzp+4 ; 2 bytes
    ping_ip_byte    := userzp+6 ; 4 bytes
    data_icmp_ptr   := userzp+11 ; 2 bytes
    ping_IcmpCont   := userzp+15 ; 2 bytes
    check_sum       := userzp+17 ; 4 bytes
    ping_tmp        := userzp+22 ; 1 bytes
    ;ping_ip_dest    := userzp+26 ; 4 bytes

    XMAINARGS = $2C
    XGETARGV  = $2E

    ;IcmpSeq

    lda     #$01
    sta     ping_IcmpSeq

    initmainargs ping_main_argsv, ping_main_argsc, 0

    jmp     @go
    cpx     #$01
    bne     @continue

@usage:
    print   @str_destination_address_require
    crlf
    rts

@is_not_and_ip:
    print       @str_is_not_and_ip
    crlf
    rts

@continue:

    ldx     #$01 ; get arg 2 ; Get the third param
    lda     ping_main_argsv
    ldy     ping_main_argsv+1

    BRK_KERNEL XGETARGV

    sta     ping_ptr1
    sty     ping_ptr1+1

    jsr     convert_to_ip_string_to_binary
    cmp     #$00

    beq     @is_not_and_ip
    sta     ping_ip_byte

    sty     ping_ip_byte+1
    stx     ping_ip_byte+2
    lda     RES
    sta     ping_ip_byte+3

    crlf

@go:
    lda     #192
    sta     ping_ip_byte
    lda     #168
    sta     ping_ip_byte+1
    lda     #1
    sta     ping_ip_byte+2
    lda     #77
    sta     ping_ip_byte+3

    print   @str_ping_header
    jsr     @display_ip
    print   #'('
    jsr     @display_ip
    print   #')'
    print   #' '

    print   @str_header_ping_end_tmp

@end:
    lda     #$00
    ldx     #AF_INET
    ldy     #CH395_PROTO_TYPE_IP_RAW
    jsr     socket
    cmp     #INVALID_SOCKET
    bne     @not_max_socket_reached
    print   @str_max_socket_reached
    rts

@not_max_socket_reached:
    sta     @current_socket
    socket_connect_without_src_ip_and_port ping_ip_byte
    cmp     #ECONNREFUSED
    bne     @start_ping
    print   @str_ping_connexion_refused
    rts

@start_ping:
    malloc .sizeof(icmpheader)
    cmp     #$FF
    bne     @not_oom

    cpy     #$FF
    bne     @not_oom
    ; OOM
    rts

@not_oom:
    sta     data_icmp_ptr
    sty     data_icmp_ptr+1


    crlf

    ; Init
    lda     #$00
    sta     ping_IcmpCont
    sta     ping_IcmpSeq

    ;UINT32 check_sum=0;
    sta     check_sum
    sta     check_sum+1
    sta     check_sum+2
    sta     check_sum+3

    jsr     @display_line_icmp


    ;IcmpCont++;
    inc     ping_IcmpCont

    ;IcmpSeq += 10;
    lda     ping_IcmpSeq
    clc
    adc     #10
    sta     ping_IcmpSeq


    ;head.i_type = ICMP_HEAD_TYPE;
    ldy     #icmpheader::i_type
    lda     #ICMP_HEAD_CODE
    sta     (data_icmp_ptr),y

    ;head.i_code = ICMP_HEAD_CODE;
    ldy     #icmpheader::i_code
    lda     #ICMP_HEAD_CODE
    sta     (data_icmp_ptr),y

    ;head.i_id   = ICMP_HEAD_ID;
    ldy     #icmpheader::i_id
    lda     #<ICMP_HEAD_ID
    sta     (data_icmp_ptr),y
    iny
    lda     #>ICMP_HEAD_ID
    sta     (data_icmp_ptr),y

    ;head.i_seq  = ICMP_HEAD_SEQ+IcmpSeq;
    ldy     #icmpheader::i_seq+1
    lda     #>ICMP_HEAD_SEQ
    sta     (data_icmp_ptr),y
    dey

    lda     #<ICMP_HEAD_SEQ
    clc
    adc     ping_IcmpSeq
    bcc     @no_inc
    pha
    iny
    lda     (data_icmp_ptr),y
    clc
    adc     #$01
    sta     (data_icmp_ptr),y
    dey
    pla
@no_inc:
    sta     (data_icmp_ptr),y

    ;memset(head.i_data,0,sizeof(head.i_data));
    ldy     #icmpheader::i_data
@L100:
    lda     #$00
    sta     (data_icmp_ptr),y
    iny
    cpy     #icmpheader::i_data+32
    bne     @L100


    ;for( i=0;i<ICMP_DATA_BYTES;i++ )
    ldx     #$00
@L200:
    ;if(i<26)
    cpx     #26
    bcc     @less_than_26

    jmp     @head_data_i_i_plus_a_sub_26

@less_than_26:

    jmp     @head_data_i_i_plus_a

@continue_modulo:

    ;if(i%2==0) check_sum += head.i_data[i]<<8;
    ;else check_sum += head.i_data[i]; 

  	;modulus, returns in register A
    txa
    stx     ping_tmp
@mod:
	sec
@modulus:
	sbc     #$02 ; mod2
	bcs     @modulus
	adc     ping_tmp
    sta     ping_tmp
    cpx     ping_tmp
    beq     @is_modulo_0 ; branch if i%2==0

    ;check_sum += head.i_data[i];

    jmp     @exit_modulo

@is_modulo_0:
    ;check_sum += head.i_data[i]<<8;
    txa
    clc
    ; FIXME unfinised
    adc     #icmpheader::i_data
    tay
    lda     (data_icmp_ptr),y
    pha
    ldy     #icmpheader::i_cksum
    lda     #$00
    sta     (data_icmp_ptr),y
    pla
    asl
    asl
    asl
    asl
    asl
    asl
    asl
    asl
    iny
    sta     (data_icmp_ptr),y

@exit_modulo;
    inx
    cpx     #ICMP_DATA_BYTES
    bne     @L200


    ; X socket
    ; AY ptr
    ; RES size buffer

    lda     #<.sizeof(icmpheader)
    sta     RES
    lda     #>.sizeof(icmpheader)
    sta     RES+1

    lda     data_icmp_ptr
    ldy     data_icmp_ptr+1

    ldx     @current_socket
    jsr     socket_send

    ; Waiting status

;     ldx     #$00
; @waiting_for_socket:
;     stx     @save_x
;     jsr     _ch395_get_cmd_status
;     pha
;     crlf
;     ldx     #$02
;     ldy     #$00
;     BRK_KERNEL XDECIM
;     pla
;     cmp     #CH395_ERR_USE
;     beq     @socket_used
;     cmp     #CH395_ERR_BUSY
;     bne     @check_socket_others_err

;    ; lda     #<str_socket_busy
;     ;ldy     #>str_socket_busy
;     ;BRK_KERNEL XWSTR0
;     ldx     @save_x
;     inx
;     cpx     #$20
;     beq     @socket_used
;     jmp     @waiting_for_socket
; @socket_used:
;     print   str_socket_use
;     rts
; @check_socket_others_err:
;     cmp     #CH395_ERR_SUCCESS
;     bne     @waiting_for_socket



; A = 0
; Y SOCK_STREAM
; X : AF_INET (erased and not used)


    ;CH395SetSocketDesIP(0,SockInf.IPAddr);                           /* ����socket 0Ŀ��IP��ַ */
    ;CH395SetSocketProtType(0,SockInf.ProtoType);                     PROTO_TYPE_IP_RAW
    ;CH395SetSocketIPRAWProto(0,SockInf.IPRAWProtoType);              /* ����Э���ֶ� */
    ;i = CH395OpenSocket(0);   


    rts

@head_data_i_i_plus_a_sub_26:
    txa
    clc
    adc     #icmpheader::i_data
    tay
    ; else head.i_data[i] = i + 'a' - 26;
    txa
    clc
    adc     #'a'
    sec
    sbc     #26
    sta     (data_icmp_ptr),y
    jmp     @continue_modulo

@head_data_i_i_plus_a:
    txa
    clc
    adc     #icmpheader::i_data
    tay

    txa
    clc
    adc     #'a'
    sta     (data_icmp_ptr),y
    jmp     @continue_modulo

  ;for( i=0;i<ICMP_DATA_BYTES;i++ ){
    ;if(i<26) head.i_data[i] = i + 'a';
    ;else head.i_data[i] = i + 'a' - 26;
    ;if(i%2==0) check_sum += head.i_data[i]<<8;
    ;else check_sum += head.i_data[i]; 
  ;}
  ;check_sum += head.i_type<<8;
  ;check_sum += head.i_code;
  ;check_sum += head.i_id;
  ;check_sum += head.i_seq;
  ;head.i_cksum = check_sum>>16;
  ;head.i_cksum += check_sum&0xffff;
  ;head.i_cksum = 0xffff - head.i_cksum;
  ;memset(SEND_BUF,0,sizeof(SEND_BUF));
  ;memcpy(SEND_BUF,&head,sizeof(head));

@display_ip:
    lda     ping_ip_byte
    ldy     #$00
    print_int ,2,2
    print   #'.'

    lda     ping_ip_byte+1
    ldy     #$00
    print_int , 2, 2
    print   #'.'

    lda     ping_ip_byte+2
    ldy     #$00
    print_int ,2, 2
    print   #'.'

    lda     ping_ip_byte+3
    ldy     #$00
    print_int ,2, 2
    rts

@display_line_icmp:
    print @str_line_begin
    jsr @display_ip
    print #':'
    print @str_icmp_req

    lda     ping_IcmpSeq
    ldy     #$00
    print_int ,2, 2
    crlf
    rts
@current_socket:
    .byt 0
@save_x:
    .res 1


@str_destination_address_require:
    .asciiz "ping: usage error: Destination address require"

@str_is_not_and_ip:
    .asciiz "Is not an ip"

@str_ping:
    .asciiz "BB bytes from AAA.BBB.CCC.DDD icmp_seq=Z ttl=YY time=X.XX ms"

@str_ping_header:
    .asciiz "PING "

@str_header_ping_end_tmp:
    .asciiz "56(84) bytes of data"

@str_line_begin:
    .asciiz "64 bytes from "

@str_icmp_req:
    .asciiz " seq="

@str_max_socket_reached:
    .asciiz "Max socket reached"

@str_ping_connexion_refused:
    .byte "Socket connection refused",$0D,$0A,0

IcmpHeader:
    ; 0
    .byte ICMP_HEAD_REPLY ;
    ; 1
    .byte ICMP_HEAD_CODE ; i_code;
    ; 2
    .word ICMP_HEAD_ID ; i_cksum;
    ;4
    .res 2   ;  i_id
    ; 6
    .res 2   ; i_seq
    ;8
    .res 32 ; i_data


;{
	  ;UINT8   i_type;
    ;UINT8   i_code;
    ;UINT16  i_cksum;
    ;UINT16  i_id;
    ;UINT16  i_seq;
	  ;UINT8   i_data[32];
;}IcmpHeader,*IcmpHead;

.endproc
