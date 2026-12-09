# SPDX-License-Identifier: GPL-3.0-only
param([switch]$SmokeTest,[switch]$Bootstrapper)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
[xml]$xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="JTL Shipping Worker v1.19-dev - Einrichtung" Width="820" Height="760" MinWidth="580" MinHeight="480" WindowStartupLocation="CenterScreen" FontFamily="Segoe UI" FontSize="14" Background="#F3F6FA" Foreground="#17263D">
<Window.Resources>
<Style TargetType="Button"><Setter Property="Background" Value="#215B97"/><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="12,7"/><Setter Property="BorderThickness" Value="0"/></Style>
<Style TargetType="TextBox"><Setter Property="Padding" Value="6,4"/><Setter Property="BorderBrush" Value="#D6DEE8"/></Style>
<Style TargetType="ComboBox"><Setter Property="MinHeight" Value="30"/></Style>
</Window.Resources>
<ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel Margin="24">
<Border Background="#172D47" CornerRadius="6" Padding="14"><TextBlock Text="JTL SHIPPING WORKER | Einrichtung" Foreground="White" FontSize="24" FontWeight="Bold"/></Border>
<TextBlock Text="Community Edition | v1.19-dev" Margin="0,4,0,20"/>
<TextBlock Text="Installationsart" FontWeight="SemiBold"/>
<ComboBox x:Name="Role" SelectedIndex="2" Margin="0,4,0,12"><ComboBoxItem Content="Einzelplatz"/><ComboBoxItem Content="Server"/><ComboBoxItem Content="Client"/></ComboBox>
<TextBlock x:Name="RoleInfo" TextWrapping="Wrap" Margin="0,0,0,12"/>
<StackPanel x:Name="RootPanel"><TextBlock Text="Separater Versand-Hauptordner"/><DockPanel Margin="0,4,0,12"><Button x:Name="BrowseRoot" DockPanel.Dock="Right" Content="Ordner wählen" Margin="5,0,0,0"/><TextBox x:Name="Root"/></DockPanel></StackPanel>
<TextBlock Text="Neuer lokaler Programmordner" FontWeight="SemiBold"/><DockPanel Margin="0,4,0,8"><Button x:Name="BrowseDestination" DockPanel.Dock="Right" Content="Ordner wählen" Margin="5,0,0,0"/><TextBox x:Name="Destination"/></DockPanel><TextBlock x:Name="ExistingInfo" TextWrapping="Wrap" Margin="0,0,0,8"/>
<CheckBox x:Name="Shortcuts" Content="Desktop- und Startmenü-Verknüpfungen erstellen" Margin="0,0,0,12"/><CheckBox x:Name="RegisterApp" Content="In Windows unter Installierte Apps registrieren" Margin="0,0,0,12"/>
<StackPanel x:Name="PrintPanel"><CheckBox x:Name="Print" Content="PDF-Druck einrichten" Margin="0,4"/><TextBlock x:Name="RendererInfo" Margin="20,0,0,4" TextWrapping="Wrap"/><CheckBox x:Name="InstallRenderer" Content="Fehlendes SumatraPDF über WinGet installieren (Paket-/Quellbedingungen akzeptieren)" Margin="20,4,0,12" IsEnabled="False"/></StackPanel>
<TextBlock Text="Vorhandene Programme, Konfigurationen, Zugangsdaten und Buchungszustände werden nicht überschrieben. Kein Versandworker und keine Druckaufgabe werden automatisch gestartet." TextWrapping="Wrap" Background="#EEF2F7" Padding="12" Margin="0,0,0,12"/>
<WrapPanel><Button x:Name="Preview" Content="Vorschau prüfen" Padding="14,8" Margin="0,0,8,0"/><Button x:Name="Apply" Content="Installation ausführen" Padding="14,8" Margin="0,0,8,0"/><Button x:Name="OpenInstalled" Content="Installierte GUI öffnen" IsEnabled="False" Padding="14,8" Margin="0,0,8,0"/><Button x:Name="Close" Content="Schließen" Padding="14,8"/></WrapPanel>
<ProgressBar x:Name="Progress" Height="8" Margin="0,8,0,0" Minimum="0" Maximum="3"/><Button x:Name="Maintenance" Content="Vorhandene Installation warten" HorizontalAlignment="Left" Margin="0,8,0,0"/><TextBox x:Name="Result" IsReadOnly="True" TextWrapping="Wrap" AcceptsReturn="True" MinHeight="160" VerticalScrollBarVisibility="Auto" Margin="0,16,0,0"/>
</StackPanel></ScrollViewer></Window>
'@
$window=[Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new($xaml))
# Use the installed package icon for the WPF window; source packages may not have one.
try{
    $iconPath=Join-Path $PSScriptRoot 'ShippingWorker.ico'
    if(Test-Path -LiteralPath $iconPath -PathType Leaf){
        $decoder=[Windows.Media.Imaging.IconBitmapDecoder]::new([uri]$iconPath,[Windows.Media.Imaging.BitmapCreateOptions]::PreservePixelFormat,[Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
        $window.Icon=$decoder.Frames[0]
    }
}catch{Write-Verbose "Window icon unavailable: $($_.Exception.Message)"}

$ui=@{}
foreach($name in @('Role','RoleInfo','RootPanel','Root','Destination','Shortcuts','RegisterApp','PrintPanel','Print','InstallRenderer','Preview','Apply','OpenInstalled','Close','Result','BrowseDestination','BrowseRoot','ExistingInfo','RendererInfo','Progress','Maintenance')){
    $ui[$name]=$window.FindName($name)
    if(-not $ui[$name]){throw "Missing control: $name"}
}
$ui.RegisterApp.IsChecked=[bool]$Bootstrapper
$ui.Destination.Text=Join-Path $env:LOCALAPPDATA 'Programs\JTL-Shipping-Worker-v1.19-Dev'
$ui.Root.Text=Join-Path $env:LOCALAPPDATA 'JTL-Shipping-Worker\Data'
Import-Module (Join-Path $PSScriptRoot 'GUI\ClientPrinting.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'GUI\GuiCore.psm1') -Force
$script:rendererFound=Find-PrintRenderer
$script:offlineRenderer=Join-Path $PSScriptRoot 'SumatraPDF-3.6.1-64.zip'
$script:offlineAvailable=(Test-Path -LiteralPath $script:offlineRenderer -PathType Leaf) -and (Test-Path -LiteralPath (Join-Path $PSScriptRoot 'Install-OfflineRenderer.ps1') -PathType Leaf)
if($script:offlineAvailable){$ui.InstallRenderer.Content='Fehlendes SumatraPDF 3.6.1 aus dem Offline-Paket bereitstellen'}
$ui.RendererInfo.Text=if($script:rendererFound){"SumatraPDF vorhanden: $script:rendererFound"}else{'SumatraPDF nicht erkannt.'}
function Update-Existing {
    $dest=$ui.Destination.Text.Trim()
    $exists=$dest -and (Test-Path -LiteralPath $dest)
    $managed=$exists -and (Test-Path -LiteralPath (Join-Path $dest 'installation.manifest.json') -PathType Leaf)
    $ui.ExistingInfo.Text=if($managed){'Vorhandene verwaltete Installation erkannt. Wartung oder neuen Ordner wählen.'}elseif($exists){'Ordner existiert bereits. Neuen Programmordner wählen.'}else{'Neue Installation; vorhandene Programme bleiben erhalten.'}
    $ui.Apply.IsEnabled=-not $exists
}
function Select-SetupFolder($control){
    Add-Type -AssemblyName System.Windows.Forms
    $dialog=[Windows.Forms.FolderBrowserDialog]::new()
    try{if($dialog.ShowDialog() -eq 'OK'){$control.Text=$dialog.SelectedPath}}finally{$dialog.Dispose()}
}
$ui.BrowseDestination.Add_Click({Select-SetupFolder $ui.Destination})
$ui.BrowseRoot.Add_Click({Select-SetupFolder $ui.Root})
$ui.Destination.Add_TextChanged({Update-Existing})
$ui.Maintenance.Add_Click({
    try{
        $exe=Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
        $scriptPath=Join-Path $PSScriptRoot 'Maintain-ShippingProgram-GUI.ps1'
        Start-Process -FilePath $exe -WindowStyle Hidden -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -STA -File "'+$scriptPath+'"') -Wait:$Bootstrapper
    }catch{$ui.Result.Text=$_.Exception.Message}
})
Update-Existing
function Set-RoleControls {
    $ui.RoleInfo.Text=switch($ui.Role.SelectedIndex){0{"Einzelplatz: lokaler Versandordner und optionale Druckeinrichtung."};1{"Server: zentrale Ordner und gesperrter Konfigurationsentwurf; kein Client-Druck."};2{"Client: Bedienoberfläche und optionaler PDF-Druck; kein neuer Versandordner."}}
    $ui.RootPanel.Visibility=if($ui.Role.SelectedIndex -eq 2){'Collapsed'}else{'Visible'}
    $ui.PrintPanel.Visibility=if($ui.Role.SelectedIndex -eq 1){'Collapsed'}else{'Visible'}
    $ui.InstallRenderer.IsEnabled=($ui.Print.IsChecked -eq $true -and -not $script:rendererFound)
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
    $useOffline=$installMissing -and $script:offlineAvailable
    $setupArgs=@{Role=$role;PrintMode=$mode;InstallMissingRenderer=($installMissing -and -not $useOffline)}
    if($role -ne 'Client'){$setupArgs.ShippingRoot=$ui.Root.Text.Trim()}
    $dest=$ui.Destination.Text.Trim()
    if(-not $dest){throw 'Programmordner fehlt.'}
    $program=Join-Path $PSScriptRoot 'Install-ShippingProgram.ps1'
    $setup=Join-Path $PSScriptRoot 'Setup-ShippingWorker.ps1'
    $programArgs=@{Destination=$dest;Shortcuts=($ui.Shortcuts.IsChecked -eq $true)}
    if($role -ne 'Client'){
        $layout=New-GuiShippingLayout -Root $setupArgs.ShippingRoot
        $programRoot=[IO.Path]::GetFullPath($dest).TrimEnd('\')
        if($layout.Root -ieq $programRoot -or $layout.Root.StartsWith($programRoot+'\',[StringComparison]::OrdinalIgnoreCase) -or $programRoot.StartsWith($layout.Root+'\',[StringComparison]::OrdinalIgnoreCase)){throw 'Programmordner und Versand-Hauptordner müssen getrennt sein.'}
        $setupArgs.DraftId=[guid]::NewGuid().ToString('N')
        $programArgs.InitialDraftPath=Join-Path $layout.Shared.ConfigPath ('config.gui-draft.setup-'+$setupArgs.DraftId+'.json')
    }
    $programPreview=& $program @programArgs
    $setupPreview=& $setup @setupArgs
    $previewRows=[ordered]@{
        'Programmordner'=$programPreview.Destination
        'Programmdateien'=$programPreview.Files
        'Verknüpfungen'=if($programPreview.Shortcuts){'Ja'}else{'Nein'}
        'Installationsart'=@('Einzelplatz','Server','Client')[$ui.Role.SelectedIndex]
        'Versand-Hauptordner'=if($role -eq 'Client'){'Nicht erforderlich'}else{$setupPreview.ShippingRoot}
        'PDF-Druck'=if($mode -eq 'Print'){'Einrichten'}else{'Nur speichern'}
        'PDF-Programm installieren'=if($installMissing){'Ja'}else{'Nein'}
        'Autostart'='Nein'
        'Testdruck'='Nein'
        'Produktivbetrieb'='Nein'
        'Vorschau'='Keine Änderungen vorgenommen'
    }
    $previewLines=@('Einstellung / Wert')
    foreach($name in $previewRows.Keys){$previewLines+=('{0}: {1}' -f $name,$previewRows[$name])}
    $ui.Result.Text=$previewLines -join [Environment]::NewLine
    if($useOffline){$ui.Result.Text+="`nOffline-PDF-Programm: SumatraPDF 3.6.1 x64; SHA-256-Prüfung, keine Überschreibung."}
    if($ui.RegisterApp.IsChecked){$ui.Result.Text+="`nWindows-App-Registrierung (nur aktueller Benutzer). Stilllegung ohne Datenlöschung."}
    if(-not $Apply){return}
    if([Windows.MessageBox]::Show("Neue Installation unter $dest erstellen? Keine Versandbuchung und kein Autostart.",'Installation','YesNo','Question') -ne 'Yes'){return}
    $ui.Apply.IsEnabled=$false;$ui.Progress.Value=1
    try{
        $log=@(& $program @programArgs -Apply *>&1)
        $ui.Result.Text+=([Environment]::NewLine+($log|Out-String))
        if($useOffline){
            $renderer=& (Join-Path $PSScriptRoot 'Install-OfflineRenderer.ps1') -Archive $script:offlineRenderer
            $ui.Result.Text+=([Environment]::NewLine+"Offline-Renderer: $renderer")
        }
        $ui.Progress.Value=2
        $log=@(& (Join-Path $dest 'Setup-ShippingWorker.ps1') @setupArgs -Apply *>&1)
        $ui.Result.Text+=([Environment]::NewLine+($log|Out-String))
        if($ui.RegisterApp.IsChecked){
            $log=@(& (Join-Path $dest 'Windows-ProgramRegistration.ps1') -Action Register -Installation $dest *>&1)
            $ui.Result.Text+=([Environment]::NewLine+($log|Out-String))
        }
        $script:installedGui=Join-Path $dest 'GUI\ShippingWorker-GUI.ps1'
        $ui.OpenInstalled.IsEnabled=$true;$ui.Progress.Value=3
    }finally{Update-Existing}
    $ui.Result.Text+="`nInstallation vorbereitet. GUI im neuen Programmordner öffnen."
}
$ui.Preview.Add_Click({try{Invoke-SetupPreview}catch{$ui.Result.Text=$_.Exception.Message}})
$ui.Apply.Add_Click({try{Invoke-SetupPreview -Apply}catch{$ui.Result.Text="Einrichtung nicht abgeschlossen. Teilinstallation kann vorhanden sein: "+$_.Exception.Message}})
$ui.OpenInstalled.Add_Click({
    try{
        if(-not (Test-Path -LiteralPath $script:installedGui -PathType Leaf)){throw 'Installierte GUI fehlt.'}
        $root=Split-Path (Split-Path $script:installedGui -Parent) -Parent
        $exe=Join-Path $env:SystemRoot 'System32\wscript.exe'
        Start-Process -FilePath $exe -ArgumentList ('"'+(Join-Path $root 'Start-ShippingWorker.vbs')+'"') -WorkingDirectory $root
    }catch{$ui.Result.Text=$_.Exception.Message}
})
$ui.Close.Add_Click({$window.Close()})
if($SmokeTest){
    $fixture=Join-Path ([IO.Path]::GetTempPath()) ('JtlPreview-'+[guid]::NewGuid().ToString('N'))
    $ui.Destination.Text=Join-Path $fixture 'program'
    $ui.Root.Text=Join-Path $fixture 'data'
    foreach($i in 0..2){
        $ui.Role.SelectedIndex=$i;Set-RoleControls;$window.UpdateLayout()
        Invoke-SetupPreview
        if($ui.Result.Text -notmatch '^Einstellung / Wert' -or $ui.Result.Text -notmatch 'Programmordner:' -or $ui.Result.Text -notmatch 'Keine Änderungen vorgenommen' -or (Test-Path -LiteralPath $fixture)){throw 'Setup preview regression failed.'}
    }
    $window.Close()
    Write-Host 'Setup GUI construction passed.'
    return
}
[void]$window.ShowDialog()
