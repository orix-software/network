; Shared by _at.s and ppp0.s. After service.inc and usb_service.inc

; Offsets in the malloc
AT_CALL             = 0                             ; usb_service_call
AT_NAME             = AT_CALL + .sizeof(usb_service_call) ; Name of the service
AT_RX               = AT_NAME + 8
AT_RX_SIZE          = 64
AT_TX               = AT_RX + AT_RX_SIZE
AT_TX_SIZE          = 112                           ; XEXEC : 110 characters max
AT_BUFFER_SIZE      = AT_TX + AT_TX_SIZE

.assert AT_BUFFER_SIZE < 256, error, "at : the buffer is read with Y"

; Offsets in usb_device_struct (usbcore)
AT_DEVICE_VENDOR    = 2 + 8
AT_DEVICE_PRODUCT   = 2 + 10

; 1/10 s
AT_TIMEOUT_FIRST    = 30                            ; Nothing received
AT_TIMEOUT_QUERY    = 50                            ; Question : only the echo is received
AT_TIMEOUT_VALUE    = 10                            ; Question : a line of the answer is received
AT_TIMEOUT_NEXT     = 250                           ; Other commands : at+net_commit=1 can take 25 s

; Not used by the services
AT_ERR_NO_SERVICE   = $FD
AT_ERR_NO_ANSWER    = $FC                           ; ppp0_update
AT_ERR_NO_MEMORY    = $FB                           ; ppp0_update
AT_ERR_ROM          = $FA                           ; ppp0_update : the bank network is not in RAM

; ppp0_state
PPP0_NONE           = 0                             ; No cable, or never asked
PPP0_UP             = 1                             ; The modem answers
PPP0_NO_ANSWER      = 2

at_cmdline  := userzp       ; 2 bytes
at_buf      := userzp + 2   ; 2 bytes : malloc
at_pos      := userzp + 4   ; 1 byte
at_count    := userzp + 5   ; 1 byte
at_last     := userzp + 6   ; 1 byte  : clock when the last byte was received
at_timeout  := userzp + 7   ; 1 byte
at_line     := userzp + 8   ; 5 bytes : first characters of the current line
at_line_len := userzp + 13  ; 1 byte
at_speed    := userzp + 14  ; 4 bytes
at_tmp      := userzp + 18  ; 4 bytes
at_length   := userzp + 22  ; 1 byte  : length of the command, with CR LF
at_query    := userzp + 23  ; 1 byte  : 1 if the command ends with '?'
at_escape   := userzp + 24  ; 1 byte  : 1 with the option -e

AT_LINE_SIZE        = 5
