# SPDX-License-Identifier: GPL-3.0-only
param([switch]$SmokeTest)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
Import-Module (Join-Path $PSScriptRoot 'GuiCore.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'GuiOperations.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'GuiPrinting.psm1') -Force
$repo=Split-Path $PSScriptRoot -Parent
[xml]$xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="JTL Shipping Worker - Community Edition | v1.18 Entwurf" Width="1050" Height="740" MinWidth="780" MinHeight="540" Background="#F3F6FA" FontFamily="Segoe UI" FontSize="14">
<DockPanel Margin="18">
<StackPanel DockPanel.Dock="Top" Margin="0,0,0,15">
<CheckBox x:Name="DarkMode" Content="Dark Mode" HorizontalAlignment="Right"/><TextBlock Text="JTL SHIPPING WORKER" FontSize="27" FontWeight="Bold" Foreground="#17263D"/>
<TextBlock Text="Community Edition | Entwicklungsstand | Keine Buchung | Testdruck nur nach Freigabe" Foreground="#526579"/>
</StackPanel>
<TextBlock x:Name="Message" DockPanel.Dock="Bottom" Margin="0,12,0,0" TextWrapping="Wrap" Foreground="#334155"/>
<TabControl x:Name="MainTabs">
<TabItem Header="Uebersicht"><StackPanel Margin="20">
<TextBlock Text="Versandstatus" FontSize="24" FontWeight="SemiBold"/>
<TextBlock x:Name="EnvironmentLabel" Margin="0,12,0,8"/>
<TextBlock x:Name="Summary" FontSize="18" TextWrapping="Wrap" Margin="0,8,0,12"/>
<Button x:Name="Refresh" Content="Statusdateien aktualisieren" HorizontalAlignment="Left" Padding="12,6"/>
<TextBlock Text="CSV bereitgestellt ist keine bestaetigte JTL-Uebernahme. Worker-Prozessstatus noch nicht integriert." TextWrapping="Wrap" Margin="0,16,0,0"/>
</StackPanel></TabItem>
<TabItem Header="JTL / Pfade"><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel Margin="20">
<TextBlock Text="Konfiguration" FontSize="24" FontWeight="SemiBold"/>
<WrapPanel Margin="0,10"><Button x:Name="Load" Content="Bestehende JSON laden" Padding="10,5" Margin="0,0,8,0"/><Button x:Name="Save" Content="Gesperrten Entwurf speichern" Padding="10,5"/></WrapPanel>
<TextBlock Text="Ordnerstruktur" FontSize="18" FontWeight="SemiBold" Margin="0,10,0,5"/>
<ComboBox x:Name="LayoutMode" SelectedIndex="0" Margin="0,0,0,8"><ComboBoxItem Content="Standard - gemeinsamer Hauptordner"/><ComboBoxItem Content="Expertenmodus - individuelle Pfade"/></ComboBox>
<StackPanel x:Name="StandardPanel">
<TextBlock Text="Hauptordner (lokal oder UNC)"/>
<TextBox x:Name="ShippingRoot" Text="C:\JTL-Shipping" Margin="0,4,0,6"/>
<WrapPanel><Button x:Name="ApplyLayout" Content="Pfade uebernehmen" Padding="10,5" Margin="0,0,8,0"/><Button x:Name="CreateLayout" Content="Ordner anlegen" Padding="10,5"/></WrapPanel>
<TextBlock x:Name="LayoutPreview" TextWrapping="Wrap" Margin="0,8,0,12" Foreground="#526579"/>
</StackPanel>
<StackPanel x:Name="Paths"/>
<WrapPanel Margin="0,10,0,6"><Button x:Name="CheckPaths" Content="Erreichbarkeit pruefen" Padding="10,5" Margin="0,0,8,0"/><Button x:Name="CheckWrites" Content="Schreibrechte pruefen" Padding="10,5"/></WrapPanel>
<TextBlock x:Name="PathIdentity" TextWrapping="Wrap" Foreground="#526579"/>
<TextBox x:Name="PathResults" IsReadOnly="True" TextWrapping="Wrap" AcceptsReturn="True" MinHeight="90" MaxHeight="240" VerticalScrollBarVisibility="Auto" Margin="0,5,0,10"/>
<TextBlock Text="Nur neue Sandbox-Entwuerfe. Keine vorhandene Konfiguration wird ueberschrieben." TextWrapping="Wrap" Margin="0,10"/>
</StackPanel></ScrollViewer></TabItem>
<TabItem Header="Versanddienstleister"><StackPanel Margin="20"><TextBlock Text="DHL" FontSize="24" FontWeight="Bold"/><TextBlock Text="Bestehender Worker bleibt unabhaengig. Zugangsdaten-Einrichtung folgt." TextWrapping="Wrap"/><TextBlock Text="GLS" FontSize="24" FontWeight="Bold" Margin="0,20,0,0"/><TextBlock Text="Gesperrt bis zur API-Abnahme."/></StackPanel></TabItem>
<TabItem Header="Drucker"><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel Margin="20">
<TextBlock Text="Druckerzuordnung je Versandprodukt" FontSize="23" FontWeight="SemiBold"/>
<TextBlock Text="Lokale und Netzwerkdrucker aus Windows. A4, A5, A6, Thermoformate und Original. Testdruck verfuegbar. Automatik nur Planung; PrintAgent noch nicht angebunden." TextWrapping="Wrap" Margin="0,10"/>
<StackPanel x:Name="PrinterRows"/><TextBlock Text="Testdruck ohne Versandbarcode. Papierformat muss vom Treiber angeboten werden." TextWrapping="Wrap" Margin="0,10"/>
</StackPanel></ScrollViewer></TabItem>
<TabItem Header="Sendungen"><DockPanel Margin="15"><StackPanel DockPanel.Dock="Top">
<WrapPanel><Button x:Name="ReadShipments" Content="Sendungen laden" Padding="10,5"/><Button x:Name="ReviewOnly" Content="Nur Prueffaelle" Padding="10,5" Margin="6,0"/><TextBox x:Name="SearchShipments" Width="180" Margin="6,0"/><Button x:Name="SearchButton" Content="Suchen" Padding="10,5"/></WrapPanel>
<TextBlock x:Name="Statistics" Margin="0,10" TextWrapping="Wrap"/>
</StackPanel><StackPanel DockPanel.Dock="Bottom"><TextBlock x:Name="RecoveryHint" Margin="0,8" TextWrapping="Wrap"/><WrapPanel><Button x:Name="CopyTracking" Content="Tracking kopieren" Padding="10,5"/><Button x:Name="ReviewExport" Content="Recovery-Pruefdatei exportieren" Padding="10,5" Margin="6,0"/><Button x:Name="OpenLabel" Content="Etikett ansehen / manuell nachdrucken" Padding="10,5"/></WrapPanel></StackPanel>
<DataGrid x:Name="ShipmentGrid" IsReadOnly="True" AutoGenerateColumns="False" SelectionMode="Single" CanUserAddRows="False"><DataGrid.Columns><DataGridTextColumn Header="Paket" Binding="{Binding Paket}"/><DataGridTextColumn Header="Carrier" Binding="{Binding Carrier}"/><DataGridTextColumn Header="Produkt" Binding="{Binding Produkt}"/><DataGridTextColumn Header="Status" Binding="{Binding Status}" Width="*"/><DataGridTextColumn Header="Tracking" Binding="{Binding Tracking}"/><DataGridTextColumn Header="Datum" Binding="{Binding Datum}"/></DataGrid.Columns></DataGrid>
</DockPanel></TabItem>
<TabItem Header="Zugangsdaten"><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel Margin="20"><TextBlock Text="Windows DPAPI" FontSize="24"/><TextBlock Text="Nur neue Dateien. An Windows-Konto und Rechner gebunden. Keine API-Aufrufe." TextWrapping="Wrap" Margin="0,8"/><ComboBox x:Name="CredentialCarrier" SelectedIndex="0"><ComboBoxItem Content="DHL Production"/><ComboBoxItem Content="GLS Sandbox"/></ComboBox>
<TextBlock Text="API Key / Client-ID" Margin="0,8,0,0"/><PasswordBox x:Name="CredId"/><TextBlock Text="API Secret / Client-Secret"/><PasswordBox x:Name="CredSecret"/><TextBlock Text="DHL Benutzername"/><PasswordBox x:Name="CredUser"/><TextBlock Text="DHL Passwort"/><PasswordBox x:Name="CredPassword"/><Button x:Name="SaveCredential" Content="Neue verschluesselte Datei speichern" HorizontalAlignment="Left" Margin="0,12" Padding="10,5"/></StackPanel></ScrollViewer></TabItem>
<TabItem Header="System"><DockPanel Margin="15"><StackPanel DockPanel.Dock="Top"><TextBlock Text="Windows-Aufgabenplanung und Prozesse" FontSize="22"/><Button x:Name="ReadTasks" Content="Status aktualisieren" HorizontalAlignment="Left" Padding="10,5" Margin="0,8"/><TextBlock x:Name="ProcessSummary" TextWrapping="Wrap"/><TextBlock Text="Nur beobachtete Kandidaten. Keine automatische Start-/Stopp-Freigabe." TextWrapping="Wrap" Margin="0,8"/></StackPanel><StackPanel DockPanel.Dock="Bottom"><Button x:Name="OpenScheduler" Content="Windows-Aufgabenplanung oeffnen" HorizontalAlignment="Left" Padding="10,5" Margin="0,8"/><Button x:Name="CheckRelease" Content="Stabiles Release pruefen" HorizontalAlignment="Left" Padding="10,5" Margin="0,6"/><TextBlock x:Name="ReleaseInfo" TextWrapping="Wrap"/><Button x:Name="OpenReleases" Content="GitHub Releases oeffnen" HorizontalAlignment="Left" Padding="10,5"/></StackPanel><DataGrid x:Name="TaskGrid" IsReadOnly="True" AutoGenerateColumns="True" CanUserAddRows="False"/></DockPanel></TabItem>
</TabControl></DockPanel></Window>
'@
$window=[Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new($xaml))
$ui=@{}
foreach($name in @('Message','EnvironmentLabel','Summary','Refresh','Load','Save','Paths','PrinterRows','LayoutMode','StandardPanel','ShippingRoot','ApplyLayout','CreateLayout','LayoutPreview','CheckPaths','CheckWrites','PathIdentity','PathResults','DarkMode','MainTabs','ReadShipments','ReviewOnly','SearchShipments','SearchButton','Statistics','RecoveryHint','CopyTracking','ReviewExport','OpenLabel','ShipmentGrid','CredentialCarrier','CredId','CredSecret','CredUser','CredPassword','SaveCredential','ReadTasks','ProcessSummary','OpenScheduler','OpenReleases','CheckRelease','ReleaseInfo','TaskGrid')) { $ui[$name]=$window.FindName($name); if($null -eq $ui[$name]){throw "Missing control $name"} }
$script:config=Read-GuiConfig (Join-Path $repo 'config.example.json')
$boxes=@{}
foreach($name in (Get-GuiPathFields)) {
    $label=[Windows.Controls.TextBlock]::new();$label.Text=$name
    $box=[Windows.Controls.TextBox]::new();$box.Margin=[Windows.Thickness]::new(0,4,0,10);$box.Text=[string]$script:config.$name
    [void]$ui.Paths.Children.Add($label);[void]$ui.Paths.Children.Add($box);$boxes[$name]=$box
}
function Apply-StandardLayout {
    $plan=New-GuiShippingLayout -Root $ui.ShippingRoot.Text
    foreach($key in (Get-GuiPathFields)){$boxes[$key].Text=[string]$plan.WorkerPaths.$key}
    $ui.LayoutPreview.Text="Gemeinsam: Export, Import/backup, Status und Konfiguration. Je DHL und GLS: Labels/Retouren, Verarbeitet, Fehler, Logs."
    return $plan
}
$ui.LayoutMode.Add_SelectionChanged({
    $standard=$ui.LayoutMode.SelectedIndex -eq 0
    $ui.StandardPanel.Visibility=if($standard){'Visible'}else{'Collapsed'}
    foreach($key in (Get-GuiPathFields)){$boxes[$key].IsReadOnly=$standard}
    if($standard){try{[void](Apply-StandardLayout)}catch{$ui.Message.Text='Hauptordner pruefen.'}}
})
$ui.ApplyLayout.Add_Click({
    try{[void](Apply-StandardLayout);$ui.Message.Text='Standardpfade uebernommen. Keine Ordner erstellt.';Refresh-Summary}
    catch{$ui.Message.Text='Hauptordner ungueltig.'}
})
$ui.CreateLayout.Add_Click({
    try{
        $plan=Apply-StandardLayout
        $answer=[Windows.MessageBox]::Show("Ordner unter $($plan.Root) anlegen? Keine Dateien werden verschoben oder geloescht.",'Ordnerstruktur','YesNo','Question')
        if($answer -eq 'Yes'){[void](New-GuiLayoutDirectories -Root $plan.Root);$ui.Message.Text='Ordner angelegt bzw. bereits vorhanden. Keine Migration ausgefuehrt.'}
    }catch{$ui.Message.Text='Ordneranlage fehlgeschlagen. Berechtigungen und Pfade pruefen; Teilordner koennen bereits existieren.'}
})
[void](Apply-StandardLayout)
foreach($key in (Get-GuiPathFields)){$boxes[$key].IsReadOnly=$true}
$ui.PathIdentity.Text="Pruefung im aktuellen Windows-Konto: $([Security.Principal.WindowsIdentity]::GetCurrent().Name). Nicht automatisch das Worker-Konto."
function Invoke-PathDiagnostics {
    param([switch]$WriteProbe)
    try{
        $targets=[ordered]@{}
        if($ui.LayoutMode.SelectedIndex -eq 0){
            $plan=Apply-StandardLayout
            foreach($prop in $plan.Shared.PSObject.Properties){$targets["Gemeinsam / $($prop.Name)"]=[string]$prop.Value}
            foreach($carrier in @('DHL','GLS')){foreach($prop in $plan.Carriers.$carrier.PSObject.Properties){$targets["$carrier / $($prop.Name)"]=[string]$prop.Value}}
        }else{
            $config=[ordered]@{}
            foreach($key in (Get-GuiPathFields)){$config[$key]=$boxes[$key].Text;$targets[$key]=$boxes[$key].Text}
            Test-GuiPaths ([pscustomobject]$config)
        }
        $lines=@(foreach($key in $targets.Keys){
            $r=Test-GuiDirectoryAccess -Path $targets[$key] -WriteProbe:$WriteProbe
            "$key : Erreichbar=$($r.Reachable); Auflisten=$($r.ListAccess); Schreiben=$($r.WriteAccess) | $($r.Path) | $($r.Detail)"
        })
        $ui.PathResults.Text=$lines -join [Environment]::NewLine
    }catch{$ui.PathResults.Text="Pruefung nicht moeglich: $($_.Exception.Message)"}
}
$ui.CheckPaths.Add_Click({Invoke-PathDiagnostics})
$ui.CheckWrites.Add_Click({
    if([Windows.MessageBox]::Show('In den gewaehlten Ordnern jeweils eine eigene TMP-Testdatei erstellen, lesen und entfernen? Keine Versanddateien werden angefasst.','Schreibprobe','YesNo','Question') -eq 'Yes'){Invoke-PathDiagnostics -WriteProbe}
})
$printRows=@{}
$printers=@('Nur PDF speichern')
try { $printers+=@(Get-CimInstance Win32_Printer -ErrorAction Stop|Select-Object -ExpandProperty Name|Sort-Object -Unique) } catch {}
foreach($product in @('DHL Paket DE','DHL Kleinpaket','DHL Paket EU','DHL Warenpost International','DHL Retoure','GLS Paket (gesperrt)','GLS Retoure (gesperrt)')) {
    $label=[Windows.Controls.TextBlock]::new();$label.Text=$product;$label.FontWeight=[Windows.FontWeights]::SemiBold
    $line=[Windows.Controls.WrapPanel]::new();$line.Margin=[Windows.Thickness]::new(0,4,0,12)
    $printer=[Windows.Controls.ComboBox]::new();$printer.Width=280;$printer.ItemsSource=$printers;$printer.SelectedIndex=0
    $format=[Windows.Controls.ComboBox]::new();$format.Width=140;$format.Margin=[Windows.Thickness]::new(8,0,8,0);$format.ItemsSource=@('Original','A4','A5','A6','100 x 150 mm','102 x 152 mm');$format.SelectedIndex=0
    $auto=[Windows.Controls.CheckBox]::new();$auto.Content='Automatik geplant';$auto.IsChecked=$false;$auto.VerticalAlignment='Center'
    $test=[Windows.Controls.Button]::new();$test.Content='Testdruck';$test.Margin=[Windows.Thickness]::new(8,0,0,0);$test.Padding=[Windows.Thickness]::new(8,3,8,3)
    $test.Tag=@{Printer=$printer;Format=$format}
    $test.Add_Click({param($sender,$eventArgs) try{$p=[string]$sender.Tag.Printer.SelectedItem;$f=[string]$sender.Tag.Format.SelectedItem;if($p -eq 'Nur PDF speichern'){throw 'Drucker auswaehlen.'};if([Windows.MessageBox]::Show("Testseite an $p ($f) senden?",'Testdruck','YesNo','Question') -eq 'Yes'){Send-GuiPrinterTestPage -PrinterName $p -PaperFormat $f;$ui.Message.Text='Testauftrag uebergeben; physischer Ausdruck nicht bestaetigt.'}}catch{$ui.Message.Text='Testdruck nicht moeglich. Drucker und Papierformat pruefen.'}})
    foreach($control in @($printer,$format,$auto,$test)){[void]$line.Children.Add($control)}
    $printRows[$product]=@{Printer=$printer;Format=$format;Auto=$auto}
    [void]$ui.PrinterRows.Children.Add($label);[void]$ui.PrinterRows.Children.Add($line)
}
function Refresh-Summary {
    try {
        $ui.EnvironmentLabel.Text="Umgebung aus geladener Konfiguration: $($script:config.Environment)"
        $s=Get-GuiShipmentSummary -StatePath $boxes.StatePath.Text -Environment $script:config.Environment
        $ui.Summary.Text=if($s.Available){"Heute bereitgestellt (Buchungsdatum): $($s.Today)`nJTL-Import unbestaetigt (alle): $($s.Unconfirmed)`nAndere Status zur Pruefung: $($s.Review)`nNicht lesbar: $($s.Unreadable)"}else{'Keine Statusablage gefunden. Keine Versandstatistik verfuegbar.'}
    } catch { $ui.Summary.Text='Statusablage nicht lesbar.' }
}
$ui.Refresh.Add_Click({Refresh-Summary})
$ui.Load.Add_Click({
    try {
        $d=[Microsoft.Win32.OpenFileDialog]::new();$d.Filter='JSON (*.json)|*.json'
        if($d.ShowDialog() -eq $true){
            $candidate=Read-GuiConfig $d.FileName
            foreach($key in (Get-GuiPathFields)){if(-not $candidate.PSObject.Properties[$key]){throw "Missing $key"}}
            $ui.LayoutMode.SelectedIndex=1
            $script:config=$candidate
            foreach($key in (Get-GuiPathFields)){$boxes[$key].Text=[string]$candidate.$key}
            foreach($product in $printRows.Keys){
                $r=$printRows[$product];$r.Printer.SelectedIndex=0;$r.Format.SelectedIndex=0;$r.Auto.IsChecked=$false
                if($candidate.PSObject.Properties['GuiPrintPlan']){
                    $plan=@($candidate.GuiPrintPlan|Where-Object {$_.Product -ceq $product})
                    if($plan.Count -eq 1){
                        if($printers -ccontains [string]$plan[0].PrinterName){$r.Printer.SelectedItem=[string]$plan[0].PrinterName}
                        if($r.Format.ItemsSource -ccontains [string]$plan[0].PaperFormat){$r.Format.SelectedItem=[string]$plan[0].PaperFormat}
                        $r.Auto.IsChecked=($plan[0].RequestedAutoPrint -is [bool] -and $plan[0].RequestedAutoPrint)
                    }
                }
            }
            $ui.Message.Text='Konfiguration geladen, Original unveraendert.';Refresh-Summary
        }
    } catch {$ui.Message.Text='Konfiguration konnte nicht geladen werden.'}
})
$ui.Save.Add_Click({
    try {
        $candidate=$script:config|ConvertTo-Json -Depth 50|ConvertFrom-Json
        if($ui.LayoutMode.SelectedIndex -eq 0){
            $plan=Apply-StandardLayout
            $candidate|Add-Member -NotePropertyName GuiShippingLayout -NotePropertyValue $plan -Force
        }else{
            $candidate|Add-Member -NotePropertyName GuiShippingLayout -NotePropertyValue ([pscustomobject]@{Version=1;Mode='Expert'}) -Force
        }
        foreach($key in (Get-GuiPathFields)){$candidate.$key=$boxes[$key].Text}
        $routes=@(foreach($product in ($printRows.Keys|Sort-Object)){
            $r=$printRows[$product]
            [pscustomobject]@{Product=$product;PrinterName=[string]$r.Printer.SelectedItem;PaperFormat=[string]$r.Format.SelectedItem;RequestedAutoPrint=[bool]$r.Auto.IsChecked}
        })
        $candidate|Add-Member -NotePropertyName GuiPrintPlan -NotePropertyValue $routes -Force
        $d=[Microsoft.Win32.SaveFileDialog]::new();$d.Filter='JSON (*.json)|*.json';$d.FileName="config.gui-draft.$([guid]::NewGuid().ToString('N')).json"
        if($d.ShowDialog() -eq $true){Save-GuiDraft -Config $candidate -Path $d.FileName;$ui.Message.Text='Gesperrter Entwurf gespeichert. Keine laufende Konfiguration geaendert.'}
    } catch {$ui.Message.Text='Speichern nicht moeglich. Pfade und neuen Entwurfsdateinamen pruefen.'}
})

