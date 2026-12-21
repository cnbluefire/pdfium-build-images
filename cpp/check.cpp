#include <windows.h>
#include <cstdio>

int main() {
    static_assert(sizeof(void*) == 8, "Expected x64");
    if (!FindResource(nullptr, MAKEINTRESOURCE(1), RT_RCDATA)) {
        return 2;
    }
    HDC context = CreateCompatibleDC(nullptr);
    if (!context || !DeleteDC(context)) {
        return 1;
    }
    std::printf("GDI OK; MSVC %d\n", _MSC_FULL_VER);
    return 0;
}
