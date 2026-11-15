global _start

extern print_len
extern print_null
extern parse_command_type
extern parse_set
extern str_len

section .data
    ; sockaddr_in structure (16 bytes)
    server_addr:
        dw 2                  ; AF_INET
        dw 0x901F             ; Port 8080 (network byte order)
        dd 0                  ; INADDR_ANY (0.0.0.0)
        dq 0                  ; Padding

    socket_error db "Error creating socket", 10
    socket_error_len equ $ - socket_error

    bind_error db "Error binding socket", 10
    bind_error_len equ $ - bind_error

    listen_error db "Error listening on socket", 10
    listen_error_len equ $ - listen_error

    accept_error db "Error accepting connection", 10
    accept_error_len equ $ - accept_error

    client_connected db "Client connected", 10
    client_connected_len equ $ - client_connected

    client_disconnected db "Client disconnected", 10
    client_disconnected_len equ $ - client_disconnected


    unknown_command db "Unknown command", 10
    unknown_command_len equ $ - unknown_command

    unknown_command_resp_1 db "-Unknown command '"
    unknown_command_resp_1_len equ $ - unknown_command_resp_1
    unknown_command_resp_2 db "'", 10,13
    unknown_command_resp_2_len equ $ - unknown_command_resp_2
    

    set_command db "SET command received", 10
    set_command_len equ $ - set_command

    get_command db "GET command received", 10
    get_command_len equ $ - get_command


    key_info db "Key: ", 0
    value_info db "Value: ", 0

    newline db 10, 0

section .bss
    socket_fd resq 1
    client_fd resq 1
    buffer resb 4097

    error_addr resq 1
    error_len resq 1

section .text

_start:
    ; socket(AF_INET, SOCK_STREAM, 0)
    mov rax, 41               ; sys_socket
    mov rdi, 2                ; AF_INET
    mov rsi, 1                ; SOCK_STREAM
    xor rdx, rdx              ; protocol = 0
    syscall

    
    lea r8, [rel socket_error]
    mov [error_addr], r8
    mov qword [error_len], socket_error_len
    test rax, rax
    js exit_error

    mov [socket_fd], rax


    ; bind(socket_fd, &server_addr, 16)
    mov rax, 49               ; sys_bind
    mov rdi, [socket_fd]
    lea rsi, [rel server_addr]
    mov rdx, 16
    syscall

    lea r8, [rel bind_error]
    mov [error_addr], r8
    mov qword [error_len], bind_error_len
    test rax, rax
    js exit_error


    bind_success:

    ; listen(socket_fd, 10)
    mov rax, 50               ; sys_listen
    mov rdi, [socket_fd]
    mov rsi, 10
    syscall

    test rax, rax
    lea r8, [rel listen_error]
    mov [error_addr], r8
    mov qword [error_len], listen_error_len
    js exit_error

accept_loop:

    ; accept(socket_fd, NULL, NULL)
    mov rax, 43               ; sys_accept
    mov rdi, [socket_fd]
    xor rsi, rsi
    xor rdx, rdx
    syscall

    lea r8, [rel accept_error]
    mov [error_addr], r8
    mov qword [error_len], accept_error_len
    test rax, rax
    js exit_error

    mov [client_fd], rax

    lea rsi, [rel client_connected]
    mov rdx, client_connected_len
    call print_len

    

read_loop:
    ; We want to ensure we have one extra byte we never write to for null termination
    ; read(client_fd, buffer, 4096)
    mov rax, 0                ; sys_read
    mov rdi, [client_fd]
    lea rsi, [rel buffer]
    mov rdx, 4096
    syscall

    test rax, rax
    jle close_client

    ; Parse command
    lea rdi, [rel buffer]
    call parse_command_type
    cmp rax, 0
    je .unknown_command
    cmp rax, 1
    je .set_command
    cmp rax, 2
    je .get_command


    .unknown_command:
        lea rsi, [rel unknown_command]
        mov rdx, unknown_command_len
        call print_len

        lea rsi, [rel buffer]
        call print_null



        ; Respond with unknown command message

        
        lea rsi, [rel unknown_command_resp_1] ; Unknown command part 1
        mov rdx, unknown_command_resp_1_len

        mov rax, 1              ; sys_write
        mov rdi, [client_fd]
        syscall

        ; Send the actual command that was received



        lea rsi, [rel unknown_command_resp_2] ; Unknown command part 2
        mov rdx, unknown_command_resp_2_len

        mov rax, 1              ; sys_write
        mov rdi, [client_fd]
        syscall


        jmp read_loop
        

    
    .set_command:
        lea rsi, [rel set_command]
        mov rdx, set_command_len
        call print_len

        lea rdi, [rel buffer]
        call parse_set
        
        push rax; save address of parsed command
        mov rdi, rax;
        call str_len
        push rax; save length of parsed command

        lea rsi, [rel key_info]
        call print_null
        mov rsi, [rsp + 8]; retrieve address of parsed command
        call print_null
        lea rsi, [rel newline]
        call print_null

        lea rsi, [rel value_info]
        call print_null
        pop r8; restore length of parsed command
        pop r9; restore address of parsed command
        lea rsi, [r9 + r8 + 1]; move to the value part of the command
        call print_null
        lea rsi, [rel newline]
        call print_null
        
        

        jmp read_loop
    
    .get_command:
        lea rsi, [rel get_command]
        mov rdx, get_command_len
        call print_len
        jmp read_loop

    ; ; write(stdout, buffer, bytes_received)
    ; mov rdx, rax              ; Number of bytes received
    ; mov rax, 1                ; sys_write
    ; mov rdi, 1                ; stdout
    ; lea rsi, [rel buffer]
    ; syscall

    ; jmp read_loop


close_client:

    ; close(client_fd)
    mov rax, 3                ; sys_close
    mov rdi, [client_fd]
    syscall

    jmp accept_loop


exit_error:
    mov rax, 1              ; sys_write
    mov rdi, 1              ; stdout
    mov rsi, [rel error_addr]
    mov rdx, [rel error_len]
    syscall


    mov rax, 60               ; sys_exit
    mov rdi, 1
    syscall