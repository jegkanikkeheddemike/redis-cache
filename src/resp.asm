global parse_resp

global RESP_INTEGER
global RESP_BULK_STRING
global RESP_ARRAY
global RESP_SIMPLE_STRING
global RESP_ERROR

global RespValue
global RespArray
global RespBulkString

extern malloc

%include "src/resp_headers.asm"


section .text

parse_resp:
    ; rsi = buffer address
    ; rdx = buffer length
    ;
    ; Returns:
    ; rax = pointer to RespValue
    ; rcx = bytes consumed

    jmp parse_message
parse_message:
    ; rsi = buffer address
    ; rdx = buffer length

    test rdx, rdx
    jz .invalid

    cmp byte [rsi], '*'
    je .array

    cmp byte [rsi], '$'
    je .bulk_string

    cmp byte [rsi], ':'
    je .integer

    cmp byte [rsi], '+'
    je .simple_string

    cmp byte [rsi], '-'
    je .error

.invalid:
    xor eax, eax
    xor ecx, ecx
    ret

.array:
    jmp parse_array

.bulk_string:
    jmp parse_bulk_string

.integer:
    jmp parse_integer

.simple_string:
    mov edi, RESP_SIMPLE_STRING
    jmp parse_line_string

.error:
    mov edi, RESP_ERROR
    jmp parse_line_string

parse_decimal:
    ; rsi = pointer to decimal string
    ; rdx = available bytes
    ;
    ; Returns:
    ; rax = signed integer
    ; rcx = bytes consumed, INCLUDING CRLF
    ;
    ; Stops at first non-digit.
    ; Assumes valid CRLF termination.
    ; Does not perform overflow checking.

    xor eax, eax
    xor ecx, ecx

    xor r8d, r8d
    mov r9d, 1                 ; Sign

    test rdx, rdx
    jz .done

    cmp byte [rsi], '-'
    jne .loop

    mov r9d, -1
    inc rcx

.loop:
    cmp rcx, rdx
    jae .done

    movzx r10d, byte [rsi + rcx]

    cmp r10b, '0'
    jb .done

    cmp r10b, '9'
    ja .done

    imul rax, rax, 10

    sub r10, '0'
    add rax, r10

    inc rcx
    jmp .loop

.done:
    imul rax, r9

    ; Include CRLF
    add rcx, 2

    ret

parse_integer:
    ; rsi = buffer
    ; rdx = buffer length
    ;
    ; Returns RespValue*

    push rbp
    mov rbp, rsp
    sub rsp, 32

    mov [rbp - 8], rsi
    mov [rbp - 16], rdx

    ; Parse decimal after ':'
    inc rsi
    dec rdx
    call parse_decimal

    ; Save parsed integer and consumed bytes
    mov [rbp - 24], rax
    lea rax, [rcx + 1]
    mov [rbp - 32], rax

    ; allocate RespValue
    mov rdi, RespValue_size
    call malloc

    mov qword [rax + RespValue.type], RESP_INTEGER
    mov rcx, [rbp - 24]
    mov [rax + RespValue.data], rcx

    mov rcx, [rbp - 32]

    leave
    ret

parse_bulk_string:
    ; rsi = buffer
    ; rdx = buffer length
    ;
    ; Returns RespValue*

    push rbp
    mov rbp, rsp
    sub rsp, 64

    mov [rbp - 8], rsi
    mov [rbp - 16], rdx

    ; Parse length after '$'
    inc rsi
    dec rdx
    call parse_decimal

    mov [rbp - 24], rax

    ; Header size = prefix + decimal + CRLF
    lea rax, [rcx + 1]
    mov [rbp - 32], rax

    ; allocate RespBulkString
    mov rdi, RespBulkString_size
    call malloc

    mov [rbp - 40], rax

    ; Check for null bulk string ($-1)
    cmp qword [rbp - 24], -1
    je .null_string

    ; Negative lengths other than -1 are invalid
    cmp qword [rbp - 24], 0
    jl .invalid

    ; Check that the payload and trailing CRLF fit
    mov rax, [rbp - 32]
    add rax, [rbp - 24]
    add rax, 2

    cmp rax, [rbp - 16]
    ja .invalid

    mov [rbp - 48], rax

    ; Data pointer = buffer + header size
    mov rax, [rbp - 8]
    add rax, [rbp - 32]

    mov rdx, [rbp - 40]
    mov [rdx + RespBulkString.data], rax

    mov rax, [rbp - 24]
    mov [rdx + RespBulkString.len], rax

    jmp .create_value

.null_string:
    mov rax, [rbp - 40]
    mov qword [rax + RespBulkString.data], 0
    mov qword [rax + RespBulkString.len], -1

    mov rax, [rbp - 32]
    mov [rbp - 48], rax

