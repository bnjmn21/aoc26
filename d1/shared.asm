global str_print
global str_append_u64
global str_append_char
global str_find_char
global str_try_parse_u64
global str_parse_u64
global exit
global panic
global memcpy
global memcpy_reverse
global memzero
global file_open_read
global file_read
global file_close
global bytevec_new
global bytevec_resize_larger
global bytevec_grow
global bytevec_free
global insert_sorted_descending
global insert_sorted_ascending

section .data
	str_append_char_err_msg db "Unable to append char, ran out of string capacity", 10
	str_append_char_err_len equ $ - str_append_char_err_msg
	file_not_found_msg db "File not found", 10
	file_not_found_len equ $ - file_not_found_msg
	file_read_err_msg db "Failed to read file", 10
	file_read_err_len equ $ - file_read_err_msg
	file_close_err_msg db "Failed to close file", 10
	file_close_err_len equ $ - file_close_err_msg
	out_of_mem_msg db "Out of memory", 10
	out_of_mem_len equ $ - out_of_mem_msg
	bytevec_free_err_msg db "Error occurred while unmapping memory", 10
	bytevec_free_err_len equ $ - bytevec_free_err_msg
	str_parse_u64_err_msg db "Failed to parse u64", 10
	str_parse_u64_err_len equ $ - str_parse_u64_err_msg

section .text

; == ABI ==
; Return: RAX
; Args: RDI, RSI, RDX, RCX, R8, R9
; Caller-saved: R10, R11
; Callee-saved: RBX, RBP, R12..R15

; Prints a string to stdout.
; RDI: in str ptr
; RSI: in str len
str_print:
	mov rdx, rsi
	mov rsi, rdi
str_print_loop:
	push rdx
	push rsi
	mov rax, 1
	mov rdi, 1
	syscall
	cmp rax, -1
	jz str_print_err
	pop rsi
	pop rdx
	cmp rsi, rax
	jle str_print_end
	add rdi, rax
	sub rsi, rax
str_print_end:
	ret
str_print_err:
	mov rdi, 2
	call exit

; Appends a formatted u64 to the end of a string.
; Modifies RSI to the new length.
; Panics if `str len` would exceed `str cap`.
; RDI: in str ptr
; RSI: io str len
; RDX: in str cap
; RCX: in value to print
;
; if we get 0, we just print that.
; we print the digits to a temporary location first in reverse order,
; then we reverse and copy it to the actual string.
str_append_u64:
	cmp rcx, 0
	jz str_append_u64_zero
	sub rsp, 24 ; temp string
	xor r11, r11
	mov r10, rdx
	mov rax, rcx
str_append_u64_main_loop:
	cmp rax, 0
	jz str_append_u64_main_end
	xor rdx, rdx
	mov rcx, 10
	div rcx
	add rdx, 48
	mov [rsp + r11], rdx
	inc r11
	jmp str_append_u64_main_loop
str_append_u64_main_end:
	mov rdx, r10
	dec r11
str_append_u64_rev_loop:
	mov rcx, [rsp + r11]
	call str_append_char
	cmp r11, 0
	jz str_append_u64_end
	dec r11
	jmp str_append_u64_rev_loop
str_append_u64_end:
	add rsp, 24 ; dealloc temp string
	ret
str_append_u64_zero:
	mov rcx, 48 ; "0"
	call str_append_char
	ret

; Appends a char to a string.
; Modifies RSI to the new length.
; Panics if `str len` would exceed `str cap`
; RDI: in str ptr
; RSI: io str len
; RDX: in str cap
; CL : in char
str_append_char:
	cmp rdx, rsi
	jle str_append_char_err
	mov byte [rdi + rsi], cl
	inc rsi
	ret
str_append_char_err:
	mov rdi, str_append_char_err_msg
	mov rsi, str_append_char_err_len
	call panic

; Searches for a char in a string.
; RDI: in str ptr
; RSI: in str len
; DL : in char
; RAX: out first matching index, or -1 if char wasn't found
str_find_char:
	xor rax, rax
str_find_char_loop:
	cmp byte [rdi], dl
	jz str_find_char_end
	cmp rsi, rax
	jle str_find_char_notfound
	inc rax
	inc rdi
	jmp str_find_char_loop
str_find_char_end:
	ret
str_find_char_notfound:
	mov rax, -1
	ret

; Attempts to parse a u64 from the given string.
; RDI: in str ptr
; RSI: in str len
; RDX: out 1 if it failed to parse, else 0
; RAX: out number
str_try_parse_u64:
	xor rax, rax
	xor rdx, rdx
	cmp rsi, 0
	jz str_try_parse_u64_err
