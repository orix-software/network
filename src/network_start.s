
.import ch395_check_exist
.import ch395_set_fun_para
.import ch395_init
.import ch395_get_cmd_status
.import ch395_reset_all
.import ch395_get_phy_status
.import ch395_get_ip_inf
.import ch395_dhcp_enable
.import ch395_get_glob_int_status

.proc network_start
    jsr     init_bank
    print   str_starting_network

    print   version
    print   str_space_7
    print   #' '
    print   #' '
    print   #' '

    ; We try to find the ch395 256 times because sometimes data_port is sending buffer data
    ldx     #$00
    ldy     #$00

@try_to_find_ch395:
    jsr     ch395_check_exist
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
    jsr     ch395_set_fun_para
    ; Starting stack
    jsr     ch395_init

    ; Waiting for stack ...
    ; If stack does not answer after the counters in X and Y, then we displays a message, and we reset the chip
    ldy     #NETWORK_NUMBER_OF_TRY_FOR_STACK_INIT

@start_init:
    ldx     #NETWORK_NUMBER_OF_TRY_FOR_STACK_INIT

@loop:
    jsr     ch395_get_cmd_status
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
    print   str_impossible_to_start_stack


    jsr     ch395_reset_all ; Reset the chip, in that case, if chip is in unstable state, we can restart again network

    ; Error
    rts

@ch395_not_found:
    print   str_nok
    print   str_chip_network_not_found
    jsr     ch395_reset_all
    rts

@check_cable:
    print   str_ok

    lda     #$01
    sta     stack_ip_started_flag

    crlf

; Checking cable. X and Y are used to add tempo, because after stack is initialized, register for checking cable is not updated instantly, that is why, it needs to be checked with some counters

    print   str_checking_cable

    ldy     #NETWORK_NUMBER_OF_TRY_FOR_CABLE

@restart_check_cable:
    ldx     #NETWORK_NUMBER_OF_TRY_FOR_CABLE

@check_cable_disconnected:
    dex
    beq     @dec_y_temp
    jsr     ch395_get_phy_status
    cmp     #CH395_PHY_DISCONN
    beq     @check_cable_disconnected

    ; Cable connected
    print   str_space_20
    print   str_ok
    crlf

    ; Checking if we have an ipadress already

    ; Get internal ip address and store it in ip_str
    ;; FIXME Tester le status du dhcp pour voir s'il a déjà démarrer, pour éviter de le démarrer déjà
    lda     #<ip_str
    ldx     #>ip_str
    jsr     ch395_get_ip_inf

    ; is the first digit of the ip equal to 0 ? If yes start dhcp, because it means that dhcp is not started yet or was wrong
    lda     ip_str
    bne     @dhcp_started

    print   str_starting_dhcp


    lda     #CH395_DHCP_ENABLE_VAL
    jsr     ch395_dhcp_enable

    ; Waiting for dhcp
@L2:
    jsr     ch395_get_glob_int_status
    and     #GINT_STAT_DHCP
    cmp     #GINT_STAT_DHCP
    bne     @L2

@dhcp_enabled:
    print   str_space_20
    print   str_ok
    crlf

@dhcp_started:
    rts

@dec_y_temp:
    dey
    bne    @restart_check_cable
    beq    @cable_disconnected


@cable_disconnected:
    print   str_nok
    print   str_cable_disconnected

    ;jsr     _ch395_reset_all
    rts
.endproc
