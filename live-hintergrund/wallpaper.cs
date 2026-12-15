using System;
using System.Runtime.InteropServices;
using System.Text;

public static class LiveWp
{
    public delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindow(string c, string n);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern IntPtr FindWindowEx(IntPtr p, IntPtr a, string c, string n);
    [DllImport("user32.dll")] public static extern IntPtr SendMessageTimeout(IntPtr h, uint m, IntPtr w, IntPtr l, uint f, uint t, out IntPtr r);
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc p, IntPtr l);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] public static extern IntPtr SetParent(IntPtr c, IntPtr p);
    [DllImport("user32.dll")] public static extern int GetWindowLong(IntPtr h, int i);
    [DllImport("user32.dll")] public static extern int SetWindowLong(IntPtr h, int i, int v);
    [DllImport("user32.dll")] public static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint f);
    [DllImport("user32.dll")] public static extern bool SetLayeredWindowAttributes(IntPtr h, uint key, byte alpha, uint flags);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern bool SystemParametersInfo(uint a, uint p, string v, uint f);

    public static IntPtr FindByTitle(string t)
    {
        IntPtr found = IntPtr.Zero;
        EnumWindows((h, l) =>
        {
            var sb = new StringBuilder(256);
            GetWindowText(h, sb, 256);
            if (IsWindowVisible(h) && sb.ToString().StartsWith(t)) { found = h; return false; }
            return true;
        }, IntPtr.Zero);
        return found;
    }

    // Legt das Fenster hinter die Desktop-Symbole. Gibt den verwendeten Weg zurück.
    public static string Attach(IntPtr hwnd, int x, int y, int w, int h)
    {
        IntPtr progman = FindWindow("Progman", null);
        IntPtr r;
        SendMessageTimeout(progman, 0x052C, new IntPtr(0xD), new IntPtr(0x1), 0, 1000, out r);
        SendMessageTimeout(progman, 0x052C, IntPtr.Zero, IntPtr.Zero, 0, 1000, out r);

        const int GWL_STYLE = -16, GWL_EXSTYLE = -20;
        SetWindowLong(hwnd, GWL_STYLE, 0x40000000 | 0x10000000); // WS_CHILD | WS_VISIBLE

        IntPtr shell = FindWindowEx(progman, IntPtr.Zero, "SHELLDLL_DefView", null);
        IntPtr innerWorker = FindWindowEx(progman, IntPtr.Zero, "WorkerW", null);
        if (shell != IntPtr.Zero && innerWorker != IntPtr.Zero)
        {
            // Windows 11 24H2 und neuer: unter Progman, zwischen Symbolen und WorkerW
            int ex = GetWindowLong(hwnd, GWL_EXSTYLE);
            SetWindowLong(hwnd, GWL_EXSTYLE, ex | 0x00080000); // WS_EX_LAYERED
            SetLayeredWindowAttributes(hwnd, 0, 255, 0x2);      // LWA_ALPHA
            SetParent(hwnd, progman);
            SetWindowPos(hwnd, shell, x, y, w, h, 0x0040 | 0x0010); // SHOWWINDOW | NOACTIVATE
            return "progman";
        }

        IntPtr worker = IntPtr.Zero;
        EnumWindows((h2, l) =>
        {
            IntPtr sv = FindWindowEx(h2, IntPtr.Zero, "SHELLDLL_DefView", null);
            if (sv != IntPtr.Zero) worker = FindWindowEx(IntPtr.Zero, h2, "WorkerW", null);
            return true;
        }, IntPtr.Zero);
        if (worker == IntPtr.Zero) return "none";
        SetParent(hwnd, worker);
        SetWindowPos(hwnd, IntPtr.Zero, x, y, w, h, 0x0040 | 0x0010 | 0x0004);
        return "workerw";
    }

    public static void RestoreWallpaper(string path)
    {
        SystemParametersInfo(0x0014, 0, path, 0x01 | 0x02); // SPI_SETDESKWALLPAPER
    }
}
