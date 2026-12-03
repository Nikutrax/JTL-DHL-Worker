Option Explicit
Dim shell, fso, root, exe, script, command, rc
Set shell = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
root = fso.GetParentFolderName(WScript.ScriptFullName)
exe = shell.ExpandEnvironmentStrings("%SystemRoot%") & "\System32\WindowsPowerShell\v1.0\powershell.exe"
script = root & "\GUI\ShippingWorker-GUI.ps1"
If Not fso.FileExists(script) Then
    MsgBox "JTL Shipping Worker: GUI missing.", 16
    WScript.Quit 1
End If
shell.CurrentDirectory = root
command = Chr(34) & exe & Chr(34) & " -NoProfile -ExecutionPolicy Bypass -STA -File " & Chr(34) & script & Chr(34)
rc = shell.Run(command, 0, True)
If rc <> 0 Then MsgBox "JTL Shipping Worker: startup failed (" & rc & "). Run GUI script from PowerShell for diagnostics.", 16
WScript.Quit rc
