# Setzt das Elektronik-PNG als Sperrbildschirm-Bild.
$ErrorActionPreference = 'Stop'
$png = Join-Path $PSScriptRoot 'hintergrund.png'

Add-Type -AssemblyName System.Runtime.WindowsRuntime
$asTask = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
  $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncOperation`1' })[0]
$asTaskAction = ([System.WindowsRuntimeSystemExtensions].GetMethods() | Where-Object {
  $_.Name -eq 'AsTask' -and $_.GetParameters().Count -eq 1 -and $_.GetParameters()[0].ParameterType.Name -eq 'IAsyncAction' })[0]

[void][Windows.Storage.StorageFile, Windows.Storage, ContentType = WindowsRuntime]
[void][Windows.System.UserProfile.LockScreen, Windows.System.UserProfile, ContentType = WindowsRuntime]

$op = [Windows.Storage.StorageFile]::GetFileFromPathAsync($png)
$task = $asTask.MakeGenericMethod([Windows.Storage.StorageFile]).Invoke($null, @($op))
$task.Wait()
$file = $task.Result

$t2 = $asTaskAction.Invoke($null, @([Windows.System.UserProfile.LockScreen]::SetImageFileAsync($file)))
$t2.Wait()
"Sperrbildschirm gesetzt: $png"
