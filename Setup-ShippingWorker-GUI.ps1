# SPDX-License-Identifier: GPL-3.0-only
param([switch]$SmokeTest)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
[xml]$xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="JTL Shipping Worker v1.18 - Einrichtung (Test)" Width="820" Height="760" MinWidth="580" MinHeight="480" WindowStartupLocation="CenterScreen" FontFamily="Segoe UI" FontSize="14">
<ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel Margin="24">
<Border Background="#172D47" CornerRadius="6" Padding="14"><TextBlock Text="JTL SHIPPING WORKER | Einrichtung" Foreground="White" FontSize="24" FontWeight="Bold"/></Border>
<TextBlock Text="Einrichtungsassistent v1.18 - Entwicklungsstand" Margin="0,4,0,20"/>
<TextBlock Text="Installationsart" FontWeight="SemiBold"/>
<ComboBox x:Name="Role" SelectedIndex="2" Margin="0,4,0,12"><ComboBoxItem Content="Einzelplatz"/><ComboBoxItem Content="Server"/><ComboBoxItem Content="Client"/></ComboBox>
<TextBlock x:Name="RoleInfo" TextWrapping="Wrap" Margin="0,0,0,12"/>
<StackPanel x:Name="RootPanel"><TextBlock Text="Separater Versand-Hauptordner"/><TextBox x:Name="Root" Margin="0,4,0,12"/></StackPanel>
<TextBlock Text="Neuer lokaler Programmordner" FontWeight="SemiBold"/><TextBox x:Name="Destination" Margin="0,4,0,8"/>
<CheckBox x:Name="Shortcuts" Content="Desktop- und Startmenü-Verknüpfungen erstellen" Margin="0,0,0,12"/>
<StackPanel x:Name="PrintPanel"><CheckBox x:Name="Print" Content="PDF-Druck einrichten" Margin="0,4"/><CheckBox x:Name="InstallRenderer" Content="Fehlendes SumatraPDF über WinGet installieren (Paket-/Quellbedingungen akzeptieren)" Margin="20,4,0,12" IsEnabled="False"/></StackPanel>
<TextBlock Text="Vorhandene Programme, Konfigurationen, Zugangsdaten und Buchungszustände werden nicht überschrieben. Kein Versandworker und keine Druckaufgabe werden automatisch gestartet." TextWrapping="Wrap" Background="#EEF2F7" Padding="12" Margin="0,0,0,12"/>
<WrapPanel><Button x:Name="Preview" Content="Vorschau prüfen" Padding="14,8" Margin="0,0,8,0"/><Button x:Name="Apply" Content="Testinstallation ausführen" Padding="14,8" Margin="0,0,8,0"/><Button x:Name="OpenInstalled" Content="Installierte GUI öffnen" IsEnabled="False" Padding="14,8" Margin="0,0,8,0"/><Button x:Name="Close" Content="Schließen" Padding="14,8"/></WrapPanel>
<TextBox x:Name="Result" IsReadOnly="True" TextWrapping="Wrap" AcceptsReturn="True" MinHeight="160" VerticalScrollBarVisibility="Auto" Margin="0,16,0,0"/>
</StackPanel></ScrollViewer></Window>
'@
$window=[Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new($xaml))
$ui=@{}
foreach($name in @('Role','RoleInfo','RootPanel','Root','Destination','Shortcuts','PrintPanel','Print','InstallRenderer','Preview','Apply','OpenInstalled','Close','Result')){
    $ui[$name]=$window.FindName($name)
    if(-not $ui[$name]){throw "Missing control: $name"}
}
$ui.Destination.Text=Join-Path $env:LOCALAPPDATA 'Programs\JTL-Shipping-Worker-v1.18-Test'
$ui.Root.Text=Join-Path $env:LOCALAPPDATA 'JTL-Shipping-Worker-SetupTest\Data'
function Set-RoleControls {
    $ui.RoleInfo.Text=switch($ui.Role.SelectedIndex){0{"Einzelplatz: lokaler Versandordner und optionale Druckeinrichtung."};1{"Server: zentrale Ordner und gesperrter Konfigurationsentwurf; kein Client-Druck."};2{"Client: Bedienoberfläche und optionaler PDF-Druck; kein neuer Versandordner."}}
    $ui.RootPanel.Visibility=if($ui.Role.SelectedIndex -eq 2){'Collapsed'}else{'Visible'}
    $ui.PrintPanel.Visibility=if($ui.Role.SelectedIndex -eq 1){'Collapsed'}else{'Visible'}
    $ui.InstallRenderer.IsEnabled=($ui.Print.IsChecked -eq $true)
}
$ui.Role.Add_SelectionChanged({Set-RoleControls})
$ui.Print.Add_Checked({Set-RoleControls})
$ui.Print.Add_Unchecked({$ui.InstallRenderer.IsChecked=$false;Set-RoleControls})
Set-RoleControls
function Invoke-SetupPreview {
    param([switch]$Apply)
    $role=@('Single','Server','Client')[$ui.Role.SelectedIndex]
    $mode=if($role -ne 'Server' -and $ui.Print.IsChecked){'Print'}else{'SaveOnly'}
    $installMissing=($mode -eq 'Print' -and $ui.InstallRenderer.IsChecked -eq $true)
    $setupArgs=@{Role=$role;PrintMode=$mode;InstallMissingRenderer=$installMissing}
    if($role -ne 'Client'){$setupArgs.ShippingRoot=$ui.Root.Text.Trim()}
    $dest=$ui.Destination.Text.Trim()
    if(-not $dest){throw 'Programmordner fehlt.'}
    $program=Join-Path $PSScriptRoot 'Install-ShippingProgram.ps1'
    $setup=Join-Path $PSScriptRoot 'Setup-ShippingWorker.ps1'
    $preview=@(& $program -Destination $dest -Shortcuts:($ui.Shortcuts.IsChecked -eq $true))
    $preview+=@(& $setup @setupArgs)
    $ui.Result.Text=($preview|Format-List|Out-String)
    if(-not $Apply){return}
    if([Windows.MessageBox]::Show("Neue Testinstallation unter $dest erstellen? Keine Versandbuchung und kein Autostart.",'Installation','YesNo','Question') -ne 'Yes'){return}
    $ui.Apply.IsEnabled=$false
    try{
        $log=@(& $program -Destination $dest -Shortcuts:($ui.Shortcuts.IsChecked -eq $true) -Apply *>&1)
        $ui.Result.Text+=([Environment]::NewLine+($log|Out-String))
        $log=@(& (Join-Path $dest 'Setup-ShippingWorker.ps1') @setupArgs -Apply *>&1)
        $ui.Result.Text+=([Environment]::NewLine+($log|Out-String))
        $script:installedGui=Join-Path $dest 'GUI\ShippingWorker-GUI.ps1'
        $ui.OpenInstalled.IsEnabled=$true
    }finally{$ui.Apply.IsEnabled=$true}
    $ui.Result.Text+="`nTestinstallation vorbereitet. GUI im neuen Programmordner öffnen."
}
$ui.Preview.Add_Click({try{Invoke-SetupPreview}catch{$ui.Result.Text=$_.Exception.Message}})
$ui.Apply.Add_Click({try{Invoke-SetupPreview -Apply}catch{$ui.Result.Text="Einrichtung nicht abgeschlossen. Teilinstallation kann vorhanden sein: "+$_.Exception.Message}})
$ui.OpenInstalled.Add_Click({
    try{
        if(-not (Test-Path -LiteralPath $script:installedGui -PathType Leaf)){throw 'Installierte GUI fehlt.'}
        $exe=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        Start-Process -FilePath $exe -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -STA -File "'+$script:installedGui+'"') -WorkingDirectory ([IO.Path]::GetDirectoryName($script:installedGui))
    }catch{$ui.Result.Text=$_.Exception.Message}
})
$ui.Close.Add_Click({$window.Close()})
if($SmokeTest){
    foreach($i in 0..2){$ui.Role.SelectedIndex=$i;Set-RoleControls;$window.UpdateLayout()}
    $window.Close()
    Write-Host 'Setup GUI construction passed.'
    return
}
[void]$window.ShowDialog()
