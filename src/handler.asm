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

section .bss
    response_buffer resb 4096

section .text

handle_command:
    ; rsi = RespValue pointer
    mov r8, [rsi + RespValue.type]
    cmp r8, RESP_ARRAY
    jne .command_not_array

    ; Get command name
    mov r8, [rsi + RespValue.data] ; r8 = RespArray

    cmp [r8 + RespArray.len], 0
    jeq .array_empty

    mov r9, [r8 + RespArray.values] ; r9 = RespArray.values[0] pointer

    cmp [r9 + RespValue.type], RESP_BULK_STRING
    jne .command_not_string

    push rsi
    mov rsi, r9
    lea rdi, [rel COMMAND_GET]
    call is_command
    test rax,rax
    jnz .command_get

    lea rdi, [rel COMMAND_SET]
    call is_command
    test rax,rax
    jnz .command_set


    ; Unknown command
    jmp .unknown_command

    .command_not_array:
        lea rsi, [rel command_not_array_err]
        call print_null
        ret
    
    .array_empty:
        lea rsi [rel command_array_empty_err]
        call print_null
        ret
    
    .command_not_string:
        lea rsi [rel command_array_first_not_string_err]
        call print_null
        ret
    
    .command_get:
        pop rsi
        call command_get

        ret

    .command_set:
        pop rsi
        call command_get
        ret

    .unknown_command:
        pop rsi
        

        lea rax, [rel response_buffer]
        ret

command_get:

    ret

command_set:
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