# SPDX-License-Identifier: GPL-3.0-only
# Experimental sandbox-only adapter. No booking or production endpoint in this module.
Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

function New-GlsShipmentRequest {
    param([Parameter(Mandatory)]$Row,[Parameter(Mandatory)][string]$ContactID,[Parameter(Mandatory)][double]$WeightKg,[Parameter(Mandatory)][string]$TemplateSet)
    if ([string]::IsNullOrWhiteSpace($ContactID)) { throw 'GLS ContactID fehlt.' }
    if ($WeightKg -le 0 -or [double]::IsNaN($WeightKg) -or [double]::IsInfinity($WeightKg)) { throw 'Ungueltiges Paketgewicht.' }
    if ([string]$Row.LandISO -cne 'DE') { throw 'GLS-Prototyp: nur Deutschland.' }
    if ([string]$Row.PaketRef -cnotmatch '^P[1-9][0-9]*$') { throw 'Ungueltige PaketRef.' }
    if ($TemplateSet -cnotin @('NONE','D_200','PF_4_I','PF_4_I_200','PF_4_I_300','PF_8_D_200','T_200_BF','T_300_BF','ZPL_200','ZPL_200_TRACKID_EAN_128','ZPL_200_TRACKID_CODE_39','ZPL_200_REFNO_EAN_128','ZPL_200_REFNO_CODE_39','ZPL_300','ZPL_300_TRACKID_EAN_128','ZPL_300_TRACKID_CODE_39','ZPL_300_REFNO_EAN_128','ZPL_300_REFNO_CODE_39')) { throw 'Unbekanntes GLS TemplateSet.' }
    $person = ("$($Row.Vorname) $($Row.Nachname)").Trim()
    $company = ([string]$Row.Firma).Trim()
    $name = if ($company) { $company } else { $person }
    # DHL-Stationsadressen nicht ueber GLS versenden.
    $stationStreet = ([string]$Row.Strasse).Trim()
    if ($stationStreet -match '^(?:DHL\s+)?(?:Packstation|Postfiliale|Paketshop)(?:\s|$)') {
        throw 'GLS_DHL_STATION_NOT_SUPPORTED: DHL-Packstationen, Postfilialen und DHL-Paketshops sind fuer GLS nicht zugelassen.'
    }

    $address = [ordered]@{ Name1=$name; CountryCode='DE'; City=([string]$Row.Ort).Trim(); Street=([string]$Row.Strasse).Trim(); StreetNumber=([string]$Row.Hausnummer).Trim(); Zipcode=([string]$Row.PLZ).Trim() }
    foreach ($key in @('Name1','City','Street','StreetNumber','Zipcode')) {
        if ([string]::IsNullOrWhiteSpace($address[$key])) { throw "GLS Adressfeld fehlt: $key" }
    }
    if ($address.Zipcode -notmatch '^\d{5}$') { throw 'GLS: ungueltige deutsche PLZ.' }
    if ($company -and $person) { $address['Name2']=$person }
    if ($Row.PSObject.Properties['Adresszusatz'] -and -not [string]::IsNullOrWhiteSpace([string]$Row.Adresszusatz)) { $address['Name3']=[string]$Row.Adresszusatz }
    if ([string]::IsNullOrWhiteSpace([string]$Row.Lieferschein)) { throw 'Lieferschein fehlt.' }
    return [ordered]@{
        Shipment=[ordered]@{
            Product='PARCEL'
            ShipmentReference=@([string]$Row.Lieferschein)
            Consignee=@{Address=$address}
            Shipper=@{ContactID=$ContactID}
            ShipmentUnit=@(@{ShipmentUnitReference=@([string]$Row.PaketRef);Weight=$WeightKg})
        }
        PrintingOptions=@{ReturnLabels=@{LabelFormat='PDF';TemplateSet=$TemplateSet}}
    }
}

