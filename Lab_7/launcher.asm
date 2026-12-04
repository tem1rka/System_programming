; fork + execve: task8/task9 из ЛР5 и spiral из ЛР6.
; Запускать из Lab_7. Аргументы разделяются пробелами, без кавычек.
format ELF64
public _start
section '.data' writable
prompt db 'lab7> ',0
intro db 'Commands: task8 file1 file2 new_output | task9 input new_output | spiral | quit',10,0
key8 db 'task8',0
key9 db 'task9',0
key6 db 'spiral',0
keyquit db 'quit',0
path8 db '../Lab_5/task8',0
path9 db '../Lab_5/task9',0
path6 db '../Lab_6/spiral',0
bad db 'Unknown command or invalid argument count.',10,0
exec_error db 'execve failed: build Lab_5/Lab_6 executables first.',10,0
system_error db 'launcher: input, fork or wait4 error',10,0
done db 'All children completed.',10,0
section '.bss' writable
line rb 512
args rq 16
env rq 1
active rq 1
failed rd 1
status rd 1
foreground rd 1
program rq 1
section '.text' executable
_start:
    mov rax, [rsp]
    lea rax, [rsp+rax*8+16]
    mov [env], rax
    mov rsi, intro
    call print
.loop:
    call reap
    mov rsi, prompt
    call print
    xor r12d, r12d
.read:
    xor eax, eax
    xor edi, edi
    lea rsi, [line+r12]
    mov edx, 1
    syscall
    cmp rax, -4
    je .read
    test rax, rax
    js fatal
    jz .eof
    cmp byte [rsi], 10
    je .parse
    inc r12
    cmp r12, 511
    jae fatal
    jmp .read
.eof:
    test r12, r12
    jz .quit
.parse:
    mov byte [line+r12], 0
    mov rsi, line
    xor ebx, ebx
.spaces:
    cmp byte [rsi], ' '
    je .skip
    cmp byte [rsi], 9
    jne .token
.skip:
    inc rsi
    jmp .spaces
.token:
    cmp byte [rsi], 0
    je .parsed
    cmp ebx, 15
    jae .invalid
    mov [args+rbx*8], rsi
    inc ebx
.scan:
    mov al, [rsi]
    test al, al
    jz .parsed
    cmp al, ' '
    je .separate
    cmp al, 9
    je .separate
    inc rsi
    jmp .scan
.separate:
    mov byte [rsi], 0
    inc rsi
    jmp .spaces
.parsed:
    mov qword [args+rbx*8], 0
    test ebx, ebx
    jz .loop
    mov rdi, [args]
    mov rsi, keyquit
    call equal
    test eax, eax
    jnz .quit
    mov [foreground], 0
    mov rsi, key8
    call equal
    test eax, eax
    jnz .task8
    mov rsi, key9
    call equal
    test eax, eax
    jnz .task9
    mov rsi, key6
    call equal
    test eax, eax
    jz .invalid
    cmp ebx, 1
    jne .invalid
    mov [foreground], 1        ; ncurses получает терминал до клавиши j
    mov [program], path6
    jmp .fork
.task8:
    cmp ebx, 4
    jne .invalid
    mov [program], path8
    jmp .fork
.task9:
    cmp ebx, 3
    jne .invalid
    mov [program], path9
.fork:
    mov eax, 57
    syscall
    test rax, rax
    js fatal
    jz .child
    inc [active]
    cmp [foreground], 0
    je .loop                  ; ЛР5 работает, родитель принимает новую команду
    mov rdi, rax
.wait_foreground:
    mov eax, 61
    mov rsi, status
    xor edx, edx
    xor r10d, r10d
    syscall
    cmp rax, -4
    je .wait_foreground
    test rax, rax
    js fatal
    dec [active]
    call record_status
    jmp .loop
.child:
    mov rdi, [program]
    mov rsi, args
    mov rdx, [env]
    mov eax, 59
    syscall
    mov rsi, exec_error
    call print
    mov edi, 127
    mov eax, 60
    syscall
.invalid:
    mov rsi, bad
    call print
    jmp .loop
.quit:
    cmp [active], 0
    je .exit
    mov eax, 61
    mov rdi, -1
    mov rsi, status
    xor edx, edx
    xor r10d, r10d
    syscall
    cmp rax, -4
    je .quit
    test rax, rax
    js fatal
    dec [active]
    call record_status
    jmp .quit
.exit:
    mov rsi, done
    call print
    mov edi, [failed]
    mov eax, 60
    syscall

; Убираем уже завершившихся детей без блокировки ввода.
reap:
    cmp [active], 0
    je .done
.again:
    mov eax, 61
    mov rdi, -1
    mov rsi, status
    mov edx, 1                ; WNOHANG
    xor r10d, r10d
    syscall
    cmp rax, -4
    je .again
    test rax, rax
    js fatal
    jz .done
    dec [active]
    call record_status
    cmp [active], 0
    jne .again
.done:
    ret
record_status:
    cmp [status], 0
    je .done
    mov [failed], 1
.done:
    ret

; RDI и RSI сохраняются: сравниваем команду с несколькими именами.
equal:
    xor ecx, ecx
.loop:
    mov al, [rdi+rcx]
    cmp al, [rsi+rcx]
    jne .no
    test al, al
    jz .yes
    inc rcx
    jmp .loop
.yes:
    mov eax, 1
    ret
.no:
    xor eax, eax
    ret
print:
    xor edx, edx
.length:
    cmp byte [rsi+rdx], 0
    je .write
    inc rdx
    jmp .length
.write:
    mov eax, 1
    mov edi, 1
    syscall
    ret
fatal:
    mov rsi, system_error
    call print
    mov edi, 1
    mov eax, 60
    syscall
