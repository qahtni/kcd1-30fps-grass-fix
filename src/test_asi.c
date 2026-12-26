/* Wine/Windows test: plugins against a real WHGame.dll image (a copy from test_variants.py: loaded, but nothing in it runs).
 * usage: test_asi.exe wh-first|asi-first WHGAME_DLL grass|water|both|none PLUGIN [PLUGIN...]
 * Loads the plugins in the given order and checks that exactly the wanted hooks are in, each of them once: only the 10 bytes
 * of the grass hook and the 7 of the ripple hook changed, the new grass code is the proven one, the ripple hook leads into a
 * plugin (its name is printed), no page is left writable. test_all.sh runs all cases. */
#include <windows.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "sig.h"
#include "water/sig.h"
#define WHOOK_LEN 7

static BYTE *text_of(BYTE *base, SIZE_T *size, DWORD *raw)
{
    IMAGE_NT_HEADERS64 *nt = (IMAGE_NT_HEADERS64 *)(base + ((IMAGE_DOS_HEADER *)base)->e_lfanew);
    IMAGE_SECTION_HEADER *s = IMAGE_FIRST_SECTION(nt);
    for (int i = 0; i < nt->FileHeader.NumberOfSections; i++, s++)
        if (s->Characteristics & IMAGE_SCN_MEM_EXECUTE) { *size = s->Misc.VirtualSize; *raw = s->PointerToRawData; return base + s->VirtualAddress; }
    return NULL;
}
static int fail;
static void bad(const char *s) { printf("FAIL: %s\n", s); fail = 1; }
static void page_ok(const BYTE *p, int new_code)
{
    MEMORY_BASIC_INFORMATION m; VirtualQuery(p, &m, sizeof m);
    if (new_code ? m.Protect != PAGE_EXECUTE_READ : (m.Protect & (PAGE_EXECUTE_READWRITE | PAGE_READWRITE)) != 0) { printf("page %p protect 0x%lx\n", p, m.Protect); bad("page protection"); }
}

