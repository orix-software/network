CURLOPT_WRITEDATA = $10

.define CURL_SIZE_MAX_HOSTNAME 19
.define CURL_SIZE_MAX_URI      30

.struct curl_struct
    dest_port           .res 2
    hostname            .res CURL_SIZE_MAX_HOSTNAME
    ip_dest             .res 4
    uri                 .res CURL_SIZE_MAX_URI
    curl_opt            .res 1
.endstruct

curl_lib_zp_start   := $F0
curl_lib_ptr1       := curl_lib_zp_start ; 2 bytes
curl_current_socket := $F2
curl_src_port       := $F4
curl_dest_port      := $F6
curl_ip_dest        := $F8

