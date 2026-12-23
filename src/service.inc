; Services : functions that a bank (ROM or RAM) offers to the other banks. See docs/services.md

KERNEL_XBANK = $01                  ; BRK number of XBANK (not in telestrat.inc)

; Functions of XBANK
.define KERNEL_SERVICE_FIND              $0E ; X/Y = name (in RAM). Returns A = handle, 0 if not found
.define KERNEL_SERVICE_CALL              $0F ; X/Y = kernel_service_call struct (in RAM)
; Only for the kernel : bank 8 can't change the set by itself (see XBANK_ROUTINE.s)
.define KERNEL_SERVICE_FAR_CALL          $10

; Header of a bank which offers services, in $C000 :
;   jmp   service_entry     ; A = function, X/Y = kernel_service_call struct
;   .byte "SV"
;   .byte KERNEL_SERVICE_VERSION
;   .asciiz "name"          ; one or several names
;   .byte 0                 ; end of the names
.define KERNEL_SERVICE_ENTRY             $C000
.define KERNEL_SERVICE_HEADER            $C003
.define KERNEL_SERVICE_HEADER_VERSION    $02 ; Offset from KERNEL_SERVICE_HEADER
.define KERNEL_SERVICE_MAGIC_1           'S'
.define KERNEL_SERVICE_MAGIC_2           'V'
.define KERNEL_SERVICE_VERSION           $01

.define KERNEL_SERVICE_LAST_HANDLE       64  ; 1 to 32 : ROM banks, 33 to 64 : RAM banks

; The parameters of the function follow, they depend on the service
.struct kernel_service_call
  handle                                 .byte ; Returned by KERNEL_SERVICE_FIND
  function                               .byte
  status                                 .byte ; Written by the kernel : KERNEL_SERVICE_OK or an error
.endstruct

.define KERNEL_SERVICE_OK                $00
.define KERNEL_SERVICE_ERR_NOT_FOUND     $01 ; No service in this bank : A, X, Y have no meaning

; Routine in the main RAM (page 4, see kernel.asm) : reads a byte in the current bank
;   lda   (ADDRESS_READ_BETWEEN_BANK_DOUBLON),y
;   rts
.define KERNEL_READ_BYTE_CURRENT_BANK    $04E8
