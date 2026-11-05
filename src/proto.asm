global parse_command_type
global parse_set


extern str_starts_with

section .data
    command_set db "SET", 0 ; VALUE = 1
    command_get db "GET", 0 ; VALUE = 2



section .bss
    cmd_args resb 4096 ; Buffer holds KEY\0VALUE\0


section .text

parse_command_type:
    ; rdi = pointer to command string

    ; Check for SET command
    lea rsi, [rel command_set]
    call str_starts_with
    mov r8, rax
    mov rax, 1 ; VALUE for SET
    cmp r8, 0
    je .found_command


    ; Check for GET command
    lea rsi, [rel command_get]
    call str_starts_with
    mov r8, rax
    mov rax, 2 ; VALUE for GET
    cmp r8, 0
    je .found_command

    ; Command not found
    mov rax, 0
    ret

    .found_command:
        ret


parse_set:
    ; rdi = pointer to command string
    add rdi, 4 ; Move past "SET "
    mov rsi, 0 ; md_write_offset

    ; Copy key string to cmd_args
    .copy_key:
        mov r8b, [rdi]

        cmp r8b, 32 ; Check for space (ASCII 32)
        je .key_done

        mov [cmd_args + rsi], r8b
        add rdi, 1
        add rsi, 1
        jmp .copy_key

    .key_done:
        mov byte [cmd_args + rsi], 0 ; Null-terminate key
        add rdi, 1 ; Move past space
        add rsi, 1

    .copy_value:
        mov r8b, [rdi]

        cmp r8b, 13 ; Check for carriage return (ASCII 13)
        jne .no_carriage_return
        
        mov r9b, [rdi+1]
        cmp r9b, 10 ; Check for newline (ASCII 10)
        je .value_done


        .no_carriage_return:
            

        mov [cmd_args + rsi], r8b
        add rdi, 1
        add rsi, 1
        jmp .copy_value
    
    .value_done:
        mov byte [cmd_args + rsi], 0 ; Null-terminate value
        lea rax, [cmd_args] ; Return pointer to cmd_args
        ret