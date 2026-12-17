format ELF64
public main
extrn rand
extrn srand
extrn time
extrn atoi
extrn exit

section '.text' executable
main:
    push rbp
    cmp edi, 2
    ja fail
    mov r14d, edi
    mov r15, rsi
    xor edi, edi
    call time
    cmp r14d, 2
    jne .seed
    mov rdi, [r15+8]
    call atoi
.seed:
    mov edi, eax
    call srand
    ; TCP-сокет, повторное использование порта, bind, listen.
    mov eax, 41
    mov edi, 2
    mov esi, 1
    xor edx, edx
    syscall
    test rax, rax
    js fail
    mov r12, rax
    mov rdi, r12
    mov eax, 54
    mov esi, 1
    mov edx, 2
    mov r10, reuse
    mov r8d, 4
    syscall
    test rax, rax
    js fail
    mov eax, 49
    mov rdi, r12
    mov rsi, address
    mov edx, 16
    syscall
    test rax, rax
    js fail
    mov eax, 50
    mov rdi, r12
    mov esi, 1
    syscall
    test rax, rax
    js fail
    mov eax, 1
    mov edi, 1
    mov rsi, ready
    mov edx, ready_len
    syscall
    mov eax, 43
    mov rdi, r12
    xor esi, esi
    xor edx, edx
    syscall
    test rax, rax
    js fail
    mov rbx, rax
    ; Игроку и дилеру по две карты из колоды на 36 карт.
    call take_card
    mov r13d, eax
    call take_card
    add r13d, eax
    call take_card
    mov r14d, eax
    call take_card
    add r14d, eax
    cmp r13d, 21
    ja .lose
.turn:
    mov rsi, prompt
    mov edx, prompt_len
    call send_state
.read:
    xor eax, eax
    mov rdi, rbx
    mov rsi, command
    mov edx, 1
    syscall
    cmp rax, -4
    je .read
    test rax, rax
    js fail
    jz .close
    mov al, [command]
    cmp al, 10
    je .read
    cmp al, 13
    je .read
    cmp al, 'q'
    je .quit
    cmp al, 's'
    je .stand
    cmp al, 'h'
    jne .turn
    call take_card
    add r13d, eax
    cmp r13d, 21
    ja .lose
    je .stand
    jmp .turn
.stand:
    cmp r14d, 17
    jae .compare
    call take_card
    add r14d, eax
    jmp .stand
.compare:
    cmp r14d, 21
    ja .win
    cmp r13d, r14d
    ja .win
    jb .lose
    mov rsi, draw
    mov edx, draw_len
    jmp .finish
.win:
    mov rsi, win
    mov edx, win_len
    jmp .finish
.lose:
    mov rsi, lose
    mov edx, lose_len
    jmp .finish
.quit:
    mov rsi, bye
    mov edx, bye_len
.finish:
    mov byte [score], '!'
    call send_state
.close:
    mov eax, 3
    mov rdi, rbx
    syscall
    mov eax, 3
    mov rdi, r12
    syscall
    xor edi, edi
    call exit

take_card:
    sub rsp, 8
    call rand
    add rsp, 8
    xor edx, edx
    div dword [remaining]
    xor eax, eax
    mov al, [deck+rdx]
    dec dword [remaining]
    mov ecx, [remaining]
    mov r9b, [deck+rcx]
    mov [deck+rdx], r9b
    ret

two_digits:
    xor edx, edx
    mov ecx, 10
    div ecx
    add al, '0'
    add dl, '0'
    mov [rsi], al
    mov [rsi+1], dl
    ret

send_state:
    push rsi
    push rdx
    mov eax, r13d
    mov rsi, you_score
    call two_digits
    mov eax, r14d
    mov rsi, dealer_score
    call two_digits
    mov rsi, score
    mov edx, score_len
    call send_all
    pop rdx
    pop rsi
    jmp send_all

send_all:
    mov eax, 44            ; sendto для подключённого TCP-сокета
    mov rdi, rbx
    mov r10d, 4000h        ; MSG_NOSIGNAL: отключение клиента не вызывает SIGPIPE
    xor r8d, r8d
    xor r9d, r9d
    syscall
    cmp rax, -4
    je send_all
    test rax, rax
    jle fail
    add rsi, rax
    sub rdx, rax
    jnz send_all
    ret

fail:
    mov eax, 1
    mov edi, 2
    mov rsi, error_msg
    mov edx, error_len
    syscall
    mov edi, 1
    call exit

section '.data' writable
address dw 2, 03D9h        ; IPv4, TCP-порт 55555 в сетевом порядке байтов
        dd 0              ; 0.0.0.0
        dq 0
reuse dd 1
remaining dd 36
deck db 4 dup(6,7,8,9,10,2,3,4,11)
ready db 'Server: port 55555, waiting for a player...',10
ready_len = $-ready
score db '? You: '
you_score db '00'
      db ' Dealer: '
dealer_score db '00'
      db ' | '
score_len = $-score
prompt db 'h=hit s=stand q=quit',10
prompt_len = $-prompt
win db 'WIN',10
win_len = $-win
lose db 'LOSE',10
lose_len = $-lose
draw db 'DRAW',10
draw_len = $-draw
bye db 'BYE',10
bye_len = $-bye
error_msg db 'Server error: socket, connection or arguments.',10
error_len = $-error_msg
section '.bss' writable
command rb 1
