# SPDX-License-Identifier: GPL-3.0-only
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
function Save-GlsSandboxCredential {
    param([Parameter(Mandatory)][System.Management.Automation.PSCredential]$Credential,[Parameter(Mandatory)][string]$Path)
    if ($env:OS -ne 'Windows_NT') { throw 'Windows DPAPI erforderlich.' }
    if ([string]::IsNullOrWhiteSpace($Credential.UserName) -or $Credential.Password.Length -eq 0) { throw 'GLS-Zugang unvollstaendig.' }
    $id=ConvertTo-SecureString -String $Credential.UserName -AsPlainText -Force
    try {
        $data=[ordered]@{Version=1;Environment='Sandbox';ClientId=($id|ConvertFrom-SecureString);ClientSecret=($Credential.Password|ConvertFrom-SecureString)}
        $bytes=[Text.Encoding]::UTF8.GetBytes(($data|ConvertTo-Json))
        $full=[IO.Path]::GetFullPath($Path)
        $stream=[IO.File]::Open($full,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
        try { $stream.Write($bytes,0,$bytes.Length);$stream.Flush($true) } finally { $stream.Dispose() }
    } finally { $id.Dispose() }
}
function Read-GlsSandboxCredential {
    param([Parameter(Mandatory)][string]$Path)
    if ($env:OS -ne 'Windows_NT') { throw 'Windows DPAPI erforderlich.' }
    $data=Get-Content -LiteralPath $Path -Raw -Encoding UTF8|ConvertFrom-Json
    if ($data.Version -ne 1 -or $data.Environment -cne 'Sandbox') { throw 'Ungueltige GLS-Sandbox-Zugangsdaten.' }
    $id=$data.ClientId|ConvertTo-SecureString
    try {
        $ptr=[Runtime.InteropServices.Marshal]::SecureStringToBSTR($id)
        try { $name=[Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr) } finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr) }
        $password=$data.ClientSecret|ConvertTo-SecureString
        return [System.Management.Automation.PSCredential]::new($name,$password)
    } finally { $id.Dispose() }
}
Export-ModuleMember -Function Save-GlsSandboxCredential,Read-GlsSandboxCredential
