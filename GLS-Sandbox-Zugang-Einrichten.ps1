# SPDX-License-Identifier: GPL-3.0-only
param([string]$OutputFile=(Join-Path $env:LOCALAPPDATA 'NikuTRAX-DHL-Worker\gls-sandbox-credentials.json'))
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot 'Carriers/GLS-Credentials.psm1') -Force
$id=Read-Host 'GLS Sandbox Client-ID'
$secret=Read-Host 'GLS Sandbox Client-Secret' -AsSecureString
try {
    $cred=[System.Management.Automation.PSCredential]::new($id,$secret)
    $parent=[IO.Path]::GetDirectoryName([IO.Path]::GetFullPath($OutputFile))
    [IO.Directory]::CreateDirectory($parent)|Out-Null
    Save-GlsSandboxCredential -Credential $cred -Path $OutputFile
    Write-Host 'GLS Sandbox-Zugang verschluesselt gespeichert. Kein API-Aufruf. Bestehende Dateien werden nicht ueberschrieben.'
} finally { $secret.Dispose() }