# Cache is scoped to an explicit session, never shared across credentials or persisted.
function New-GlsSandboxSession {
    param([Parameter(Mandatory)][System.Management.Automation.PSCredential]$Credential)
    return [pscustomobject]@{Credential=$Credential;AccessToken='';RefreshAt=[datetime]::MinValue}
}
function Request-GlsSandboxToken {
    param([Parameter(Mandatory)][System.Management.Automation.PSCredential]$Credential)
    Invoke-RestMethod -Method Post -Uri 'https://api-sandbox.gls-group.net/oauth2/v2/token' -ContentType 'application/x-www-form-urlencoded' -Body @{grant_type='client_credentials';client_id=$Credential.UserName;client_secret=$Credential.GetNetworkCredential().Password} -TimeoutSec 30 -ErrorAction Stop
}
function Get-GlsSessionToken {
    param([Parameter(Mandatory)]$Session,[switch]$ForceRefresh)
    if (-not $ForceRefresh -and $Session.AccessToken -and [datetime]::UtcNow -lt $Session.RefreshAt) { return [string]$Session.AccessToken }
    $Session.AccessToken=''
    $Session.RefreshAt=[datetime]::MinValue
    $started=[datetime]::UtcNow
    try {
        $response=Request-GlsSandboxToken -Credential $Session.Credential
        if (-not $response.PSObject.Properties['access_token'] -or [string]::IsNullOrWhiteSpace([string]$response.access_token) -or [string]$response.access_token -match '\s') { throw 'Invalid access token' }
        if (-not $response.PSObject.Properties['token_type'] -or $response.token_type -ine 'Bearer') { throw 'Invalid token type' }
        if (-not $response.PSObject.Properties['expires_in']) { throw 'Missing expiry' }
        $seconds=0
        if (-not [int]::TryParse([string]$response.expires_in,[ref]$seconds) -or $seconds -le 0) { throw 'Invalid expiry' }
        $refresh=$started.AddSeconds([Math]::Max(0,[Math]::Min($seconds,14400)-60))
        if ([datetime]::UtcNow -ge $started.AddSeconds($seconds)) { throw 'Expired token' }
        $Session.AccessToken=[string]$response.access_token
        $Session.RefreshAt=$refresh
        return [string]$Session.AccessToken
    } catch { throw 'GLS OAuth2 fehlgeschlagen; Zugang und Berechtigungen pruefen.' }
}
function Get-GlsSandboxToken {
    param([Parameter(Mandatory)][System.Management.Automation.PSCredential]$Credential)
    Get-GlsSessionToken -Session (New-GlsSandboxSession -Credential $Credential)
}

function Invoke-GlsSandboxValidation {
    param([Parameter(Mandatory)]$Request,[Parameter(Mandatory)][string]$Token)
    # Pass synthetic test data only. This endpoint does not create parcels.
    $body = @{Shipment=$Request.Shipment} | ConvertTo-Json -Depth 15 -Compress
    $response = Invoke-RestMethod -Method Post -Uri 'https://api-sandbox.gls-group.net/shipit-farm/v1/backend/rs/shipments/validate' -Headers @{Authorization="Bearer $Token";Accept='application/glsVersion1+json'} -ContentType 'application/glsVersion1+json' -Body ([Text.Encoding]::UTF8.GetBytes($body)) -TimeoutSec 30 -ErrorAction Stop
    if (-not $response.PSObject.Properties['Success'] -or $response.Success -isnot [bool] -or -not $response.Success -or -not $response.PSObject.Properties['ValidationResult'] -or $null -eq $response.ValidationResult) { throw 'GLS-Validierung nicht eindeutig erfolgreich.' }
    if ($response.ValidationResult.PSObject.Properties['Issues'] -and @($response.ValidationResult.Issues | Where-Object { $null -ne $_ }).Count -gt 0) { throw 'GLS-Validierung meldet Hinweise oder Fehler; manuell pruefen.' }
    return $response
}

function ConvertFrom-GlsCreatedShipment {
    param([Parameter(Mandatory)]$Response)
    # Pure response parser for fixtures and future integration; never books anything.
    $shipment = $Response.CreatedShipment
    $parcels = @($shipment.ParcelData)
    $documents = @($shipment.PrintData)
    if ($parcels.Count -ne 1 -or $documents.Count -ne 1) { throw 'GLS: genau ein Paket und ein Dokument erwartet.' }
    $parcel = $parcels[0]
    $doc = $documents[0]
    if ([string]$parcel.ParcelNumber -notmatch '^[A-Za-z0-9-]+$' -or [string]::IsNullOrWhiteSpace([string]$parcel.TrackID)) { throw 'GLS: Paketnummer oder TrackID fehlt.' }
    if ($doc.LabelFormat -cne 'PDF') { throw 'GLS: PDF erwartet.' }
    $blocks = @($doc.Data)
    if ($blocks.Count -ne 1 -or $blocks[0] -isnot [string]) { throw 'GLS: genau ein Base64-PDF-Datenblock erwartet.' }
    $bytes = [Convert]::FromBase64String($blocks[0])
    if ($bytes.Length -lt 5 -or [Text.Encoding]::ASCII.GetString($bytes,0,5) -cne '%PDF-') { throw 'GLS: ungueltiges PDF.' }
    return [pscustomobject]@{ParcelNumber=[string]$parcel.ParcelNumber;TrackID=[string]$parcel.TrackID;LabelBytes=$bytes}
}

Export-ModuleMember -Function New-GlsShipmentRequest,Get-GlsSandboxToken,New-GlsSandboxSession,Get-GlsSessionToken,Invoke-GlsSandboxValidation,ConvertFrom-GlsCreatedShipment