$script:shipmentRows=@()
function Show-Shipments([switch]$Review){
    try{
        $script:shipmentRows=@(Get-GuiShipments -StatePath $boxes.StatePath.Text -Environment $script:config.Environment)
        $stats=Get-GuiStatistics -Rows $script:shipmentRows
        $ui.Statistics.Text="Heute: $($stats.Today) | Woche: $($stats.Week) | Monat: $($stats.Month) (CSV bereitgestellt, Buchungsdatum) | Unbestaetigt: $($stats.Unconfirmed) | Pruefen: $($stats.Review)"
        $rows=$script:shipmentRows
        if($Review){$rows=@($rows|Where-Object Status -CNE 'CSV_PUBLISHED_UNCONFIRMED')}
        $query=$ui.SearchShipments.Text.Trim()
        if($query){$rows=@($rows|Where-Object {$_.Paket.IndexOf($query,[StringComparison]::OrdinalIgnoreCase) -ge 0 -or $_.Tracking.IndexOf($query,[StringComparison]::OrdinalIgnoreCase) -ge 0})}
        $ui.ShipmentGrid.ItemsSource=@($rows)
    }catch{$ui.ShipmentGrid.ItemsSource=@();$ui.Statistics.Text='Statusdaten nicht lesbar.'}
}
$ui.ReadShipments.Add_Click({Show-Shipments})
$ui.SearchButton.Add_Click({Show-Shipments})
$ui.ReviewOnly.Add_Click({Show-Shipments -Review})
$ui.ShipmentGrid.Add_SelectionChanged({
    $row=$ui.ShipmentGrid.SelectedItem
    $ui.RecoveryHint.Text=if($row){Get-GuiRecoveryHint $row.Status}else{''}
})
$ui.CopyTracking.Add_Click({if($ui.ShipmentGrid.SelectedItem -and $ui.ShipmentGrid.SelectedItem.Tracking){[Windows.Clipboard]::SetText($ui.ShipmentGrid.SelectedItem.Tracking)}})
$ui.OpenLabel.Add_Click({
    try{
        $row=$ui.ShipmentGrid.SelectedItem
        if(-not $row){throw 'Sendung auswaehlen.'}
        $file=Get-GuiReprintFile -Row $row -LabelRoot $boxes.LabelPath.Text
        if([Windows.MessageBox]::Show('Gespeichertes PDF im Standardprogramm oeffnen? Manuell drucken; kein neuer Versandauftrag.','Etikett','YesNo','Question') -eq 'Yes'){Start-Process -FilePath $file}
    }catch{$ui.Message.Text='Kein eindeutig zugeordnetes vorhandenes DHL-PDF gefunden.'}
})
$ui.ReviewExport.Add_Click({
    try{
        $row=$ui.ShipmentGrid.SelectedItem
        if(-not $row){throw 'Sendung auswaehlen.'}
        $path=Export-GuiTrackingReview -Row $row -DestinationDirectory ([IO.Path]::GetTempPath())
        $ui.Message.Text="Pruefdatei (kein Import): $path"
    }catch{$ui.Message.Text='Kein eindeutiger Trackingnachweis fuer den Export.'}
})
$ui.ReadTasks.Add_Click({
    try{$ui.TaskGrid.ItemsSource=@(Get-GuiWorkerTasks)}catch{$ui.TaskGrid.ItemsSource=@();$ui.Message.Text='Aufgabenstatus nicht lesbar.'}
    try{$p=@(Get-GuiWorkerProcesses);$ui.ProcessSummary.Text=if($p.Count){'Worker-Prozesskandidaten: '+(($p|ForEach-Object {$_.PID}) -join ', ')}else{'Keine sichtbaren Worker-Prozesskandidaten.'}}catch{$ui.ProcessSummary.Text='Prozessstatus nicht lesbar.'}
})
$ui.OpenScheduler.Add_Click({Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\taskschd.msc')})
$ui.CheckRelease.Add_Click({
    try{$r=Get-GuiReleaseInfo;$ui.ReleaseInfo.Text="Stabiles GitHub-Release: $($r.Version). GUI ist Entwicklungsstand v1.18. Keine automatische Installation."}catch{$ui.ReleaseInfo.Text='Release-Abfrage fehlgeschlagen.'}
})
$ui.OpenReleases.Add_Click({Start-Process 'https://github.com/Nikutrax/JTL-DHL-Worker/releases'})
$ui.SaveCredential.Add_Click({
    try{
        $carrier=if($ui.CredentialCarrier.SelectedIndex -eq 0){'DHL'}else{'GLS'}
        $fields=if($carrier -ceq 'DHL'){@{ApiKey=$ui.CredId.SecurePassword;ApiSecret=$ui.CredSecret.SecurePassword;Username=$ui.CredUser.SecurePassword;Password=$ui.CredPassword.SecurePassword}}else{@{ClientId=$ui.CredId.SecurePassword;ClientSecret=$ui.CredSecret.SecurePassword}}
        $d=[Microsoft.Win32.SaveFileDialog]::new();$d.Filter='JSON (*.json)|*.json';$d.FileName=if($carrier -ceq 'DHL'){'production-credentials.json'}else{'gls-sandbox-credentials.json'}
        if($d.ShowDialog() -eq $true){Save-GuiCarrierCredential -Carrier $carrier -Fields $fields -Path $d.FileName;$ui.Message.Text='Neue DPAPI-Datei gespeichert. Keine API-Freigabe.'}
    }catch{$ui.Message.Text='Zugangsdaten konnten nicht gespeichert werden. Bestehende Dateien werden nicht ersetzt.'}
    finally{foreach($key in @('CredId','CredSecret','CredUser','CredPassword')){$ui[$key].Clear()}}
})
$ui.DarkMode.Add_Checked({
    $window.Background=[Windows.Media.BrushConverter]::new().ConvertFromString('#202B3C')
    $window.Foreground=[Windows.Media.Brushes]::White
    $ui.MainTabs.Background=[Windows.Media.Brushes]::White
    $ui.MainTabs.Foreground=[Windows.Media.Brushes]::Black
})
$ui.DarkMode.Add_Unchecked({
    $window.Background=[Windows.Media.BrushConverter]::new().ConvertFromString('#F3F6FA')
    $window.Foreground=[Windows.Media.Brushes]::Black
})
if($SmokeTest){$window.Close();Write-Host 'WPF construction passed.';return}
Refresh-Summary
[void]$window.ShowDialog()
