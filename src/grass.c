/* The grass fix, included by plugin.c.
 *
 * The game simulates grass in fixed 35 ms steps and holds the pose in between, so grass moves at
 * about 28.6 updates per second at any frame rate. This adds a small piece of code after the
 * simulation that shifts each grass point back along its speed by the time still missing to the next
 * step. The drawn pose then moves every frame; the simulation itself is unchanged.
 */
#include "sig.h"

static BYTE *g_grass_base;

static void grass_patch(BYTE *base)
{
    IMAGE_DOS_HEADER *dos = (IMAGE_DOS_HEADER *)base;
    IMAGE_NT_HEADERS64 *nt;
    IMAGE_SECTION_HEADER *sec;
    BYTE *hit = NULL, *hook, *code, jmp[HOOK_LEN];
    DWORD i, old, tmp; int hits = 0; INT64 rel;

    if (!base || base == g_grass_base) return;
    LOG(log_s("WHGame.dll at "); log_x((ULONG_PTR)base));
    if (dos->e_magic != IMAGE_DOS_SIGNATURE) { LOG(log_s("grass: not a PE image: grass unchanged")); return; }
    nt = (IMAGE_NT_HEADERS64 *)(base + dos->e_lfanew);
    if (nt->Signature != IMAGE_NT_SIGNATURE || nt->OptionalHeader.Magic != IMAGE_NT_OPTIONAL_HDR64_MAGIC) {
        LOG(log_s("grass: not a 64-bit PE image: grass unchanged")); return;
    }
    sec = IMAGE_FIRST_SECTION(nt);
    for (i = 0; i < nt->FileHeader.NumberOfSections; i++, sec++) {
        BYTE *s = base + sec->VirtualAddress, *p, *end; SIZE_T n = sec->Misc.VirtualSize;
        if (!(sec->Characteristics & IMAGE_SCN_MEM_EXECUTE)) continue;
        if (n < SIG_PRE_LEN + HOOK_LEN + SIG_POST_LEN || !readable(s, n)) continue;
        end = s + n - (SIG_PRE_LEN + HOOK_LEN + SIG_POST_LEN);
        for (p = s; p <= end; p++) {
            SIZE_T k;
            if (p[0] != SIG_PRE[0] || p[1] != SIG_PRE[1] || p[2] != SIG_PRE[2]) continue;
            for (k = 3; k < SIG_PRE_LEN; k++) if (SIG_PRE_MASK[k] && p[k] != SIG_PRE[k]) break;
            if (k == SIG_PRE_LEN) { if (!hits) hit = p; hits++; }
        }
    }
    if (hits != 1) {
        LOG(log_s("grass: code found "); log_u((ULONGLONG)hits); log_s(" times (need exactly 1): unsupported game version, grass unchanged")); return;
    }
    hook = hit + SIG_PRE_LEN;
    if (!same(hook + HOOK_LEN, SIG_POST, SIG_POST_LEN)) {
        LOG(log_s("grass: code after the grass loop differs: unsupported game version, grass unchanged")); return;
    }
    if (!same(hook, HOOK_ORIG, HOOK_LEN)) {
        if (hook[0] == 0xE9 && hook[5] == 0x0F && hook[6] == 0x1F && hook[7] == 0x44 && hook[8] == 0 && hook[9] == 0)
            LOG(log_s("grass: already fixed (by Native DLSS Support, the old KCDGrassFix.asi or a patched WHGame.dll): nothing to do"));
        else
            LOG(log_s("grass: loop already changed by something else: grass unchanged"));
        return;
    }
    code = alloc_near(hook);
    if (!code) { LOG(log_s("grass: no free memory near WHGame.dll: grass unchanged")); return; }
    memcpy(code, CAVE, CAVE_LEN);
    memcpy(code, hit, 7);   /* mov rax,[rbp+root index]: the same instruction as at the start of the pattern, with this build's stack slot */
    rel = (INT64)(ULONG_PTR)(hook + HOOK_LEN) - (INT64)(ULONG_PTR)(code + CAVE_TAIL_OFF + 5);
    if (rel > 0x7fffffffLL || rel < -0x7fffffffLL - 1) { VirtualFree(code, 0, MEM_RELEASE); LOG(log_s("grass: new code out of jump range: grass unchanged")); return; }
    put32(code + CAVE_TAIL_OFF + 1, rel);
    if (!VirtualProtect(code, 0x1000, PAGE_EXECUTE_READ, &old)) { VirtualFree(code, 0, MEM_RELEASE); LOG(log_s("grass: cannot make the new code executable: grass unchanged")); return; }
    FlushInstructionCache(GetCurrentProcess(), code, CAVE_LEN);

    rel = (INT64)(ULONG_PTR)code - (INT64)(ULONG_PTR)(hook + 5);
    jmp[0] = 0xE9; put32(jmp + 1, rel);
    jmp[5] = 0x0F; jmp[6] = 0x1F; jmp[7] = 0x44; jmp[8] = 0x00; jmp[9] = 0x00;       /* 5-byte nop */
    if (!VirtualProtect(hook, HOOK_LEN, PAGE_EXECUTE_READWRITE, &old)) {
        VirtualFree(code, 0, MEM_RELEASE); LOG(log_s("grass: cannot write to WHGame.dll's code: grass unchanged")); return;
    }
    memcpy(hook, jmp, HOOK_LEN);
    VirtualProtect(hook, HOOK_LEN, old, &tmp);
    FlushInstructionCache(GetCurrentProcess(), hook, HOOK_LEN);
    g_grass_base = base;
    LOG(log_s("grass fix applied: hook at WHGame.dll+"); log_x((ULONG_PTR)(hook - base)); log_s(", new code at "); log_x((ULONG_PTR)code));
}
