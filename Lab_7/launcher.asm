; Команды без кавычек; fork/execve запускают программы ЛР5 и ЛР6.
format ELF64
public _start
section '.data' writable
names dq key8, key9, key6, keyquit
paths dq path8, path9, path6
counts db 4, 3, 1, 1
key8 db 'task8',0
key9 db 'task9',0
key6 db 'spiral',0
keyquit db 'quit',0
path8 db '../Lab_5/task8',0
path9 db '../Lab_5/task9',0
path6 db '../Lab_6/spiral',0
prompt db 'lab7> ',0
bad db 'Unknown command or invalid argument count.',10,0
exec_error db 'execve failed: build Lab_5/Lab_6 first.',10,0
done db 'All children completed.',10,0
section '.bss' writable
line rb 512
args rq 16
env rq 1
status rd 1
failed rd 1
section '.text' executable
_start:
    mov rax, [rsp]
    lea rax, [rsp+rax*8+16]
    mov [env], rax
.command:
    mov edx, 1                ; собрать завершившихся детей без ожидания
    mov rdi, -1
    call wait_children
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
    jb .read
    jmp fatal
.eof:
    test r12, r12
    jz .quit
.parse:
    mov byte [line+r12], 0
    mov rsi, line
    xor ebx, ebx
.token:
    mov al, [rsi]
    test al, al
    jz .lookup
    cmp al, 32
    ja .word
    inc rsi
    jmp .token
.word:
    cmp ebx, 15
    jae .invalid
    mov [args+rbx*8], rsi
    inc ebx
.scan:
    inc rsi
    cmp byte [rsi], 32
    ja .scan
    cmp byte [rsi], 0
    je .lookup
    mov byte [rsi], 0
    inc rsi
    jmp .token
.lookup:
    mov qword [args+rbx*8], 0
    test ebx, ebx
    jz .command
    xor r14d, r14d
.name:
    mov rdi, [args]
    mov rsi, [names+r14*8]
    call equal
    test eax, eax
    jnz .found
    inc r14
    cmp r14, 4
    jb .name
.invalid:
    mov rsi, bad
    call print
    jmp .command
.found:
    cmp bl, [counts+r14]
    jne .invalid
    cmp r14, 3
    je .quit
    mov eax, 57
    syscall
    test rax, rax
    js fatal
    jz .child
    cmp r14, 2
    jne .command             ; ЛР5 выполняется в фоне
    mov rdi, rax             ; ЛР6 получает клавиатуру до выхода по j
    xor edx, edx
    call wait_children
    jmp .command
.child:
    mov rdi, [paths+r14*8]
    mov rsi, args
    mov rdx, [env]
    mov eax, 59
    syscall
    mov rsi, exec_error
    call print
    mov edi, 127
    jmp exit
.quit:
    mov rdi, -1
    xor edx, edx             ; дождаться всех оставшихся детей
    call wait_children
    mov rsi, done
    call print
    mov edi, [failed]
    jmp exit
; RDI: PID или -1; EDX: 0 — ждать, 1 — только готовые статусы.
wait_children:
    mov eax, 61
    mov rsi, status
    xor r10d, r10d
    syscall
    cmp rax, -4
    je wait_children
    cmp rax, -10             ; ECHILD: детей больше нет
    je .done
    test rax, rax
    js fatal
    jz .done
    cmp [status], 0
    je .next
    mov [failed], 1
.next:
    test rdi, rdi
    js wait_children
.done:
    ret
equal:
    xor eax, eax
.loop:
    mov dl, [rdi]
    cmp dl, [rsi]
    jne .done
    inc rdi
    inc rsi
    test dl, dl
    jnz .loop
    inc eax
.done:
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
    mov edi, 1
exit:
    mov eax, 60
    syscall
