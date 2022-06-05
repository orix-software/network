

; SOCKET sock = socket(AF_INET, SOCK_STREAM, 0);


; unsigned char socket(unsigned char domain, unsigned char type, unsigned char protocol);
; protocol : A
; type : X
; domain : Y

.proc _socket
 

    rts

.endproc
