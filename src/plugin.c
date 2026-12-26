/* KCDGrassWater - ASI plugin for Kingdom Come: Deliverance (KCD1): the 30 FPS Grass & Water Fix.
 *
 *   grass.c             grass moves every frame instead of in 35 ms steps
 *   water/kcd_water.c   water ripples move every frame instead of in 25 ms steps
 * This file holds what both share (log, memory helpers) and the start of the plugin. Up to 1.1.0 the two fixes were two
 * plugins, KCDGrassFix.asi and KCDWater.asi.
 *
 * Rules this plugin follows:
 *  - no game file is changed, only WHGame.dll's code in memory;
 *  - every place is found by its bytes, not by a fixed address; anything unexpected = that fix does nothing, the other one still works;
 *  - nothing is patched twice: Native DLSS Support (KCDDLSS.asi) has the same grass fix built in, and the two old plugins may still
 *    lie in the folder. Who comes first does the job, the others leave it alone;
 *  - no C runtime, only kernel32 (and one optional ntdll call), so no extra DLLs are needed;
 *  - one small log file next to the plugin, KCDGrassWater.log, says what happened.
 */
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include "water/water.h"

#define TITLE "30 FPS Grass & Water Fix 1.2.1 (KCDGrassWater)"

/* ---- tiny runtime (built without the C runtime) ---- */
void *memcpy(void *d, const void *s, size_t n) { BYTE *a = d; const BYTE *b = s; while (n--) *a++ = *b++; return d; }
void *memset(void *d, int c, size_t n) { BYTE *a = d; while (n--) *a++ = (BYTE)c; return d; }
static int same(const void *a, const void *b, SIZE_T n) { const BYTE *x = a, *y = b; while (n--) if (*x++ != *y++) return 0; return 1; }
/* ---- log, one file for both fixes ---- */
static WCHAR g_dir[MAX_PATH + 8], g_log_path[MAX_PATH + 32], g_cmd_path[MAX_PATH + 32], g_ini_path[MAX_PATH + 32], g_ini_old[MAX_PATH + 32];
static int g_log_open; static char g_line[1000]; static DWORD g_len; static CRITICAL_SECTION g_cs;
static void log_s(const char *s) { while (*s && g_len < sizeof g_line - 2) g_line[g_len++] = *s++; }
static void log_u(ULONGLONG v) { char t[24]; int i = 0; do { t[i++] = (char)('0' + v % 10); v /= 10; } while (v); while (i && g_len < sizeof g_line - 2) g_line[g_len++] = t[--i]; }
static void log_x(ULONG_PTR v) { char t[16]; int i = 0; do { t[i++] = "0123456789abcdef"[v & 15]; v >>= 4; } while (v); log_s("0x"); while (i && g_len < sizeof g_line - 2) g_line[g_len++] = t[--i]; }
static void log_end(void)
{
    HANDLE h; DWORD w;
    g_line[g_len++] = '\r'; g_line[g_len++] = '\n';
    h = CreateFileW(g_log_path, GENERIC_WRITE, FILE_SHARE_READ, NULL, g_log_open ? OPEN_ALWAYS : CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
    if (h != INVALID_HANDLE_VALUE) { g_log_open = 1; SetFilePointer(h, 0, NULL, FILE_END); WriteFile(h, g_line, g_len, &w, NULL); CloseHandle(h); }
    g_len = 0;
}
#define LOG(...) do { EnterCriticalSection(&g_cs); __VA_ARGS__; log_end(); LeaveCriticalSection(&g_cs); } while (0)
static void wcpy(WCHAR *d, const WCHAR *a, const WCHAR *b) { while (*a) *d++ = *a++; while (*b) *d++ = *b++; *d = 0; }
static void paths_init(HINSTANCE self)
{
    DWORD n = GetModuleFileNameW(self, g_dir, MAX_PATH);
    while (n && g_dir[n - 1] != L'\\' && g_dir[n - 1] != L'/') n--;
    g_dir[n] = 0;
    wcpy(g_log_path, g_dir, L"KCDGrassWater.log"); wcpy(g_cmd_path, g_dir, L"KCDGrassWater.cmd"); wcpy(g_ini_path, g_dir, L"KCDGrassWater.ini");
    wcpy(g_ini_old, g_dir, L"KCDWater.ini");   /* the 1.1.0 water plugin's settings: still read when there is no new file */
}
static int readable(const void *q, SIZE_T n)
{
    MEMORY_BASIC_INFORMATION mbi; const BYTE *p = q, *end = p + n;
    if (!p) return 0;
    while (p < end) {
        if (!VirtualQuery(p, &mbi, sizeof mbi)) return 0;
        if (mbi.State != MEM_COMMIT || (mbi.Protect & (PAGE_NOACCESS | PAGE_GUARD))) return 0;
        p = (const BYTE *)mbi.BaseAddress + mbi.RegionSize;
    }
    return 1;
}
/* one free page within reach of a 32-bit jump from 'target' */
static BYTE *alloc_near(const BYTE *target)
{
    SYSTEM_INFO si; MEMORY_BASIC_INFORMATION mbi;
    ULONG_PTR gran, lo, hi, t = (ULONG_PTR)target, p; BYTE *r; int guard;
    GetSystemInfo(&si);
    gran = si.dwAllocationGranularity;
    lo = t > 0x7ff00000u ? t - 0x7ff00000u : 0;
    hi = t + 0x7ff00000u;
    if (lo < (ULONG_PTR)si.lpMinimumApplicationAddress) lo = (ULONG_PTR)si.lpMinimumApplicationAddress;
    if (hi > (ULONG_PTR)si.lpMaximumApplicationAddress || hi < t) hi = (ULONG_PTR)si.lpMaximumApplicationAddress;
    for (p = t & ~(gran - 1), guard = 0; p > lo && guard < 200000; guard++) {          /* below */
        if (!VirtualQuery((void *)p, &mbi, sizeof mbi)) break;
        if (mbi.State == MEM_FREE) {
            r = VirtualAlloc((void *)p, 0x1000, MEM_RESERVE | MEM_COMMIT, PAGE_READWRITE);
            if (r) return r;
            p -= gran;
        } else {
            ULONG_PTR ab = (ULONG_PTR)mbi.AllocationBase;
            p = (ab && ab < p ? ab : p) - gran;
            p &= ~(gran - 1);
        }
    }
    for (p = (t + gran) & ~(gran - 1), guard = 0; p < hi && guard < 200000; guard++) {  /* above */
        if (!VirtualQuery((void *)p, &mbi, sizeof mbi)) break;
        if (mbi.State == MEM_FREE) {
            r = VirtualAlloc((void *)p, 0x1000, MEM_RESERVE | MEM_COMMIT, PAGE_READWRITE);
            if (r) return r;
            p += gran;
        } else {
            p = ((ULONG_PTR)mbi.BaseAddress + mbi.RegionSize + gran - 1) & ~(gran - 1);
        }
    }
    return NULL;
}

static void put32(BYTE *p, INT64 v) { p[0] = (BYTE)v; p[1] = (BYTE)(v >> 8); p[2] = (BYTE)(v >> 16); p[3] = (BYTE)(v >> 24); }

#include "grass.c"

/* ---- water: water/kcd_water.c does the work, from this thread; settings and commands come from two small files ---- */
void water_log(const char *line) { LOG(log_s("water: "); log_s(line)); }
int water_readable(const void *q, SIZE_T n) { return readable(q, n); }
static int run_file(const WCHAR *path, int del)
{
    static char buf[2048]; DWORD n = 0; char *p, *e; HANDLE h = CreateFileW(path, GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, NULL, OPEN_EXISTING, 0, NULL);
    if (h == INVALID_HANDLE_VALUE) return 0;
    ReadFile(h, buf, sizeof buf - 1, &n, NULL); CloseHandle(h); buf[n] = 0;
    if (del) DeleteFileW(path);
    for (p = buf; *p; p = e) { e = p; while (*e && *e != '\n' && *e != '\r') e++; if (*e) *e++ = 0; water_command(p); }
    return 1;
}
static DWORD WINAPI water_worker(LPVOID arg)
{
    BYTE *wh = NULL; int i;
    (void)arg;
    for (i = 0; i < 600 && !(wh = (BYTE *)GetModuleHandleW(L"WHGame.dll")); i++) Sleep(100);
    if (!wh) { water_log("WHGame.dll not loaded after 60 s: ripples unchanged"); return 0; }
    if (!water_start(wh)) return 0;
    water_log("a line 'mode 0' in KCDGrassWater.ini keeps the game's own ripples");
    if (!run_file(g_ini_path, 0)) run_file(g_ini_old, 0);
    for (;;) { Sleep(200); run_file(g_cmd_path, 1); }
}

/* ---- wait for WHGame.dll when the plugin is loaded before it ---- */
typedef struct { USHORT Length, MaximumLength; PWSTR Buffer; } USTR;
typedef struct { ULONG Flags; const USTR *FullDllName; const USTR *BaseDllName; PVOID DllBase; ULONG SizeOfImage; } DLL_NOTE;
typedef VOID (CALLBACK *DLL_NOTE_FN)(ULONG reason, const DLL_NOTE *data, PVOID ctx);
typedef LONG (NTAPI *REGISTER_FN)(ULONG flags, DLL_NOTE_FN fn, PVOID ctx, PVOID *cookie);

static int is_whgame(const USTR *n)
{
    static const WCHAR want[] = L"whgame.dll"; USHORT i, len;
    if (!n || !n->Buffer) return 0;
    len = n->Length / sizeof(WCHAR);
    if (len != 10) return 0;
    for (i = 0; i < len; i++) {
        WCHAR c = n->Buffer[i];
        if (c >= L'A' && c <= L'Z') c = (WCHAR)(c + 32);
        if (c != want[i]) return 0;
    }
    return 1;
}

static VOID CALLBACK on_dll(ULONG reason, const DLL_NOTE *d, PVOID ctx)
{
    (void)ctx;
    if (!d || !is_whgame(d->BaseDllName)) return;
    if (reason == 1) grass_patch((BYTE *)d->DllBase);                 /* loaded */
    else if (reason == 2 && (BYTE *)d->DllBase == g_grass_base) g_grass_base = NULL;   /* unloaded */
}

BOOL WINAPI DllMain(HINSTANCE self, DWORD reason, LPVOID reserved)
{
    (void)reserved;
    if (reason == DLL_PROCESS_ATTACH) {
        HMODULE pin, wh, ntdll; REGISTER_FN reg; PVOID cookie = NULL; HANDLE th;
        DisableThreadLibraryCalls(self);
        GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_PIN | GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS, (LPCWSTR)(void *)on_dll, &pin);
        InitializeCriticalSection(&g_cs); paths_init(self);
        LOG(log_s(TITLE));
        /* grass: patched while WHGame.dll is being loaded, before any game code runs */
        ntdll = GetModuleHandleW(L"ntdll.dll");
        reg = ntdll ? (REGISTER_FN)(void *)GetProcAddress(ntdll, "LdrRegisterDllNotification") : NULL;
        if (!reg || reg(0, on_dll, NULL, &cookie) != 0) reg = NULL;
        wh = GetModuleHandleW(L"WHGame.dll");
        if (wh) grass_patch((BYTE *)wh);
        else if (reg) LOG(log_s("WHGame.dll not loaded yet: waiting for it"));
        else LOG(log_s("grass: WHGame.dll not loaded and no load notification available: grass unchanged"));
        /* water: hooked by its own thread, which also reads the settings and the command file */
        if (!water_claim()) water_log("Native DLSS Support does the ripples already: nothing to do");
        else { th = CreateThread(NULL, 0, water_worker, NULL, 0, NULL); if (th) CloseHandle(th); }
    }
    return TRUE;
}
