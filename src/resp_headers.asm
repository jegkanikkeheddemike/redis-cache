%define RESP_INTEGER       1
%define RESP_BULK_STRING   2
%define RESP_ARRAY         3
%define RESP_SIMPLE_STRING 4
%define RESP_ERROR         5

struc RespValue
    .type: resq 1
    .data: resq 1 ; Either pointer to value, or instance of value
endstruc

struc RespArray
    .values: resq 1 ; Pointer to RespValue[]
    .len:    resq 1
endstruc

struc RespBulkString
    .data: resq 1 ; Pointer to string data
    .len:  resq 1
endstruc