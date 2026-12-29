using System;
using System.ComponentModel;
using System.IO;
using System.Runtime.InteropServices;

public static class Dress {
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern IntPtr BeginUpdateResourceW(string program, bool fresh);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool UpdateResourceW(IntPtr update, IntPtr kind, IntPtr name, ushort language, byte[] data, int length);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool EndUpdateResourceW(IntPtr update, bool discard);

    const int Icon = 3, IconGroup = 14;

    static void Must(bool worked) { if (!worked) throw new Win32Exception(); }

    public static void WithIcon(string program, string icon) {
        byte[] all = File.ReadAllBytes(icon);
        int count = BitConverter.ToUInt16(all, 4);
        byte[] group = new byte[6 + 14 * count];
        Array.Copy(all, group, 6);
        IntPtr update = BeginUpdateResourceW(program, false);
        Must(update != IntPtr.Zero);
        for (int i = 0; i < count; i++) {
            int entry = 6 + 16 * i;
            byte[] picture = new byte[BitConverter.ToInt32(all, entry + 8)];
            Array.Copy(all, BitConverter.ToInt32(all, entry + 12), picture, 0, picture.Length);
            Array.Copy(all, entry, group, 6 + 14 * i, 12);
            Array.Copy(BitConverter.GetBytes((ushort)(i + 1)), 0, group, 6 + 14 * i + 12, 2);
            Must(UpdateResourceW(update, (IntPtr)Icon, (IntPtr)(i + 1), 1033, picture, picture.Length));
        }
        Must(UpdateResourceW(update, (IntPtr)IconGroup, (IntPtr)1, 1033, group, group.Length));
        Must(EndUpdateResourceW(update, false));
    }

    [ComImport, Guid("00021401-0000-0000-C000-000000000046")]
    class Link { }

    [ComImport, InterfaceType(ComInterfaceType.InterfaceIsIUnknown), Guid("000214F9-0000-0000-C000-000000000046")]
    interface IShellLink {
        void GetPath(IntPtr into, int most, IntPtr about, uint flags);
        void GetIDList(out IntPtr list);
        void SetIDList(IntPtr list);
        void GetDescription(IntPtr into, int most);
        void SetDescription([MarshalAs(UnmanagedType.LPWStr)] string text);
        void GetWorkingDirectory(IntPtr into, int most);
        void SetWorkingDirectory([MarshalAs(UnmanagedType.LPWStr)] string folder);
        void GetArguments(IntPtr into, int most);
        void SetArguments([MarshalAs(UnmanagedType.LPWStr)] string words);
        void GetHotkey(out short key);
        void SetHotkey(short key);
        void GetShowCmd(out int show);
        void SetShowCmd(int show);
        void GetIconLocation(IntPtr into, int most, out int index);
        void SetIconLocation([MarshalAs(UnmanagedType.LPWStr)] string path, int index);
        void SetRelativePath([MarshalAs(UnmanagedType.LPWStr)] string path, uint reserved);
        void Resolve(IntPtr window, uint flags);
        void SetPath([MarshalAs(UnmanagedType.LPWStr)] string path);
    }

    [StructLayout(LayoutKind.Sequential, Pack = 4)]
    struct Key { public Guid Set; public uint Id; }

    [StructLayout(LayoutKind.Sequential)]
    struct Value { public ushort Kind, A, B, C; public IntPtr Text, Rest; }

    [ComImport, InterfaceType(ComInterfaceType.InterfaceIsIUnknown), Guid("886D8EEB-8CF2-4446-8D02-CDBA1DBDCF99")]
    interface IPropertyStore {
        void GetCount(out uint count);
        void GetAt(uint index, out Key key);
        void GetValue(ref Key key, out Value value);
        void SetValue(ref Key key, ref Value value);
        void Commit();
    }

    public static void Shortcut(string path, string program, string icon, string id) {
        IShellLink link = (IShellLink)new Link();
        link.SetPath(program);
        link.SetIconLocation(icon, 0);
        link.SetDescription("A terminal");
        Key key = new Key { Set = new Guid("9F4C2855-9F79-4B39-A8D0-E1D42DE1D5F3"), Id = 5 };
        Value value = new Value { Kind = 31, Text = Marshal.StringToCoTaskMemUni(id) };
        IPropertyStore store = (IPropertyStore)link;
        store.SetValue(ref key, ref value);
        store.Commit();
        Marshal.FreeCoTaskMem(value.Text);
        ((System.Runtime.InteropServices.ComTypes.IPersistFile)link).Save(path, true);
    }
}
