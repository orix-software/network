
.proc network_start
    jsr     init_bank
    lda     #<str_starting_network
    ldy     #>str_starting_network
    BRK_KERNEL XWSTR0

    lda     #<version
    ldy     #>version
    BRK_KERNEL XWSTR0

    lda     #' '
    BRK_KERNEL XWR0

    ; We try to find the ch395 256 times because sometimes data_port is sending buffer data
    ldx     #$00
    ldy     #$00
@try_to_find_ch395:
    jsr     _ch395_check_exist
    cmp     #$AA
    beq     @ch395_found
    dey
    bne     @try_to_find_ch395
    dex
    bne     @try_to_find_ch395
    beq     @ch395_not_found

@ch395_found:
    ; Set autoclose socket :
    lda     #CH395_FUN_PARA_FLAG_SOCKET_CLOSE
    jsr     _ch395_set_fun_para
    ; Starting stack
    jsr     _ch395_init

    ; Waiting for stack ...
    ; If stack does not answer after the counters in X and Y, then we displays a message, and we reset the chip
    ldy     #NETWORK_NUMBER_OF_TRY_FOR_STACK_INIT

@start_init:
    ldx     #NETWORK_NUMBER_OF_TRY_FOR_STACK_INIT
@loop:
    jsr     _ch395_get_cmd_status
    cmp     #$00
    beq     @check_cable

@next_check:

    dex
    bne     @loop

    dey
    bne     @loop


    ; Set that stack of CH395 is not initialized
    lda     #$00
    sta     stack_ip_started_flag

    lda     #<str_impossible_to_start_stack
    ldy     #>str_impossible_to_start_stack
    BRK_KERNEL XWSTR0

    jsr     _ch395_reset_all ; Reset the chip, in that case, if chip is in unstable state, we can restart again network

    ; Error
    rts

@ch395_not_found:
    lda     #<str_chip_network_not_found
    ldy     #>str_chip_network_not_found
    BRK_KERNEL XWSTR0
    jsr     _ch395_reset_all
    rts


@check_cable:


    lda     #<str_ok
    ldy     #>str_ok
    BRK_KERNEL XWSTR0

    lda     #$01
    sta     stack_ip_started_flag

    BRK_KERNEL XCRLF

; Checking cable. X and Y are used to add tempo, because after stack is initialized, register for checking cable is not updated instantly, that is why, it needs to be checked with some counters

    lda     #<str_checking_cable
    ldy     #>str_checking_cable
    BRK_KERNEL XWSTR0
    ldy     #NETWORK_NUMBER_OF_TRY_FOR_CABLE
@restart_check_cable:
    ldx     #NETWORK_NUMBER_OF_TRY_FOR_CABLE
@check_cable_disconnected:
    dex
    beq     @dec_y_temp
    jsr     _ch395_get_phy_status
    cmp     #CH395_PHY_DISCONN
    beq     @check_cable_disconnected

    lda     #<str_ok
    ldy     #>str_ok
    BRK_KERNEL XWSTR0

    BRK_KERNEL XCRLF

    ; Checking if we have an ipadress already

    ; Get internal ip address and store it in ip_str
    lda     #<ip_str
    ldx     #>ip_str
    jsr     _ch395_get_ip_inf

    ; is the first digit of the ip equal to 0 ? If yes start dhcp, because it means that dhcp is not started yet or was wrong
    lda     ip_str
    bne     @dhcp_started

    lda     #<str_starting_dhcp
    ldy     #>str_starting_dhcp
    BRK_KERNEL XWSTR0

    lda     #CH395_DHCP_ENABLE_VAL
    jsr     _ch395_dhcp_enable

    ; Waiting for dhcp
@L2:
    jsr     _ch395_get_glob_int_status
    and     #GINT_STAT_DHCP
    cmp     #GINT_STAT_DHCP
    bne     @L2

@dhcp_enabled:
    lda     #<str_ok
    ldy     #>str_ok
    BRK_KERNEL XWSTR0

    BRK_KERNEL XCRLF
@dhcp_started:

    rts
@dec_y_temp:
    dey
    bne    @restart_check_cable
    beq    @cable_disconnected


@cable_disconnected:
    lda     #<str_nok
    ldy     #>str_nok
    BRK_KERNEL XWSTR0
    lda     #<str_cable_disconnected
    ldy     #>str_cable_disconnected
    BRK_KERNEL XWSTR0
    ;jsr     _ch395_reset_all
    rts
.endproc
