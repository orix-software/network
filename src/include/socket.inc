
SOCK_STREAM = CH395_PROTO_TYPE_TCP		; stream (connection) socket	
SOCK_DGRAM	= CH395_PROTO_TYPE_UDP		; datagram (conn.less) socket	

;AF_UNIX		1	/* Unix domain sockets 		*/
AF_INET		= 2	   ;

INVALID_SOCKET= $FF

.struct _SOCKET
      type           .byte   
      protocol       .byte
      id_socket      .byte
      src_port       .res 2 
      sin_addr       .res 4 
      sin_port       .res 2
      sin_family     .byte 
.endstruct

.struct _SIN
      sin_addr       .res 4 
      sin_port       .res 2
      sin_family     .byte 
.endstruct

;sin.sin_addr = *(IN_ADDR *) hostinfo->h_addr; /* l'adresse se trouve dans le champ h_addr de la structure hostinfo */
;sin.sin_port = htons(PORT); /* on utilise htons pour le port */
;sin.sin_family = AF_INET;