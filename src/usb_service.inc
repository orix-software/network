; Services of the bank usbcore : "usb" and "serial"
; Same file in usbcore/src and network/src

; Parameters : kernel_service_call struct (service.inc), then :
.struct usb_service_call
  header                  .res .sizeof(kernel_service_call)
  buffer                  .word ; In the main RAM
  length                  .byte ; SERIAL_READ : size of the buffer. SERIAL_WRITE : number of bytes
  index                   .byte ; USB_GET_DEVICE : 0 for the first device
  speed                   .dword ; SERIAL_OPEN : bauds
.endstruct

; Service "usb"
USB_GET_COUNT             = $00 ; Returns A = number of devices found by the last detection
USB_GET_DEVICE            = $01 ; index, buffer (20 bytes, usb_device_struct) : returns A = SERVICE_OK or an error
USB_ENUMERATE             = $02 ; Detect the devices again (resets the USB bus). Returns A = number of devices

; Service "serial" : USB / RS232 cable, 8N1
SERIAL_OPEN               = $20 ; speed. Returns A = SERVICE_OK or an error
SERIAL_CLOSE              = $21
SERIAL_READ               = $22 ; buffer, length. Returns A = SERVICE_OK or an error, Y = number of bytes (0 : nothing received)
SERIAL_WRITE              = $23 ; buffer, length. Returns A = SERVICE_OK or an error

; Errors. $01 to $07 : USB_ERR_* (usb.inc, usblib)
SERVICE_OK                = $00
SERIAL_ERR_NO_DEVICE      = $20 ; No USB device
SERIAL_ERR_NOT_SUPPORTED  = $21 ; The USB device is not a known cable
SERIAL_ERR_NOT_OPENED     = $22
USB_ERR_INDEX             = $23
SERVICE_ERR_ROM           = $FE ; usbcore is not in a RAM bank
SERVICE_ERR_FUNCTION      = $FF
