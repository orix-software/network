NETWORK_NUMBER_OF_TRY_FOR_STACK_INIT = 255
NETWORK_NUMBER_OF_TRY_FOR_CABLE = 10

userzp         := $80

.macro  BRK_KERNEL   value
        .byte $00,value
.endmacro

