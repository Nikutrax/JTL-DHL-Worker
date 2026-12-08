# SPDX-License-Identifier: GPL-3.0-only
$ErrorActionPreference='Stop'
Import-Module (Join-Path $PSScriptRoot '../Carriers/Hermes-ShipmentInfo.psm1') -Force
function Assert([bool]$ok,[string]$message){if(-not $ok){throw $message}}
function Reject([scriptblock]$action){$caught=$false;try{& $action|Out-Null}catch{$caught=$true};Assert $caught 'Expected rejection.'}
$ids=@('00000000000001','H0000000000000000002')
$q=New-HermesShipmentInfoRequest -ShipmentIds $ids
Assert ($q.Method -ceq 'GET' -and $q.Path -ceq '/shipmentinfo?shipmentID=00000000000001&shipmentID=H0000000000000000002') 'Shipment info request'
$q=New-HermesGoodsIssueRequest -ShipmentIds $ids
Assert ($q.Method -ceq 'POST' -and $q.Path -ceq '/shipmentevents' -and $q.Body.events.Count -eq 2 -and $q.Body.events[0].eventType -ceq 'GOODS_ISSUE') 'Goods issue request'
Reject {New-HermesGoodsIssueRequest -ShipmentIds @($ids[0],$ids[0])}
Reject {New-HermesGoodsIssueRequest -ShipmentIds @('invalid')}
$f=[pscustomobject]@{listOfResultCodes=@([pscustomobject]@{code='OK'},[pscustomobject]@{code='110501-w099'});results=@([pscustomobject]@{shipmentID=$ids[0];listOfResultCodes=@([pscustomobject]@{code='OK'})},[pscustomobject]@{shipmentID=$ids[1];listOfResultCodes=@([pscustomobject]@{code='110501-e109'})})}
$r=@(ConvertFrom-HermesGoodsIssueResponse -ExpectedShipmentIds $ids -Response $f)
Assert ($r.Count -eq 2 -and $r[0].Outcome -ceq 'Confirmed' -and $r[1].Outcome -ceq 'Unknown' -and $r[1].RequiresReconciliation -and -not $r[1].AutomaticRetryAllowed) 'Partial response'
$f.results[1].shipmentID=$ids[0]
$r=@(ConvertFrom-HermesGoodsIssueResponse -ExpectedShipmentIds $ids -Response $f)
Assert (@($r|Where-Object{$_.Outcome -ceq 'Unknown'}).Count -eq 2) 'Duplicate response'
$r=@(ConvertFrom-HermesGoodsIssueResponse -ExpectedShipmentIds $ids -Response $null)
Assert (@($r|Where-Object{$_.RequiresReconciliation}).Count -eq 2) 'Missing response'
Write-Host 'Hermes shipment info and goods issue offline tests passed.'
