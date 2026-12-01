param(
    [Parameter(Position = 0)][string]$Mode = '',
    [Parameter(Position = 1)][long]$Val = 0
)

$ErrorActionPreference = 'SilentlyContinue'
Add-Type @"
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

public static class RemoteInput {
    [StructLayout(LayoutKind.Sequential)]
    public struct INPUT {
        public uint type;
        public InputUnion u;
    }
    [StructLayout(LayoutKind.Explicit)]
    public struct InputUnion {
        [FieldOffset(0)] public MOUSEINPUT mi;
        [FieldOffset(0)] public KEYBDINPUT ki;
    }
    [StructLayout(LayoutKind.Sequential)]
    public struct MOUSEINPUT {
        public int dx;
        public int dy;
        public int mouseData;
        public uint dwFlags;
        public uint time;
        public UIntPtr dwExtraInfo;
    }
    [StructLayout(LayoutKind.Sequential)]
    public struct KEYBDINPUT {
        public ushort wVk;
        public ushort wScan;
        public uint dwFlags;
        public uint time;
        public UIntPtr dwExtraInfo;
    }

    [DllImport("user32.dll", SetLastError = true)]
    public static extern uint SendInput(uint nInputs, INPUT[] pInputs, int cbSize);

    public static void TypeUnicode(string text) {
        if (string.IsNullOrEmpty(text)) return;
        var list = new List<INPUT>();
        foreach (char c in text) {
            if (c == '\n') {
                list.Add(new INPUT { type = 1, u = new InputUnion { ki = new KEYBDINPUT { wVk = 0x0D } } });
                list.Add(new INPUT { type = 1, u = new InputUnion { ki = new KEYBDINPUT { wVk = 0x0D, dwFlags = 0x0002 } } });
            } else {
                list.Add(new INPUT { type = 1, u = new InputUnion { ki = new KEYBDINPUT { wScan = (ushort)c, dwFlags = 0x0004 } } });
                list.Add(new INPUT { type = 1, u = new InputUnion { ki = new KEYBDINPUT { wScan = (ushort)c, dwFlags = 0x0004 | 0x0002 } } });
            }
        }
        if (list.Count > 0) {
            SendInput((uint)list.Count, list.ToArray(), Marshal.SizeOf(typeof(INPUT)));
        }
    }

    public static void MouseAction(int code) {
        if (code == 1) {
            var inp = new INPUT[] {
                new INPUT { type = 0, u = new InputUnion { mi = new MOUSEINPUT { dwFlags = 0x0002 } } },
                new INPUT { type = 0, u = new InputUnion { mi = new MOUSEINPUT { dwFlags = 0x0004 } } }
            };
            SendInput(2, inp, Marshal.SizeOf(typeof(INPUT)));
        } else if (code == 2) {
            var inp = new INPUT[] {
                new INPUT { type = 0, u = new InputUnion { mi = new MOUSEINPUT { dwFlags = 0x0008 } } },
                new INPUT { type = 0, u = new InputUnion { mi = new MOUSEINPUT { dwFlags = 0x0010 } } }
            };
            SendInput(2, inp, Marshal.SizeOf(typeof(INPUT)));
        } else if (code == 3) {
            var inp = new INPUT[] {
                new INPUT { type = 0, u = new InputUnion { mi = new MOUSEINPUT { mouseData = 240, dwFlags = 0x0800 } } }
            };
            SendInput(1, inp, Marshal.SizeOf(typeof(INPUT)));
        } else if (code == 4) {
            var inp = new INPUT[] {
                new INPUT { type = 0, u = new InputUnion { mi = new MOUSEINPUT { mouseData = -240, dwFlags = 0x0800 } } }
            };
            SendInput(1, inp, Marshal.SizeOf(typeof(INPUT)));
        }
    }
}
"@

if ($Mode -eq 'mouse') {
    [RemoteInput]::MouseAction([int]$Val)
    exit 0
}

if ($Mode -eq 'type' -and $Val -gt 0) {
    $mtx = New-Object System.Threading.Mutex($false, 'Local\PhoneBoxRemoteInput')
    $got = $false
    try {
        $got = $mtx.WaitOne(5000)
        $chars = New-Object 'System.Collections.Generic.List[char]'
        $v = $Val
        while ($v -gt 0) {
            $d = [int]($v % 97)
            $v = [long][math]::Floor($v / 97)
            if ($d -eq 96) { [void]$chars.Add([char]10) }
            elseif ($d -ge 1 -and $d -le 95) { [void]$chars.Add([char]($d + 31)) }
        }
        $chars.Reverse()
        $text = -join $chars
        [RemoteInput]::TypeUnicode($text)
    } finally {
        if ($got) { $mtx.ReleaseMutex() }
        $mtx.Dispose()
    }
}
