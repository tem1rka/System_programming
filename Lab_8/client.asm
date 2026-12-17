format ELF64
public main
extrn inet_addr
extrn exit

section '.text' executable
main:
    push rbp
    cmp edi, 2
    ja fail
    jne .socket
    mov rdi, [rsi+8]
    call inet_addr
    cmp eax, -1
    je fail
    mov dword [address+4], eax
.socket:
    mov eax, 41
    mov edi, 2
    mov esi, 1
    xor edx, edx
    syscall
    test rax, rax
    js fail
    mov rbx, rax
    mov eax, 42
    mov rdi, rbx
    mov rsi, address
    mov edx, 16
    syscall
    test rax, rax
    js fail
.frame:
    xor r12d, r12d
.receive:
    cmp r12, 127
    jae fail
    xor eax, eax
    mov rdi, rbx
    mov rsi, buffer
    add rsi, r12
    mov edx, 1
    syscall
    cmp rax, -4
    je .receive
    test rax, rax
    js fail
    jz .close
    inc r12
    cmp byte [rsi], 10
    jne .receive
    mov rsi, buffer
    mov rdx, r12
.print:
    mov eax, 1
    mov edi, 1
    syscall
    cmp rax, -4
    je .print
    test rax, rax
    jle fail
    add rsi, rax
    sub rdx, rax
    jnz .print
    cmp byte [buffer], '!'
    je .close
    ; Вводим одну команду и дочитываем строку до Enter.
.input:
    xor eax, eax
    xor edi, edi
    mov rsi, buffer
    mov edx, 1
    syscall
    cmp rax, -4
    je .input
    test rax, rax
    js fail
    jz .eof
    cmp byte [buffer], 10
    je .input
.discard:
    xor eax, eax
    xor edi, edi
    mov rsi, buffer+1
    mov edx, 1
    syscall
    cmp rax, -4
    je .discard
    test rax, rax
    js fail
    jz .send
    cmp byte [buffer+1], 10
    jne .discard
    jmp .send
.eof:
    mov byte [buffer], 'q'
.send:
    mov eax, 44
    mov rdi, rbx
    mov rsi, buffer
    mov edx, 1
    mov r10d, 4000h
    xor r8d, r8d
    xor r9d, r9d
    syscall
    cmp rax, -4
    je .send
    cmp rax, 1
    jne fail
    jmp .frame
.close:
    mov eax, 3
    mov rdi, rbx
    syscall
    xor edi, edi
    call exit

fail:
    mov eax, 1
    mov edi, 2
    mov rsi, error_msg
    mov edx, error_len
    syscall
    mov edi, 1
    call exit

section '.data' writable
address dw 2, 03D9h
        dd 0100007Fh      ; 127.0.0.1 по умолчанию
        dq 0
error_msg db 'Client error. Start server first; optional argument is an IPv4 address.',10
error_len = $-error_msg
section '.bss' writable
buffer rb 128
