


.define curl_buffer_size_main_memory 4096


curl_debug_out=0

.include "../libcurl/include/curl.inc"

.proc _curl

    curl_main_argsv      := userzp    ; 2 bytes
    curl_main_argsc      := userzp+2  ; 1 byte
    curl_ip_dest         := userzp+3  ; 4 bytes
    curl_ptr1            := userzp+7  ; 2 bytes
    curl_struct_ptr      := userzp+9  ; 2 bytes
    curl_current_ptr_arg := userzp+11 ; 2 bytes
    curl_bkp_offset_src  := userzp+13 ; 1 byte
    curl_bkp_offset_dest := userzp+14 ; 1 byte


    lda     stack_ip_started_flag
    bne     @start

    lda     #<str_no_networking
    ldy     #>str_no_networking
    BRK_KERNEL XWSTR0
    lda     #$01
    ldy     #$00
    rts

@start:
    ; get arg

    XMAINARGS = $2C
    XGETARGV  = $2E

    lda     #$00 ; return args with cut

 ;   FIXME initmainargs ptr_mainargs, value_address

    BRK_KERNEL XMAINARGS
    sta     curl_main_argsv
    sty     curl_main_argsv+1

    stx     curl_main_argsc

    cpx     #$01
    bne     @ip_provided


@usage:
    print usage_str
    crlf
    rts

@exit:
    rts

@exit_oom:
    print @str_oom
    rts

@str_oom:
    .asciiz "OOM"

@ip_provided:
    malloc  .sizeof(curl_struct)
    cmp     #$00
    bne     @store
    cpy     #$00
    bne     @store
    beq     @exit_oom

@store:
    sta     curl_struct_ptr
    sty     curl_struct_ptr+1

    jsr     curl_init_object

; Fixme arg
    ldx     #$02 ; (get second arg) looking if -o is set
    lda     curl_main_argsv
    ldy     curl_main_argsv+1
    BRK_KERNEL XGETARGV
    sta     curl_current_ptr_arg
    sty     curl_current_ptr_arg+1

    ldy     #$00
    lda     (curl_current_ptr_arg),y
    cmp     #'-'
    bne     @no_param
    iny
    lda     (curl_current_ptr_arg),y
    cmp     #'o'
    bne     @not_dash_o_param

    ; Get other arg
    ; Fixme arg
    ldx     #$03 ; looking if -o is set
    lda     curl_main_argsv
    ldy     curl_main_argsv+1
    BRK_KERNEL XGETARGV
    sta     curl_current_ptr_arg
    sty     curl_current_ptr_arg+1

    fopen (curl_current_ptr_arg), (O_WRONLY | O_CREAT | O_TRUNC),,curl_fp

    cpx     #$FF
    bne     @ok_fopen
    cmp     #$FF
    bne     @ok_fopen
    print   str_cannot_open
    print   (curl_current_ptr_arg)
    crlf
    lda     #$01 ; Error
    ldy     #$01
    rts

@ok_fopen:
    sta     RES
    stx     RES+1

    lda     #CURLOPT_WRITEDATA
    sta     HRS1

    lda     curl_struct_ptr
    ldy     curl_struct_ptr+1

    jsr     curl_easy_setopt

    jmp     @no_param

@not_dash_o_param:
    lda     (curl_current_ptr_arg),y
    cmp     #'v'
    bne     @not_dash_v_param

@not_dash_v_param:

@no_param:

    ; Free command line arg
    mfree (curl_main_argsv)
    ; FIXME Orix sdk
    ldx     #$01 ; get arg 2 the url
    lda     curl_main_argsv
    ldy     curl_main_argsv+1
    BRK_KERNEL XGETARGV
    sta     curl_current_ptr_arg
    sty     curl_current_ptr_arg+1

    jsr     curl_parse_url

    lda     curl_struct_ptr
    ldy     curl_struct_ptr+1
    jsr     curl_print_object

    ; Compute the ptr of hostname in curl struct and send it to resolver
    lda     curl_struct_ptr+1
    sta     curl_ptr1+1

    lda     #curl_struct::hostname
    clc
    adc     curl_struct_ptr
    bcc     @skip_inc
    inc     curl_ptr1+1

@skip_inc:
    ldy     curl_ptr1+1
    ; A and Y are set to hostname ptr of curl struct
    jsr     gethostbyname
    cmp     #$00
    bne     @resolve_ok
    ; We get A=0 X_nberror

    jsr     netdberror

    print   str_cannot_resolve


    rts
@resolve_ok:

;A, X, Y, TR1
    ; now save in struct
    sty     curl_ptr1 ; Save Y
    ldy     #curl_struct::ip_dest
    sta     (curl_struct_ptr),y
    iny
    lda     curl_ptr1
    sta     (curl_struct_ptr),y
    iny
    txa
    sta     (curl_struct_ptr),y
    iny
    lda     TR1
    sta     (curl_struct_ptr),y

    lda     curl_struct_ptr
    ldy     curl_struct_ptr+1
    jsr     curl_print_object

    lda     curl_struct_ptr
    ldy     curl_struct_ptr+1
    jsr     curl_easy_perform
    rts

@write_file:
    ; [IN] AY contains the length to write
; [IN] PTR_READ_DEST must be set because it's the ptr_dest
; [MODIFIED] TR0,PTR_READ_DEST, YA
; fwrite( void * restrict buffer, size_t blocSize, FILE * restrict stream );
; [UNCHANGED] X
.ifdef curl_debug
    lda     length_receveived
    ldy     length_receveived+1
    ldx     #$03
    stx     DEFAFF
    BRK_KERNEL XDECIM
.endif

;    print   str_writing

    lda     main_buffer_ptr
    sta     ptr1
    lda     main_buffer_ptr+1
    sta     ptr1+1


    lda     main_buffer_ptr
    sta     PTR_READ_DEST

    lda     main_buffer_ptr+1
    sta     PTR_READ_DEST+1

    ldx     fp_curl  ; Only One byte
    lda     length_receveived
    ldy     length_receveived+1
    ; FIXME SDK
    BRK_KERNEL XFWRITE
    rts

fp_curl:
    .res 2

length_receveived:
    .res 2

main_buffer_ptr:
    .res 2

str_cannot_open:
    .asciiz "Can not open :"

str_ishost:
    .asciiz "Is host!"

str_cannot_resolve:
    .byte "Can not resolv",$0A,$0D,$00

.include "../libcurl/curl_print_object.s"
.include "../libcurl/curl_parse_url.s"
.include "../libcurl/curl_init_object.s"
.include "../libcurl/curl_easy_perform.s"
.include "../libcurl/curl_easy_setopt.s"

usage_str:
    .asciiz "curl url -o outputfile"


.endproc
