global handle_command

extern print_null


%include "src/resp_headers.asm"


section .data
    command_not_array_err db "Command value is not an array",0

    command_array_empty_err db "Command array is empty",0

    command_array_first_not_string_err db "First entry in command is not string",0


    COMMAND_GET db "GET",0
    COMMAND_SET db "SET",0

    unknown_command_1 db "-Unknown command '",0
    unknown_command_2 db "'",13,10,0

    debug_type_msg db "First entry type: ", 0
    hex_digits db "0123456789ABCDEF", 0
    newline db 10, 0

    resp_ok db "+OK",13,10,0

section .bss
    debug_buffer resb 32
    response_buffer resb 4096

section .text

handle_command:
    ; rsi = RespValue pointer

    push rbp
    mov rbp, rsp
    sub rsp, 32

    mov [rbp - 8], rsi        ; Original RespValue*

    ; Check top-level type
    cmp qword [rsi + RespValue.type], RESP_ARRAY
    jne .command_not_array

    ; Get RespArray*
    mov rax, [rsi + RespValue.data]
    test rax, rax
    jz .command_not_array

    ; Check array length
    cmp qword [rax + RespArray.len], 0
    je .array_empty

    ; Get pointer to array of RespValue*
    mov rax, [rax + RespArray.values]
    test rax, rax
    jz .command_not_string

    ; IMPORTANT: Dereference the first array slot!
    mov rax, [rax]
    test rax, rax
    jz .command_not_string

    mov [rbp - 16], rax      ; First RespValue*

    ; Check element type
    cmp qword [rax + RespValue.type], RESP_BULK_STRING
    jne .command_not_string

    ; Get RespBulkString*
    mov rax, [rax + RespValue.data]
    test rax, rax
    jz .command_not_string

    ; Null bulk strings cannot be command names
    cmp qword [rax + RespBulkString.len], 0
    jl .command_not_string

    mov [rbp - 24], rax      ; RespBulkString*

    ; Check GET
    mov rsi, rax
    lea rdi, [rel COMMAND_GET]
    call is_command

    test rax, rax
    jnz .command_get

    ; Check SET
    mov rsi, [rbp - 24]
    lea rdi, [rel COMMAND_SET]
    call is_command

    test rax, rax
    jnz .command_set

    jmp .unknown_command

    .command_not_array:
        lea rsi, [rel command_not_array_err]
        call print_null
        leave
        ret

    .array_empty:
        lea rsi, [rel command_array_empty_err]
        call print_null
        leave
        ret

    .command_not_string:
        lea rsi, [rel debug_type_msg]
        call print_null

        mov rax, [rbp - 16]
        test rax, rax
        jz .return_error

        mov rdi, [rax + RespValue.type]
        call print_hex

        lea rsi, [rel newline]
        call print_null

        lea rsi, [rel command_array_first_not_string_err]
        call print_null

    .return_error:
        leave
        ret

    .command_get:
        mov rsi, [rbp - 8]
        call command_get
        leave
        ret

    .command_set:
        mov rsi, [rbp - 8]
        call command_set
        leave
        ret

    .unknown_command:
        cld

        ; Destination buffer
        lea rdi, [rel response_buffer]

        ; Copy "-Unknown command '"
        lea rsi, [rel unknown_command_1]
        mov rcx, 18
        rep movsb

        ; Get RespBulkString*
        mov rsi, [rbp - 24]

        ; Get command length
        mov rcx, [rsi + RespBulkString.len]

        ; Limit to remaining buffer space
        cmp rcx, 4074
        jbe .copy_command

        mov rcx, 4074

    .copy_command:
        ; Get actual string data pointer
        mov rsi, [rsi + RespBulkString.data]

        ; Copy command name
        rep movsb

        ; Append "'\r\n"
        mov byte [rdi], 39
        inc rdi

        mov byte [rdi], 13
        inc rdi

        mov byte [rdi], 10
        inc rdi

        ; Null terminate
        mov byte [rdi], 0

        ; Return response buffer
        lea rax, [rel response_buffer]

        leave
        ret

command_get:
    ; $2\r\n13\r\n

    mov byte [rel response_buffer + 0], '$'
    mov byte [rel response_buffer + 1], '2'
    mov byte [rel response_buffer + 2], 13
    mov byte [rel response_buffer + 3], 10
    mov byte [rel response_buffer + 4], '1'
    mov byte [rel response_buffer + 5], '3'
    mov byte [rel response_buffer + 6], 13
    mov byte [rel response_buffer + 7], 10
    mov byte [rel response_buffer + 8], 0

    lea rax, [rel response_buffer]
    ret


command_set:
    ; +OK\r\n

    mov byte [rel response_buffer + 0], '+'
    mov byte [rel response_buffer + 1], 'O'
    mov byte [rel response_buffer + 2], 'K'
    mov byte [rel response_buffer + 3], 13
    mov byte [rel response_buffer + 4], 10
    mov byte [rel response_buffer + 5], 0

    lea rax, [rel response_buffer]
    ret

is_command:
    ; rsi = RespBulkString*
    ; rdi = null-terminated string
    ; rax = 1 if equal, 0 otherwise

    mov rcx, [rsi + RespBulkString.len]
    mov rsi, [rsi + RespBulkString.data]

    .loop:
        test rcx, rcx
        jz .check_end

        mov al, [rsi]
        cmp al, [rdi]
        jne .not_equal

        inc rsi
        inc rdi
        dec rcx
        jmp .loop

    .check_end:
        ; Ensure the null-terminated string has no remaining characters
        cmp byte [rdi], 0
        jne .not_equal

        mov eax, 1
        ret

    .not_equal:
        xor eax, eax
        ret
print_hex:
    ; rdi = value to print
    ; Prints 64-bit value in hexadecimal

    lea rsi, [rel debug_buffer]
    mov rcx, 16

.loop:
    mov rax, rdi
    shr rax, 60
    and eax, 0xF

    mov al, [rel hex_digits + rax]
    mov [rsi], al

    inc rsi
    shl rdi, 4

    loop .loop

    mov byte [rsi], 0

    lea rsi, [rel debug_buffer]
    call print_null

    ret