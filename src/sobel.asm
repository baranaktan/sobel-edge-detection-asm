.386
.model flat, C
.stack 4096
.code

; void __cdecl sobel_asm(int n, const short* input, short* output)
; Stack parameters: [ebp+8]=n, [ebp+12]=input, [ebp+16]=output
;
; Yerel degiskenler (local variables):
;   [ebp-4]  = row   (satir sayaci)
;   [ebp-8]  = col   (sutun sayaci)
;   [ebp-12] = idx   (row*n + col)
;   [ebp-16] = |Gx|  (gecici)
;
; Yazmaclar (registers):
;   ESI = input dizisinin adresi
;   EDI = output dizisinin adresi
;   EDX = 2*n  (bir satirin bayt uzunlugu, short = 2 bayt)
;   EBX = 3x3 komsulugun sol ust pikselinin adresi
;   EAX = toplam (Gx / Gy), ECX = gecici deger
;
; 3x3 komsuluk ve adresleri (EBX = sol ust):
;   a=[ebx]        b=[ebx+2]          c=[ebx+4]
;   d=[ebx+edx]    (merkez)           f=[ebx+edx+4]
;   g=[ebx+edx*2]  h=[ebx+edx*2+2]    i=[ebx+edx*2+4]
;
;   Gx = (c + 2f + i) - (a + 2d + g)
;   Gy = (g + 2h + i) - (a + 2b + c)

sobel_asm PROC
    push ebp
    mov  ebp, esp
    sub  esp, 16                    ; 4 yerel degisken icin yer aciyoruz
    push ebx                        ; EBX, ESI, EDI korunmali
    push esi
    push edi

    mov  esi, [ebp+12]              ; ESI = input
    mov  edi, [ebp+16]              ; EDI = output
    mov  edx, [ebp+8]
    shl  edx, 1                     ; EDX = 2*n (satir uzunlugu, bayt)

    mov  dword ptr [ebp-4], 0       ; row = 0
row_loop:
    mov  eax, [ebp-4]
    cmp  eax, [ebp+8]               ; row < n ?
    jge  done

    mov  dword ptr [ebp-8], 0       ; col = 0
col_loop:
    mov  eax, [ebp-8]
    cmp  eax, [ebp+8]               ; col < n ?
    jge  next_row

    ; idx = row*n + col
    mov  eax, [ebp-4]
    imul eax, [ebp+8]
    add  eax, [ebp-8]
    mov  [ebp-12], eax              ; idx sakliyoruz

    ; Sinir pikseli mi? (row==0, row==n-1, col==0, col==n-1)
    mov  ecx, [ebp+8]
    dec  ecx                        ; ECX = n-1
    cmp  dword ptr [ebp-4], 0
    je   copy_pixel
    cmp  [ebp-4], ecx
    je   copy_pixel
    cmp  dword ptr [ebp-8], 0
    je   copy_pixel
    cmp  [ebp-8], ecx
    je   copy_pixel

    ; Ic piksel: EBX = &input[idx - n - 1] (sol ust komsu)
    lea  ebx, [esi+eax*2]           ; merkez pikselin adresi
    sub  ebx, edx                   ; bir satir yukari
    sub  ebx, 2                     ; bir sutun sola

    ; Gx = (c + 2f + i) - (a + 2d + g)
    movsx eax, word ptr [ebx+4]         ; +c
    movsx ecx, word ptr [ebx]           ; -a
    sub  eax, ecx
    movsx ecx, word ptr [ebx+edx+4]     ; +2f
    shl  ecx, 1
    add  eax, ecx
    movsx ecx, word ptr [ebx+edx]       ; -2d
    shl  ecx, 1
    sub  eax, ecx
    movsx ecx, word ptr [ebx+edx*2+4]   ; +i
    add  eax, ecx
    movsx ecx, word ptr [ebx+edx*2]     ; -g
    sub  eax, ecx

    ; |Gx|
    cmp  eax, 0
    jge  gx_positive
    neg  eax
gx_positive:
    mov  [ebp-16], eax              ; |Gx| sakliyoruz

    ; Gy = (g + 2h + i) - (a + 2b + c)
    movsx eax, word ptr [ebx+edx*2]     ; +g
    movsx ecx, word ptr [ebx+edx*2+2]   ; +2h
    shl  ecx, 1
    add  eax, ecx
    movsx ecx, word ptr [ebx+edx*2+4]   ; +i
    add  eax, ecx
    movsx ecx, word ptr [ebx]           ; -a
    sub  eax, ecx
    movsx ecx, word ptr [ebx+2]         ; -2b
    shl  ecx, 1
    sub  eax, ecx
    movsx ecx, word ptr [ebx+4]         ; -c
    sub  eax, ecx

    ; |Gy|
    cmp  eax, 0
    jge  gy_positive
    neg  eax
gy_positive:

    ; sonuc = min(255, |Gx| + |Gy|)
    add  eax, [ebp-16]
    cmp  eax, 255
    jle  store_result
    mov  eax, 255
store_result:
    mov  ecx, [ebp-12]              ; ECX = idx
    mov  word ptr [edi+ecx*2], ax   ; output[idx] = sonuc
    jmp  next_col

copy_pixel:
    ; output[idx] = input[idx]   (EAX = idx)
    mov  cx, word ptr [esi+eax*2]
    mov  word ptr [edi+eax*2], cx

next_col:
    inc  dword ptr [ebp-8]          ; col++
    jmp  col_loop

next_row:
    inc  dword ptr [ebp-4]          ; row++
    jmp  row_loop

done:
    pop  edi
    pop  esi
    pop  ebx
    mov  esp, ebp
    pop  ebp
    ret
sobel_asm ENDP
END
