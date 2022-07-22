
CURLOPT_VERBOSE   = $04
CURLOPT_HEADER    = $02
CURLOPT_WRITEDATA = $01

.define CURL_SIZE_MAX_HOSTNAME 19
.define CURL_SIZE_MAX_URI      30

.struct curl_struct
    dest_port           .res 2
    hostname            .res CURL_SIZE_MAX_HOSTNAME
    ip_dest             .res 4
    uri                 .res CURL_SIZE_MAX_URI
; Behavior :
; * CURLOPT_HEADER
    curl_opt            .res 2
    curl_opt_ptr        .res 2 ; For instance only fp
.endstruct

curl_lib_zp_start        := $E0
curl_lib_ptr1            := curl_lib_zp_start ; 2 bytes
curl_current_socket      := $E2
curl_src_port            := $E4 ; 2 bytes
curl_count_0A_header     := $E4 ; 1 byte
curl_count_0D_header     := $E5 ; 1 byte
curl_dest_port           := $E6
curl_pos_length_file_str := $E6 ; 1 byte
curl_ip_dest             := $E8
curl_buffer              := $EA ; 2 byte
; let curl_tmp1 near curl_tmp1 because it's used for a ptr
curl_tmp1                := $EC ; 1 byte
curl_tmp2                := $ED
curl_fp                  := $EE ; 2 bytes
curl_savey               := $F0 ; one byte
curl_lib_ptr2            := $F2 ; 2 bytes
curl_lib_ptr3            := $F4 ; 2 bytes


