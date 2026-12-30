/* Test of kcd_files.h (test_all.sh runs it under Wine): the settings file in every form Notepad and PowerShell save it in, a command
 * file that somebody is still writing. */
#include <windows.h>
#include <stdio.h>
#include <string.h>
#include "kcd_files.h"
static int bad;
static const WCHAR F[] = L"test_files.tmp";
static void put(const void *d, DWORD n) { DWORD w; HANDLE h = CreateFileW(F, GENERIC_WRITE, 0, NULL, CREATE_ALWAYS, 0, NULL); WriteFile(h, d, n, &w, NULL); CloseHandle(h); }
static void check(const char *name, int ok) { if (!ok) { printf("FAIL %s\n", name); bad++; } }
static int reads(const void *d, DWORD n)   /* two lines, "Mode 0" and "x" */
{
    static char b[64]; char *p, *l; put(d, n);
    return (p = text_file(F, b, sizeof b, 0)) && (l = text_line(&p)) && !strcmp(l, "Mode 0") && (l = text_line(&p)) && (*l || (l = text_line(&p))) && !strcmp(l, "x");
}
int main(void)
{
    static char b[64]; HANDLE h; WCHAR dir[MAX_PATH + 1];
    static const char be[] = "\xFE\xFF\0M\0o\0d\0e\0 \0" "0\0\r\0\n\0x";
    check("plain", reads("Mode 0\nx", 8)); check("CRLF", reads("Mode 0\r\nx", 9)); check("UTF-8 with mark", reads("\xEF\xBB\xBFMode 0\r\nx", 12));
    check("UTF-16 LE", reads(L"\xFEFFMode 0\r\nx", 20)); check("UTF-16 BE", reads(be, 20));
    put("mode 1", 6); h = CreateFileW(F, GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, NULL, OPEN_EXISTING, 0, NULL);
    check("command file still being written: left there", !text_file(F, b, sizeof b, 1) && GetFileAttributesW(F) != INVALID_FILE_ATTRIBUTES); CloseHandle(h);
    check("then read once and deleted", text_file(F, b, sizeof b, 1) && !strcmp(b, "mode 1") && GetFileAttributesW(F) == INVALID_FILE_ATTRIBUTES);
    put("", 0); check("empty command file: wait for its text", !text_file(F, b, sizeof b, 1) && GetFileAttributesW(F) != INVALID_FILE_ATTRIBUTES);
    put("mode 1", 6); SetFileAttributesW(F, FILE_ATTRIBUTE_READONLY); check("read-only command file is deleted too", text_file(F, b, sizeof b, 1) && GetFileAttributesW(F) == INVALID_FILE_ATTRIBUTES);
    check("no file", !text_file(F, b, sizeof b, 0));
    plugin_dir(NULL, dir); check("own folder", dir[0] && (dir[wcslen(dir) - 1] == L'\\'));
    printf("%s   settings files\n", bad ? "FAIL" : "ok");
    return bad;
}
