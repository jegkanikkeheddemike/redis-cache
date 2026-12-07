global _start

extern print_len
extern print_null
extern str_len
extern reset_heap
extern parse_resp
extern handle_command

section .data
    ; sockaddr_in structure (16 bytes)
    server_addr:
        dw 2                  ; AF_INET
        dw 0xEB18             ; Port 6379 (network byte order)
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

    key_info db "Key: ", 0
    value_info db "Value: ", 0

    newline db 10, 0

    responding: db "Responding: ",0

section .bss
    socket_fd resq 1
    client_fd resq 1
    
    buffer resb 4097
    read_length   resq 1
    buffer_offset resq 1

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
    call reset_heap

    ; read(client_fd, buffer, 4096)
    mov rax, 0
    mov rdi, [client_fd]
    lea rsi, [rel buffer]
    mov rdx, 4096
    syscall

    test rax, rax
    jle close_client

    mov [rel read_length], rax
    mov qword [rel buffer_offset], 0

.parse_next:
    ; Check if there are unconsumed bytes
    mov rdx, [rel read_length]
    sub rdx, [rel buffer_offset]
    jz read_loop

    ; parse_resp(buffer + offset, remaining)
    lea rsi, [rel buffer]
    add rsi, [rel buffer_offset]

    call parse_resp
    ; rax = RespValue pointer
    ; rcx = bytes consumed

    ; Advance offset BEFORE calling other functions
    add [rel buffer_offset], rcx

    ; Execute command
    mov rsi, rax
    call handle_command

    push rax
    lea rsi, [rel responding]
    call print_null
    pop rsi
    call print_null

    mov rax, rsi

    ; Write response
    mov rdi, rax
    call str_len
    mov rdx, rax
    mov rsi, rdi
    mov rdi, [client_fd]
    mov rax, 1
    syscall

    jmp .parse_next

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