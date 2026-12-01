If WScript.Arguments.Count < 2 Then WScript.Quit 1
Dim mode, val, sh, dir, cmd
mode = WScript.Arguments(0)
val = WScript.Arguments(1)
Set sh = CreateObject("WScript.Shell")
dir = sh.ExpandEnvironmentStrings("%APPDATA%\PhoneBox")
cmd = "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & dir & "\remote-input.ps1"" """ & mode & """ " & val
sh.Run cmd, 0, False