int main(int argc, char **argv)
{
    if (argc < 5) { puts("usage: test_asi wh-first|asi-first WHGAME grass|water|both|none PLUGIN..."); return 2; }
    int wh_first = !strcmp(argv[1], "wh-first"), want_g = !strcmp(argv[3], "grass") || !strcmp(argv[3], "both"), want_w = !strcmp(argv[3], "water") || !strcmp(argv[3], "both");
    BYTE *base, *text, *ref, *gh = NULL, *wh = NULL; SIZE_T tsize = 0, i, ing = 0, inw = 0, outside = 0; DWORD raw = 0; int k;

    if (!wh_first) for (k = 4; k < argc; k++) if (!LoadLibraryA(argv[k])) { printf("FAIL: %s: load error %lu\n", argv[k], GetLastError()); return 1; }
    base = (BYTE *)LoadLibraryA(argv[2]);
    if (!base) { printf("FAIL: cannot map WHGame.dll, error %lu\n", GetLastError()); return 1; }
    text = text_of(base, &tsize, &raw);
    ref = malloc(tsize);
    { FILE *f = fopen(argv[2], "rb"); fseek(f, raw, SEEK_SET); if (fread(ref, 1, tsize, f) != tsize) { puts("FAIL: short read"); return 1; } fclose(f); }
    if (wh_first) for (k = 4; k < argc; k++) if (!LoadLibraryA(argv[k])) { printf("FAIL: %s: load error %lu\n", argv[k], GetLastError()); return 1; }
    for (i = 0; i + 2048 <= tsize; i++) {      /* both places in the file's own bytes */
        SIZE_T j;
        if (!gh && ref[i] == SIG_PRE[0] && ref[i + 1] == SIG_PRE[1] && ref[i + 2] == SIG_PRE[2]) {
            for (j = 0; j < SIG_PRE_LEN && (!SIG_PRE_MASK[j] || ref[i + j] == SIG_PRE[j]); j++) ;
            if (j == SIG_PRE_LEN) gh = text + i + SIG_PRE_LEN;
        }
        if (!wh && ref[i] == SIG_RENDER[0] && ref[i + 1] == SIG_RENDER[1]) {
            for (j = 0; j < 64 && (SIG_RENDER[j] < 0 || ref[i + j] == SIG_RENDER[j]); j++) ;
            if (j == 64) wh = text + i;
        }
    }
    for (k = 0; k < 100 && want_w && wh && wh[0] != 0xE9; k++) Sleep(100);      /* the ripple hook comes from a thread */
    Sleep(1500);                                                                /* time for a second plugin to do something wrong */
    for (i = 0; i < tsize; i++) if (text[i] != ref[i]) {
        if (gh && text + i >= gh && text + i < gh + HOOK_LEN) ing++;
        else if (wh && text + i >= wh && text + i < wh + WHOOK_LEN) inw++;
        else outside++;
    }
    printf("%s base=%p grass hook +0x%llx: %llu bytes, ripple hook +0x%llx: %llu bytes, elsewhere %llu\n", argv[1], base, (unsigned long long)(gh ? gh - base : 0),
           (unsigned long long)ing, (unsigned long long)(wh ? wh - base : 0), (unsigned long long)inw, (unsigned long long)outside);
    if (outside) bad("bytes changed elsewhere");
    if (!want_g && ing) bad("grass hook changed but should be untouched");
    if (!want_w && inw) bad("ripple hook changed but should be untouched");
    if (want_g) {
        INT32 rel, back; BYTE *code;
        if (!gh || gh[0] != 0xE9 || memcmp(gh + 5, "\x0f\x1f\x44\x00\x00", 5)) bad("grass hook is not jmp+nop");
        else {
            memcpy(&rel, gh + 1, 4); code = gh + 5 + rel; memcpy(&back, code + CAVE_TAIL_OFF + 1, 4);
            if (memcmp(code, gh - SIG_PRE_LEN, 7)) bad("new grass code: root index is not read as the game does");
            if (memcmp(code + 7, CAVE + 7, CAVE_TAIL_OFF - 7) || memcmp(code + CAVE_TAIL_OFF + 5, CAVE + CAVE_TAIL_OFF + 5, CAVE_LEN - CAVE_TAIL_OFF - 5)) bad("new grass code differs from the proven bytes");
            if (code[CAVE_TAIL_OFF] != 0xE9 || code + CAVE_TAIL_OFF + 5 + back != gh + HOOK_LEN) bad("grass return jump wrong");
            page_ok(code, 1); page_ok(gh, 0);
        }
    }
    if (want_w) {
        INT32 rel; BYTE *stub, *fn; HMODULE m = NULL; char name[MAX_PATH] = "?";
        if (!wh || wh[0] != 0xE9 || wh[5] != 0x90 || wh[6] != 0x90) bad("ripple hook is not jmp+nops");
        else {
            memcpy(&rel, wh + 1, 4); stub = wh + 5 + rel; memcpy(&fn, stub + 6, 8);
            if (stub[0] != 0xFF || stub[1] != 0x25 || !GetModuleHandleExA(GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS | GET_MODULE_HANDLE_EX_FLAG_UNCHANGED_REFCOUNT, (LPCSTR)fn, &m)) bad("ripple hook does not lead into a plugin");
            if (m) GetModuleFileNameA(m, name, MAX_PATH);
            memcpy(&rel, stub - 32 + 8, 4);
            if (memcmp(stub - 32, ref + (wh - text), WHOOK_LEN) || stub[-25] != 0xE9 || stub - 32 + 12 + rel != wh + WHOOK_LEN) bad("ripple trampoline wrong");
            printf("ripples done by %s\n", strrchr(name, '\\') ? strrchr(name, '\\') + 1 : name);
            page_ok(stub, 1); page_ok(wh, 0);
        }
    }
    puts(fail ? "RESULT: FAIL" : "RESULT: PASS");
    return fail;
}
