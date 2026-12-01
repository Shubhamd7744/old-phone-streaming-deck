If WScript.Arguments.Count < 1 Then WScript.Quit 1
Dim appId, screenNum, sh, dir, cmd
appId = WScript.Arguments(0)
screenNum = "0"
If WScript.Arguments.Count >= 2 Then screenNum = WScript.Arguments(1)
Set sh = CreateObject("WScript.Shell")
dir = sh.ExpandEnvironmentStrings("%APPDATA%\PhoneBox")
cmd = "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & dir & "\launch-on-screen.ps1"" """ & appId & """ " & screenNum
sh.Run cmd, 0, False
