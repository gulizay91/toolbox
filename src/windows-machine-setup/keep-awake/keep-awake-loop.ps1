Add-Type @'
using System;
using System.Runtime.InteropServices;

public class MouseSim {
    [StructLayout(LayoutKind.Sequential)]
    public struct INPUT {
        public uint type;
        public MOUSEINPUT mi;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct MOUSEINPUT {
        public int dx;
        public int dy;
        public uint mouseData;
        public uint dwFlags;
        public uint time;
        public IntPtr dwExtraInfo;
    }

    const uint INPUT_MOUSE = 0;
    const uint MOUSEEVENTF_MOVE = 0x0001;

    [DllImport("user32.dll", SetLastError = true)]
    static extern uint SendInput(uint nInputs, INPUT[] pInputs, int cbSize);

    public static void Nudge() {
        INPUT[] inputs = new INPUT[2];
        inputs[0].type = INPUT_MOUSE;
        inputs[0].mi.dx = 25;
        inputs[0].mi.dwFlags = MOUSEEVENTF_MOVE;

        inputs[1].type = INPUT_MOUSE;
        inputs[1].mi.dx = -25;
        inputs[1].mi.dwFlags = MOUSEEVENTF_MOVE;

        SendInput(2, inputs, Marshal.SizeOf(typeof(INPUT)));
    }
}
'@

while ($true) {
    [MouseSim]::Nudge()
    Write-Output "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') - mouse nudged"
    Start-Sleep -Seconds 60
}