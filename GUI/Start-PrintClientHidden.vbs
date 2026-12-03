' SPDX-License-Identifier: GPL-3.0-only
Option Explicit
Dim shell, args, command, i, value, result
Set shell = CreateObject("WScript.Shell")
Set args = WScript.Arguments
If args.Count <> 7 Then WScript.Quit 2
command = Quote(args(0)) & " -NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File " & Quote(args(1)) & " -Watch -Submit -QueuePath " & Quote(args(2)) & " -Client " & Quote(args(3)) & " -SumatraPath " & Quote(args(4)) & " -IntervalSeconds " & Quote(args(5))
If args(6) <> "PrintClient" Then WScript.Quit 2
result = shell.Run(command, 0, True)
WScript.Quit result

Function Quote(ByVal s)
    If InStr(s, Chr(34)) > 0 Or InStr(s, vbCr) > 0 Or InStr(s, vbLf) > 0 Then WScript.Quit 2
    Quote = Chr(34) & s & Chr(34)
End Function