.create_value:
    mov rdi, RespValue_size
    call malloc

    mov qword [rax + RespValue.type], RESP_BULK_STRING

    mov rdx, [rbp - 40]
    mov [rax + RespValue.data], rdx

    mov rcx, [rbp - 48]

    leave
    ret

.invalid:
    xor eax, eax
    xor ecx, ecx

    leave
    ret

parse_line_string:
    ; rsi = buffer
    ; rdx = buffer length
    ; edi = RESP_SIMPLE_STRING or RESP_ERROR
    ;
    ; Returns RespValue*

    push rbp
    mov rbp, rsp
    sub rsp, 64

    mov [rbp - 8], rsi
    mov [rbp - 16], rdx
    mov [rbp - 24], rdi

    ; Find CRLF
    mov r8, 1

.scan:
    lea rax, [r8 + 1]

    cmp rax, [rbp - 16]
    jae .invalid

    mov rsi, [rbp - 8]

    cmp byte [rsi + r8], 13
    jne .next

    cmp byte [rsi + r8 + 1], 10
    je .found

.next:
    inc r8
    jmp .scan

.found:
    ; r8 = position of CR
    mov [rbp - 32], r8

    ; allocate RespBulkString
    mov rdi, RespBulkString_size
    call malloc

    mov [rbp - 40], rax

    ; Data starts after prefix
    mov rdx, [rbp - 8]
    lea rdx, [rdx + 1]

    mov [rax + RespBulkString.data], rdx

    mov rdx, [rbp - 32]
    mov [rax + RespBulkString.len], rdx

    ; allocate RespValue
    mov rdi, RespValue_size
    call malloc

    mov rdx, [rbp - 24]
    mov [rax + RespValue.type], rdx

    mov rdx, [rbp - 40]
    mov [rax + RespValue.data], rdx

    ; Consumed = prefix + content + CRLF
    mov rcx, [rbp - 32]
    add rcx, 3

    leave
    ret

.invalid:
    xor eax, eax
    xor ecx, ecx

    leave
    ret

parse_array:
    ; rsi = buffer
    ; rdx = buffer length
    ;
    ; Returns RespValue*

    push rbp
    mov rbp, rsp
    sub rsp, 96

    mov [rbp - 8], rsi          ; Original buffer
    mov [rbp - 16], rdx         ; Original length

    ; Parse array length after '*'
    inc rsi
    dec rdx
    call parse_decimal

    mov [rbp - 24], rax        ; Element count

    ; Header size = prefix + decimal + CRLF
    lea rax, [rcx + 1]
    mov [rbp - 32], rax

    ; Negative array lengths are invalid
    cmp qword [rbp - 24], 0
    jl .invalid

    ; allocate RespArray
    mov rdi, RespArray_size
    call malloc

    mov [rbp - 40], rax

    ; allocate array of RespValue pointers
    mov rax, [rbp - 24]
    test rax, rax
    jz .empty_array

    imul rdi, rax, 8
    call malloc

    mov [rbp - 48], rax
    jmp .initialize

.empty_array:
    mov qword [rbp - 48], 0

.initialize:
    ; Initialize RespArray
    mov rax, [rbp - 40]
    mov rdx, [rbp - 48]

    mov [rax + RespArray.values], rdx

    mov rdx, [rbp - 24]
    mov [rax + RespArray.len], rdx

    ; Initialize parsing state
    mov qword [rbp - 56], 0

    mov rax, [rbp - 8]
    add rax, [rbp - 32]

    mov [rbp - 64], rax        ; Current cursor

    mov rax, [rbp - 16]
    sub rax, [rbp - 32]

    mov [rbp - 72], rax        ; Remaining bytes

.loop:
    ; Have we parsed all elements?
    mov rax, [rbp - 56]
    cmp rax, [rbp - 24]
    jae .finished

    ; Parse next element
    mov rsi, [rbp - 64]
    mov rdx, [rbp - 72]

    call parse_message

    ; Check for parsing failure
    test rax, rax
    jz .invalid

    test rcx, rcx
    jz .invalid

    ; Store parsed RespValue pointer
    mov rdx, [rbp - 48]
    mov r8, [rbp - 56]

    mov [rdx + r8 * 8], rax

    ; Advance cursor
    add [rbp - 64], rcx
    sub [rbp - 72], rcx

    ; Increment element index
    inc qword [rbp - 56]

    jmp .loop

.finished:
    ; Total bytes consumed
    mov rax, [rbp - 64]
    sub rax, [rbp - 8]

    mov [rbp - 80], rax

    ; allocate RespValue
    mov rdi, RespValue_size
    call malloc

    mov qword [rax + RespValue.type], RESP_ARRAY

    mov rdx, [rbp - 40]
    mov [rax + RespValue.data], rdx

    mov rcx, [rbp - 80]

    leave
    ret

.invalid:
    xor eax, eax
    xor ecx, ecx

    leave
    ret