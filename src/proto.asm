global parse_command

extern str_starts_with

section .data
    command_set db "SET", 0 ; VALUE = 1
    command_get db "GET", 0 ; VALUE = 2




section .text

parse_command:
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