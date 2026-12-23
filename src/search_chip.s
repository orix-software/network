; search_chip : is there a CH395 ?
;
; The test is done several times : the data port can still send the data of a previous command, so
; only one try can miss the chip.

.include "telestrat.inc"

.include "ch395.inc"

.import ch395_check_exist

.export search_chip

; Returns A = CH395_DETECTED and Z = 1 if there is a CH395, or else Z = 0. Modifies X
.proc search_chip
    ldx     #$00
@try:
    jsr     ch395_check_exist           ; Modifies only A
    cmp     #CH395_DETECTED
    beq     @end
    dex
    bne     @try
    cmp     #CH395_DETECTED             ; Z = 0 : dex has set it
@end:
    rts
.endproc
