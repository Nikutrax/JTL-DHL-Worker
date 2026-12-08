# SPDX-License-Identifier: GPL-3.0-only
# Local Windows DPAPI storage. Never log the returned credential.
Set-StrictMode -Version 2.0
$ErrorActionPreference='Stop'
function Get-HermesCredentialPath {
    param([Parameter(Mandatory)][string]$Path)
    if($env:OS -cne 'Windows_NT'){throw 'Windows DPAPI required.'}
    $full=[IO.Path]::GetFullPath($Path)
    if($full.StartsWith('\\') -or ([IO.DriveInfo]::new([IO.Path]::GetPathRoot($full))).DriveType -ne [IO.DriveType]::Fixed){throw 'Use a local fixed drive for Hermes credentials.'}
    return $full
}
function Save-HermesCredential {
    [CmdletBinding()]
    param([Parameter(Mandatory)][pscredential]$Credential,[Parameter(Mandatory)][string]$Path,[Parameter(Mandatory)][ValidateSet('Sandbox','Production')][string]$Environment)
    $full=Get-HermesCredentialPath $Path
    if([string]::IsNullOrWhiteSpace($Credential.UserName) -or $Credential.Password.Length -eq 0){throw 'Missing Hermes credential.'}
    $secure=$null
    try{
        $payload=@{Version=1;Environment=$Environment;ClientId=$Credential.UserName;ClientSecret=$Credential.GetNetworkCredential().Password}|ConvertTo-Json -Compress
        $secure=ConvertTo-SecureString -String $payload -AsPlainText -Force
        $encoded=$secure|ConvertFrom-SecureString
        $bytes=[Text.Encoding]::ASCII.GetBytes($encoded)
        $stream=[IO.File]::Open($full,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None)
        try{$stream.Write($bytes,0,$bytes.Length);$stream.Flush($true)}finally{$stream.Dispose()}
    }catch{throw 'Unable to save Hermes credential. Existing files are not overwritten.'}
    finally{if($secure){$secure.Dispose()};$payload=$null}
}
function Read-HermesCredential {
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Path,[Parameter(Mandatory)][ValidateSet('Sandbox','Production')][string]$Environment)
    $full=Get-HermesCredentialPath $Path
    $secure=$null
    try{
        $info=[IO.FileInfo]::new($full)
        if(-not $info.Exists -or $info.Length -lt 1 -or $info.Length -gt 65536){throw 'Invalid credential file.'}
        $secure=([IO.File]::ReadAllText($full)|ConvertTo-SecureString)
        $ptr=[Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
        try{$data=[Runtime.InteropServices.Marshal]::PtrToStringBSTR($ptr)|ConvertFrom-Json}
        finally{[Runtime.InteropServices.Marshal]::ZeroFreeBSTR($ptr)}
        if($data.Version -ne 1 -or $data.Environment -cne $Environment -or $data.ClientId -isnot [string] -or $data.ClientSecret -isnot [string] -or [string]::IsNullOrWhiteSpace($data.ClientId) -or [string]::IsNullOrWhiteSpace($data.ClientSecret)){throw 'Invalid credential.'}
        $password=ConvertTo-SecureString -String $data.ClientSecret -AsPlainText -Force
        return [pscredential]::new($data.ClientId,$password)
    }catch{throw 'Unable to read Hermes credential for the requested environment.'}
    finally{if($secure){$secure.Dispose()};$data=$null}
}
Export-ModuleMember -Function Save-HermesCredential,Read-HermesCredential
