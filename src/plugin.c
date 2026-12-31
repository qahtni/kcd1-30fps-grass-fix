/* KCDGrassWater - ASI plugin for Kingdom Come: Deliverance (KCD1): the 30 FPS Grass & Water Fix.
 *
 *   grass.h             grass moves every frame instead of in 35 ms steps
 *   water/kcd_water.c   water ripples move every frame instead of in 25 ms steps
 * These two are what the mod adds to the game. This file only starts them: names, settings files, who does what first. The work
 * every KCD1 mod has to do (log, files, memory, code search, jumps, load notification) is in the kcd_*.h headers, which all my KCD1
 * mods share. Up to 1.1.0 the two fixes were two plugins, KCDGrassFix.asi and KCDWater.asi.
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

#define TITLE "30 FPS Grass & Water Fix 1.2.3 (KCDGrassWater)"

#include "kcd_rt.h"
#include "kcd_same.h"
#include "kcd_files.h"

/* ---- log, one file for both fixes ---- */
static WCHAR g_dir[MAX_PATH + 8], g_log_path[MAX_PATH + 32], g_cmd_path[MAX_PATH + 32], g_ini_path[MAX_PATH + 32], g_ini_old[MAX_PATH + 32];
static int g_log_open; static char g_line[1000]; static DWORD g_len; static CRITICAL_SECTION g_cs;
#include "kcd_log.h"
#include "kcd_log_file.h"
#define LOG(...) do { EnterCriticalSection(&g_cs); __VA_ARGS__; log_end(); LeaveCriticalSection(&g_cs); } while (0)
static void paths_init(HINSTANCE self)
{
    plugin_dir(self, g_dir);
    wcpy(g_log_path, g_dir, L"KCDGrassWater.log"); wcpy(g_cmd_path, g_dir, L"KCDGrassWater.cmd"); wcpy(g_ini_path, g_dir, L"KCDGrassWater.ini");
    wcpy(g_ini_old, g_dir, L"KCDWater.ini");   /* the 1.1.0 water plugin's settings: still read when there is no new file */
}
#include "kcd_readable.h"
#include "kcd_near.h"
#include "kcd_dllnote.h"

#define GRASS_OTHER "Native DLSS Support, the old KCDGrassFix.asi"
#include "grass.h"

/* ---- water: water/kcd_water.c does the work, from this thread; settings and commands come from two small files ---- */
void water_log(const char *line) { LOG(log_s("water: "); log_s(line)); }
int water_readable(const void *q, SIZE_T n) { return readable(q, n); }
static int run_file(const WCHAR *path, int del)
{
    static char buf[8192]; char *p = text_file(path, buf, sizeof buf, del), *line;
    if (!p) return 0;
    while ((line = text_line(&p))) water_command(line);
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

/* ---- WHGame.dll loaded after the plugin ---- */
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
        HMODULE pin, wh; HANDLE th; int note;
        DisableThreadLibraryCalls(self);
        GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_PIN | GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS, (LPCWSTR)(void *)on_dll, &pin);
        InitializeCriticalSection(&g_cs); paths_init(self);
        LOG(log_s(TITLE));
        /* grass: patched while WHGame.dll is being loaded, before any game code runs */
        note = dll_notify(on_dll);
        wh = GetModuleHandleW(L"WHGame.dll");
        if (wh) grass_patch((BYTE *)wh);
        else if (note) LOG(log_s("WHGame.dll not loaded yet: waiting for it"));
        else LOG(log_s("grass: WHGame.dll not loaded and no load notification available: grass unchanged"));
        /* water: hooked by its own thread, which also reads the settings and the command file */
        if (!water_claim()) water_log("another plugin (Native DLSS Support, or a second copy of this one) does the ripples already: nothing to do (to turn them off: SmoothRipples = 0 in KCDDLSS.ini, with its version 2.0.5 and older also mode 0 in KCDGrassWater.ini)");
        else { th = CreateThread(NULL, 0, water_worker, NULL, 0, NULL); if (th) CloseHandle(th); }
    }
    return TRUE;
}
