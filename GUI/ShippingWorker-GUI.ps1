# SPDX-License-Identifier: GPL-3.0-only
param([switch]$SmokeTest)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
Import-Module (Join-Path $PSScriptRoot 'GuiCore.psm1') -Force
$repo=Split-Path $PSScriptRoot -Parent
[xml]$xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="JTL Shipping Worker - Community Edition | v1.18 Entwurf" Width="1050" Height="740" MinWidth="780" MinHeight="540" Background="#F3F6FA" FontFamily="Segoe UI" FontSize="14">
<DockPanel Margin="18">
<StackPanel DockPanel.Dock="Top" Margin="0,0,0,15">
<TextBlock Text="JTL SHIPPING WORKER" FontSize="27" FontWeight="Bold" Foreground="#17263D"/>
<TextBlock Text="Community Edition | Entwicklungsstand | Keine Buchung oder Druckausgabe" Foreground="#526579"/>
</StackPanel>
<TextBlock x:Name="Message" DockPanel.Dock="Bottom" Margin="0,12,0,0" TextWrapping="Wrap" Foreground="#334155"/>
<TabControl>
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
<TextBlock Text="Lokale und Netzwerkdrucker aus Windows. A4, A5, A6, Thermoformate und Original. Nur Planung; PrintAgent noch nicht angebunden." TextWrapping="Wrap" Margin="0,10"/>
<StackPanel x:Name="PrinterRows"/>
</StackPanel></ScrollViewer></TabItem>
<TabItem Header="System"><StackPanel Margin="20"><TextBlock Text="System" FontSize="24"/><TextBlock Text="Start/Stopp, Aufgabenplanung und Diagnose folgen. Diese GUI steuert noch keinen Worker." TextWrapping="Wrap"/></StackPanel></TabItem>
</TabControl></DockPanel></Window>
'@
$window=[Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new($xaml))
$ui=@{}
foreach($name in @('Message','EnvironmentLabel','Summary','Refresh','Load','Save','Paths','PrinterRows','LayoutMode','StandardPanel','ShippingRoot','ApplyLayout','CreateLayout','LayoutPreview','CheckPaths','CheckWrites','PathIdentity','PathResults')) { $ui[$name]=$window.FindName($name); if($null -eq $ui[$name]){throw "Missing control $name"} }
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
    foreach($control in @($printer,$format,$auto)){[void]$line.Children.Add($control)}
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
if($SmokeTest){$window.Close();Write-Host 'WPF construction passed.';return}
Refresh-Summary
[void]$window.ShowDialog()
