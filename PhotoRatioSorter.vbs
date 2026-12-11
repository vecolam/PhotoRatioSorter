' Photo Ratio Sorter - launcher without a console window.
' Double-click: opens the app. Right-click menu in Explorer passes the folder as the first argument.
Set WshShell = CreateObject("WScript.Shell")
Set Fso = CreateObject("Scripting.FileSystemObject")

appDir = Fso.GetParentFolderName(WScript.ScriptFullName)
cmd = "powershell.exe -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File """ & appDir & "\PhotoRatioSorter.ps1"""

If WScript.Arguments.Count > 0 Then
    folder = Replace(WScript.Arguments(0), """", "")
    ' A trailing backslash ("F:\") would escape the closing quote on the command line; the script adds it back
    Do While Len(folder) > 0 And Right(folder, 1) = "\"
        folder = Left(folder, Len(folder) - 1)
    Loop
    If Len(folder) > 0 Then cmd = cmd & " -InitialFolder """ & folder & """"
End If

WshShell.Run cmd, 0, False
