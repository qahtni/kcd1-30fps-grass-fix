#ifndef KCD_GUARD_H
#define KCD_GUARD_H
/* Write to a page of the game that an older plugin may lock again at any moment (shared bug SB-30). kernel32 only.
 *     VirtualProtect(at, n, ...);  guard_on(at, n);  the write, from at to at + n;  guard_off();
 * Plugins that put the old page protection back after their own change can do so between our VirtualProtect and our write. The write then failed with an access
 * violation and the game crashed. Between guard_on and guard_off such a write unlocks the page and runs again: the same instruction, so a change that goes in
 * with one store still does. WriteProcessMemory is no way around it: it promises no single store, and it puts the old protection back itself.
 * One thread at a time in each plugin, the others wait; not to be nested. If the guard cannot be set, the write runs as it did without it. */
static struct { volatile LONG busy; DWORD thread; ULONG_PTR from, to; int left; void *handler; } g_guard;
static LONG CALLBACK guard_fault(EXCEPTION_POINTERS *e)
{
    const EXCEPTION_RECORD *r = e->ExceptionRecord; MEMORY_BASIC_INFORMATION m; ULONG_PTR a; DWORD old;
    if (r->ExceptionCode != (DWORD)EXCEPTION_ACCESS_VIOLATION || r->NumberParameters < 2 || r->ExceptionInformation[0] != 1 || g_guard.thread != GetCurrentThreadId()) return EXCEPTION_CONTINUE_SEARCH;
    a = r->ExceptionInformation[1];
    if (a < g_guard.from || a >= g_guard.to || g_guard.left-- <= 0) return EXCEPTION_CONTINUE_SEARCH;   /* not our write, or a page that stays locked */
    if (!VirtualQuery((void *)a, &m, sizeof m) || m.State != MEM_COMMIT) return EXCEPTION_CONTINUE_SEARCH;
#ifdef KCD_GUARD_COUNT
    KCD_GUARD_COUNT();   /* for the test */
#endif
    return VirtualProtect((void *)a, 1, m.Protect & 0xf0 ? PAGE_EXECUTE_READWRITE : PAGE_READWRITE, &old) ? EXCEPTION_CONTINUE_EXECUTION : EXCEPTION_CONTINUE_SEARCH;
}
static void guard_on(const void *at, SIZE_T n)
{
    while (InterlockedCompareExchange(&g_guard.busy, 1, 0)) Sleep(1);
    g_guard.from = (ULONG_PTR)at & ~(ULONG_PTR)0xfff; g_guard.to = ((ULONG_PTR)at + n + 0xfff) & ~(ULONG_PTR)0xfff;   /* whole pages: a store may begin a few bytes before 'at' */
    g_guard.left = 10000; g_guard.thread = GetCurrentThreadId();
    g_guard.handler = AddVectoredExceptionHandler(1, guard_fault);   /* first in the list, before a crash log */
}
static void guard_off(void)
{
    if (g_guard.handler) RemoveVectoredExceptionHandler(g_guard.handler);
    g_guard.handler = NULL; g_guard.thread = 0; InterlockedExchange(&g_guard.busy, 0);
}
#endif