str_try_parse_u64_loop:
	cmp rsi, 0
	jz str_try_parse_u64_end
	mov rcx, 10
	mul rcx
	cmp rdx, 0
	jnz str_try_parse_u64_err
	mov cl, [rdi]
	sub cl, 48
	cmp cl, 10
	jge str_try_parse_u64_err
	add rax, rcx
	inc rdi
	dec rsi
	jmp str_try_parse_u64_loop
str_try_parse_u64_end:
	xor rdx, rdx
	ret
str_try_parse_u64_err:
	mov rdx, 1
	ret

; Attempts to parse a u64 from the given string.
; Panics if the provided string couldn't be parsed.
; RDI: in str ptr
; RSI: in str len
; RAX: out number
str_parse_u64:
	call str_try_parse_u64
	cmp rdx, 1
	jz str_parse_u64_err
	ret
str_parse_u64_err:
	mov rdi, str_parse_u64_err_msg
	mov rsi, str_parse_u64_err_len
	call panic

; Exits the program.
; RDI: in error code
exit:
	mov rax, 60
	syscall

; Prints an error then exits with error code 1.
; RDI: in str ptr of panic message
; RSI: in str len of panic message
panic:
	call str_print
	mov rdi, 1
	call exit

; Copies some memory. The source and target regions must
; be nonoverlapping, or `dst addr` must be lower than `src addr`.
; RDI: in dst addr
; RSI: in src addr
; RDX: in len
memcpy:
	xor rcx, rcx
memcpy_loop:
	cmp rcx, rdx
	jz memcpy_end
	mov r8, [rsi + rcx]
	mov [rdi + rcx], r8
	inc rcx
	jmp memcpy_loop
memcpy_end:
	ret

; Copies some memory. The source and target regions must
; be nonoverlapping, or `dst addr` must be higher than `src addr`.
; RDI: in dst addr
; RSI: in src addr
; RDX: in len
memcpy_reverse:
memcpy_reverse_loop:
	cmp rdx, 0
	jz memcpy_reverse_end
	dec rdx
	mov r8, [rsi + rdx]
	mov [rdi + rdx], r8
	jmp memcpy_reverse_loop
memcpy_reverse_end:
	ret

; Fills some memory with zeros
; RDI: in addr
; RSI: in len
memzero:
	xor rdx, rdx
memzero_loop:
	cmp rdx, rsi
	jz memzero_end
	mov byte [rdi + rdx], 0
	inc rdx
	jmp memzero_loop
memzero_end:
	ret

; Opens a file as readonly.
; RDI: in filename c string
; RAX: out file descriptor
file_open_read:
	mov rax, 2
	xor rsi, rsi
	xor rdx, rdx
	mov rax, 2
	syscall
	cmp rax, -1
	jz file_open_read_err
	ret
file_open_read_err:
	mov rdi, file_not_found_msg
	mov rsi, file_not_found_len
	call panic

; Reads some number of bytes of a file descriptor to some buffer.
; RDI: in file descriptor
; RSI: in buffer ptr
; RDX: in count
; RAX: out number of bytes read
file_read:
	xor rax, rax
	syscall
	cmp rax, -1
	jz file_read_err
	ret
file_read_err:
	mov rdi, file_read_err_msg
	mov rsi, file_read_err_len
	call panic

; Closes a file descriptor.
; RDI: in file descriptor
file_close:
	mov rax, 3
	syscall
	cmp rax, -1
	jz file_close_err
	ret
file_close_err:
	mov rdi, file_close_err_msg
	mov rsi, file_close_err_len
	call panic

; Creates a new dynamic array of bytes, filled with zeros.
; Must be deallocated later with `bytevec_free`.
; RDI: in initial capacity, must be nonzero
; RAX: out bytevec ptr
bytevec_new:
	push rdi
	sub rsp, 8
	mov r10, rdi
	mov rax, 9
	mov rdi, 0
	lea rsi, [r10 + 16]
	mov rdx, 3
	mov r10, 34
	mov r8 , -1
	mov r9 , 0
	syscall
	cmp rax, -1
	jz bytevec_new_err
	add rsp, 8
	pop rdi
	mov [rax], 0
	mov [rax + 8], rdi
	add rax, 16
	ret
bytevec_new_err:
	mov rdi, out_of_mem_msg
	mov rsi, out_of_mem_len
	call panic

