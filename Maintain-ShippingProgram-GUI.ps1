# SPDX-License-Identifier: GPL-3.0-only
param([switch]$SmokeTest)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
[xml]$x=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="JTL Shipping Worker | v1.18 Beta - Wartung" Width="760" Height="580" MinWidth="580" MinHeight="480" WindowStartupLocation="CenterScreen" Background="#F3F6FA" FontFamily="Segoe UI" FontSize="14">
<Window.Resources><Style TargetType="Button"><Setter Property="Background" Value="#215B97"/><Setter Property="Foreground" Value="White"/><Setter Property="BorderThickness" Value="0"/></Style></Window.Resources><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel Margin="20">
<Border Background="#172D47" CornerRadius="6" Padding="12"><TextBlock Text="JTL SHIPPING WORKER | Wartung" FontSize="23" FontWeight="Bold" Foreground="White"/></Border>
<TextBlock Text="Vorhandener Programmordner" Margin="0,12,0,4"/><DockPanel><Button x:Name="BrowseOld" Content="Ordner wählen" DockPanel.Dock="Right" Padding="8,4"/><TextBox x:Name="Old"/></DockPanel>
<TextBlock Text="Aktion" Margin="0,8,0,4"/><ComboBox x:Name="Action" SelectedIndex="0"><ComboBoxItem Content="Installation prüfen"/><ComboBoxItem Content="Update in neuen Ordner"/><ComboBoxItem Content="Installation stilllegen (reversibel)"/><ComboBoxItem Content="Neue Version aktivieren"/></ComboBox>
<StackPanel x:Name="NewPanel"><TextBlock Text="Neuer Programmordner" Margin="0,8,0,4"/><DockPanel><Button x:Name="BrowseNew" Content="Ordner wählen" DockPanel.Dock="Right" Padding="8,4"/><TextBox x:Name="New"/></DockPanel></StackPanel>
<TextBlock Text="Updates werden parallel installiert. Aktivierung schaltet nur Desktop- und Startmenü-Verknüpfungen um, mit Sicherung. Stilllegung benennt den Ordner um; keine Daten werden gelöscht. Aktive Verknüpfungen, Prozesse und Aufgaben müssen zuerst getrennt werden." TextWrapping="Wrap" Margin="0,10"/>
<WrapPanel><Button x:Name="Preview" Content="Prüfen" Padding="12,7" Margin="0,0,8,0"/><Button x:Name="Apply" Content="Ausführen" Padding="12,7" Margin="0,0,8,0"/><Button x:Name="Close" Content="Schließen" Padding="12,7"/></WrapPanel>
<TextBox x:Name="Result" IsReadOnly="True" TextWrapping="Wrap" AcceptsReturn="True" MinHeight="140" VerticalScrollBarVisibility="Auto" Margin="0,10,0,0"/>
</StackPanel></ScrollViewer></Window>
'@
$window=[Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new($x))
# Use the installed package icon for the WPF window; source packages may not have one.
try{
    $iconPath=Join-Path $PSScriptRoot 'ShippingWorker.ico'
    if(Test-Path -LiteralPath $iconPath -PathType Leaf){
        $decoder=[Windows.Media.Imaging.IconBitmapDecoder]::new([uri]$iconPath,[Windows.Media.Imaging.BitmapCreateOptions]::PreservePixelFormat,[Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
        $window.Icon=$decoder.Frames[0]
    }
}catch{Write-Verbose "Window icon unavailable: $($_.Exception.Message)"}

$ui=@{}
foreach($name in @('Old','New','Action','NewPanel','BrowseOld','BrowseNew','Preview','Apply','Close','Result')){$ui[$name]=$window.FindName($name);if(-not $ui[$name]){throw "Missing control: $name"}}
$ui.Old.Text=Join-Path $env:LOCALAPPDATA 'Programs\JTL-Shipping-Worker-v1.18-Test'
$ui.New.Text=Join-Path $env:LOCALAPPDATA 'Programs\JTL-Shipping-Worker-v1.18-Beta'
function Browse-MaintenanceFolder($control){
    Add-Type -AssemblyName System.Windows.Forms
    $d=[Windows.Forms.FolderBrowserDialog]::new()
    try{if($d.ShowDialog() -eq 'OK'){$control.Text=$d.SelectedPath}}finally{$d.Dispose()}
}
function Set-MaintenanceControls{
    $ui.NewPanel.Visibility=if($ui.Action.SelectedIndex -in @(1,3)){'Visible'}else{'Collapsed'}
    $ui.Apply.IsEnabled=$ui.Action.SelectedIndex -gt 0
}
function Invoke-Maintenance([switch]$Apply){
    $action=@('Inspect','Update','Uninstall','Activate')[$ui.Action.SelectedIndex]
    $p=@{Installation=$ui.Old.Text.Trim();Action=$action}
    if($action -in @('Update','Activate')){$p.NewDestination=$ui.New.Text.Trim()}
    $scriptPath=Join-Path $PSScriptRoot 'Maintain-ShippingProgram.ps1'
    $ui.Result.Text=(& $scriptPath @p | Format-List | Out-String)
    if(-not $Apply -or $action -eq 'Inspect'){return}
    if([Windows.MessageBox]::Show("Aktion $action ausführen? Alte Daten bleiben erhalten.",'Wartung','YesNo','Question') -ne 'Yes'){return}
    $ui.Result.Text+=([Environment]::NewLine+(@(& $scriptPath @p -Apply *>&1)|Out-String))
}
$ui.Action.Add_SelectionChanged({Set-MaintenanceControls})
$ui.BrowseOld.Add_Click({Browse-MaintenanceFolder $ui.Old})
$ui.BrowseNew.Add_Click({Browse-MaintenanceFolder $ui.New})
$ui.Preview.Add_Click({try{Invoke-Maintenance}catch{$ui.Result.Text=$_.Exception.Message}})
$ui.Apply.Add_Click({try{Invoke-Maintenance -Apply}catch{$ui.Result.Text=$_.Exception.Message}})
$ui.Close.Add_Click({$window.Close()})
Set-MaintenanceControls
if($SmokeTest){foreach($i in 0..3){$ui.Action.SelectedIndex=$i;$window.UpdateLayout()};$window.Close();Write-Host 'Maintenance GUI construction passed.';return}
[void]$window.ShowDialog()
