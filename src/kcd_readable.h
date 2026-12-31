#ifndef KCD_READABLE_H
#define KCD_READABLE_H
/* Memory that VirtualQuery calls free: nothing on Windows and Linux. In CrossOver on a Mac also the objects of D3DMetal, which
 * belong to macOS: ReadProcessMemory can read those, and on really free memory it fails without a fault. One byte of every page. */
static int readable_outside(const BYTE *p, const BYTE *end)
{
    BYTE b; SIZE_T got;
    for (; p < end; p = (const BYTE *)(((ULONG_PTR)p | 4095) + 1)) if (!ReadProcessMemory(GetCurrentProcess(), p, &b, 1, &got) || got != 1) return 0;
    return 1;
}
/* 1 = all n bytes at q may be read, across region borders. (DLSS has its own version, with a cache.) */
static int readable(const void *q, SIZE_T n)
{
    MEMORY_BASIC_INFORMATION mbi; const BYTE *p = q, *end = p + n;
    if (!p) return 0;
    while (p < end) {
        if (!VirtualQuery(p, &mbi, sizeof mbi)) return 0;
        const BYTE *next = (const BYTE *)mbi.BaseAddress + mbi.RegionSize;
        if (mbi.State == MEM_FREE) { if (!readable_outside(p, next < end ? next : end)) return 0; }   /* only the free part: a read would use up a guard page behind it */
        else if (mbi.State != MEM_COMMIT || (mbi.Protect & (PAGE_NOACCESS | PAGE_GUARD))) return 0;
        p = next;
    }
    return 1;
}
#endif
