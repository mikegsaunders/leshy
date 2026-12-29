using System;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;

static class Start {
    const uint NoConsoleWindow = 0x08000000;
    const int TitleIsAppId = 0x1000;

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct Startup {
        public int Size;
        public string Reserved, Desktop, Title;
        public int X, Y, Width, Height, Columns, Rows, Fill, Flags;
        public short Show, ExtraSize;
        public IntPtr Extra, Input, Output, Error;
    }

    [StructLayout(LayoutKind.Sequential)]
    struct Started {
        public IntPtr Process, Thread;
        public int ProcessId, ThreadId;
    }

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern bool CreateProcessW(string program, string line, IntPtr process, IntPtr thread, bool inherit, uint flags,
        IntPtr environment, string folder, ref Startup startup, out Started started);

    static int Main() {
        string program = Path.Combine(Path.GetDirectoryName(Assembly.GetExecutingAssembly().Location), "leshy.exe");
        Environment.SetEnvironmentVariable("LESHY_HIDDEN", "1");
        Startup startup = new Startup { Title = "leshy", Flags = TitleIsAppId };
        startup.Size = Marshal.SizeOf(typeof(Startup));
        Started started;
        string home = Environment.GetFolderPath(Environment.SpecialFolder.UserProfile);
        return CreateProcessW(program, "\"" + program + "\"", IntPtr.Zero, IntPtr.Zero, false, NoConsoleWindow, IntPtr.Zero, home, ref startup, out started) ? 0 : 1;
    }
}