; Resizes the vector to a larger size than before.
; New bytes are filled with zeros. If the bytevec is already
; `target size` or larger, nothing happens.
; RDI: in bytevec ptr
; RSI: in target size
; RAX: out new bytevec ptr
bytevec_resize_larger:
	cmp [rdi - 16], rsi
	jge bytevec_resize_larger_already
bytevec_resize_larger_grow_loop:
	cmp [rdi - 8], rsi
	jge bytevec_resize_larger_grow_end
	push rdi
	push rsi
	call bytevec_grow
	pop rsi
	pop rdi
	mov rdi, rax
	jmp bytevec_resize_larger_grow_loop
bytevec_resize_larger_grow_end:
	push rdi
	push rsi
	sub rsi, [rdi - 16]
	add rdi, [rdi - 16]
	call memzero
	pop rsi
	pop rdi
	mov [rdi - 16], rsi
	mov rax, rdi
	ret
bytevec_resize_larger_already:
	mov rax, rdi
	ret

; Grows a bytevec to the next capacity
; RDI: in bytevec ptr
; RAX: out new bytevec ptr
bytevec_grow:
	push rdi
	sub rsp, 8
	mov rdi, [rdi - 8]
	shl rdi, 1
	call bytevec_new
	add rsp, 8
	pop rdi
	push rax
	push rdi
	mov rsi, rdi
	mov rdx, [rdi - 16]
	mov rdi, rax
	call memcpy
	pop rdi
	pop rax
	mov rdx, [rdi - 16]
	mov [rax - 16], rdx
	push rax
	push rdi
	call bytevec_free
	pop rdi
	pop rax
	ret

; Frees a bytevec
; RDI: in bytevec ptr
bytevec_free:
	sub rdi, 16
	mov rax, 11
	mov rsi, [rdi + 8]
	syscall
	cmp rax, -1
	je bytevec_free_err
	ret
bytevec_free_err:
	mov rdi, bytevec_free_err_msg
	mov rdi, bytevec_free_err_len
	call panic

; Inserts a `(u64, u64)` tuple into a
; sorted `(u64, u64)` array, such that the array
; stays sorted in descending order by the 2nd item
; of each tuple. The overflowing element will be discarded.
; RDI: in array ptr
; RSI: in array length (element count)
; RDX: in tuple item 1
; RCX: in tuple item 2
insert_sorted_descending:
	xor r8, r8
	shl rsi, 4
insert_sorted_descending_loop:
	cmp r8, rsi
	jz insert_sorted_descending_no_insert
	cmp [rdi + r8 + 8], rcx
	jl insert_sorted_descending_insert
	add r8, 16
	jmp insert_sorted_descending_loop
insert_sorted_descending_insert:
	; r8: byte offset where element should be inserted
	push rdi
	push rdx
	push rcx
	push r8
	lea rdx, [rsi - 16] ; len: rsi - 16 - r8
	sub rdx, r8
	lea rsi, [rdi + r8] ; src addr: array ptr + r8
	lea rdi, [rsi + 16] ; dst addr: src addr + 16
	call memcpy_reverse
	pop r8
	pop rcx
	pop rdx
	pop rdi
	mov [rdi + r8], rdx
	mov [rdi + r8 + 8], rcx
	ret
insert_sorted_descending_no_insert:
	ret

; Inserts a `(u64, u64)` tuple into a
; sorted `(u64, u64)` array, such that the array
; stays sorted in ascending order by the 2nd item
; of each tuple. The overflowing element will be discarded.
; RDI: in array ptr
; RSI: in array length (element count)
; RDX: in tuple item 1
; RCX: in tuple item 2
insert_sorted_ascending:
	xor r8, r8
	shl rsi, 4
insert_sorted_ascending_loop:
	cmp r8, rsi
	jz insert_sorted_ascending_no_insert
	cmp [rdi + r8 + 8], rcx
	jg insert_sorted_ascending_insert
	add r8, 16
	jmp insert_sorted_ascending_loop
insert_sorted_ascending_insert:
	; r8: byte offset where element should be inserted
	push rdi
	push rdx
	push rcx
	push r8
	lea rdx, [rsi - 16] ; len: rsi - 16 - r8
	sub rdx, r8
	lea rsi, [rdi + r8] ; src addr: array ptr + r8
	lea rdi, [rsi + 16] ; dst addr: src addr + 16
	call memcpy_reverse
	pop r8
	pop rcx
	pop rdx
	pop rdi
	mov [rdi + r8], rdx
	mov [rdi + r8 + 8], rcx
	ret
insert_sorted_ascending_no_insert:
	ret