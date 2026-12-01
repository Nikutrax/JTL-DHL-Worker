# SPDX-License-Identifier: GPL-3.0-only
param([switch]$SmokeTest)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
Import-Module (Join-Path $PSScriptRoot 'GuiCore.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'GuiOperations.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'GuiPrinting.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'PrintAgent.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'ClientPrinting.psm1') -Force
$repo=Split-Path $PSScriptRoot -Parent
[xml]$xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="JTL Shipping Worker - Community Edition | v1.18 Entwurf" Width="1050" Height="740" MinWidth="780" MinHeight="540" Background="{DynamicResource Canvas}" Foreground="{DynamicResource Ink}" FontFamily="Segoe UI" FontSize="14">
<Window.Resources>
<SolidColorBrush x:Key="Canvas" Color="#F3F6FA"/><SolidColorBrush x:Key="Surface" Color="#FFFFFF"/><SolidColorBrush x:Key="Ink" Color="#17263D"/><SolidColorBrush x:Key="Muted" Color="#526579"/><SolidColorBrush x:Key="Line" Color="#D6DEE8"/><SolidColorBrush x:Key="Accent" Color="#215B97"/>
<Style TargetType="TextBlock"><Setter Property="Foreground" Value="{DynamicResource Ink}"/></Style>
<Style TargetType="Button"><Setter Property="Background" Value="{DynamicResource Accent}"/><Setter Property="Foreground" Value="White"/><Setter Property="BorderThickness" Value="0"/><Setter Property="Padding" Value="12,7"/><Setter Property="MinHeight" Value="32"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border x:Name="ButtonBorder" Background="{TemplateBinding Background}" CornerRadius="5" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" TextElement.Foreground="{TemplateBinding Foreground}"><ContentPresenter.Resources><Style TargetType="TextBlock"><Setter Property="Foreground" Value="White"/></Style></ContentPresenter.Resources></ContentPresenter></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="ButtonBorder" Property="Opacity" Value=".85"/></Trigger><Trigger Property="IsEnabled" Value="False"><Setter TargetName="ButtonBorder" Property="Opacity" Value=".45"/></Trigger><Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="ButtonBorder" Property="BorderBrush" Value="#FBBF24"/><Setter TargetName="ButtonBorder" Property="BorderThickness" Value="2"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
<Style TargetType="TextBox"><Setter Property="Background" Value="{DynamicResource Surface}"/><Setter Property="Foreground" Value="{DynamicResource Ink}"/><Setter Property="BorderBrush" Value="{DynamicResource Line}"/><Setter Property="Padding" Value="7,5"/><Setter Property="MinHeight" Value="30"/></Style>
<Style TargetType="PasswordBox"><Setter Property="Background" Value="{DynamicResource Surface}"/><Setter Property="Foreground" Value="{DynamicResource Ink}"/><Setter Property="BorderBrush" Value="{DynamicResource Line}"/><Setter Property="Padding" Value="7,5"/></Style>
<Style TargetType="ComboBoxItem"><Setter Property="Foreground" Value="{DynamicResource Ink}"/><Setter Property="Background" Value="{DynamicResource Surface}"/><Setter Property="Padding" Value="8,6"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ComboBoxItem"><Border x:Name="ItemBorder" Background="{TemplateBinding Background}" Padding="{TemplateBinding Padding}"><ContentPresenter/></Border><ControlTemplate.Triggers><Trigger Property="IsHighlighted" Value="True"><Setter TargetName="ItemBorder" Property="Background" Value="{DynamicResource Canvas}"/></Trigger><Trigger Property="IsSelected" Value="True"><Setter TargetName="ItemBorder" Property="BorderBrush" Value="{DynamicResource Accent}"/><Setter TargetName="ItemBorder" Property="BorderThickness" Value="1"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
<Style TargetType="ComboBox"><Setter Property="Background" Value="{DynamicResource Surface}"/><Setter Property="Foreground" Value="{DynamicResource Ink}"/><Setter Property="BorderBrush" Value="{DynamicResource Line}"/><Setter Property="MinHeight" Value="32"/><Setter Property="HorizontalContentAlignment" Value="Left"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ComboBox"><Grid><ToggleButton Focusable="False" ClickMode="Press" IsChecked="{Binding IsDropDownOpen,Mode=TwoWay,RelativeSource={RelativeSource TemplatedParent}}" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" Foreground="{TemplateBinding Foreground}"><ToggleButton.Template><ControlTemplate TargetType="ToggleButton"><Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="5"><Path HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,10,0" Data="M 0 0 L 4 4 L 8 0" Stroke="{TemplateBinding Foreground}" StrokeThickness="1.5"/></Border></ControlTemplate></ToggleButton.Template></ToggleButton><ContentPresenter Margin="9,5,28,5" VerticalAlignment="Center" IsHitTestVisible="False" Content="{TemplateBinding SelectionBoxItem}" ContentTemplate="{TemplateBinding SelectionBoxItemTemplate}"/><Popup x:Name="PART_Popup" Placement="Bottom" IsOpen="{TemplateBinding IsDropDownOpen}" AllowsTransparency="True" Focusable="False"><Border Background="{DynamicResource Surface}" BorderBrush="{DynamicResource Line}" BorderThickness="1" CornerRadius="4" MinWidth="{Binding ActualWidth,RelativeSource={RelativeSource TemplatedParent}}"><ScrollViewer MaxHeight="300" VerticalScrollBarVisibility="Auto"><ItemsPresenter/></ScrollViewer></Border></Popup></Grid><ControlTemplate.Triggers><Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value=".55"/></Trigger><Trigger Property="IsKeyboardFocused" Value="True"><Setter Property="BorderBrush" Value="{DynamicResource Accent}"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
<Style TargetType="CheckBox"><Setter Property="Foreground" Value="{DynamicResource Ink}"/></Style>
<Style TargetType="DataGrid"><Setter Property="Background" Value="{DynamicResource Surface}"/><Setter Property="Foreground" Value="{DynamicResource Ink}"/><Setter Property="RowBackground" Value="{DynamicResource Surface}"/><Setter Property="AlternatingRowBackground" Value="{DynamicResource Canvas}"/><Setter Property="BorderBrush" Value="{DynamicResource Line}"/><Setter Property="GridLinesVisibility" Value="Horizontal"/></Style>
<Style TargetType="DataGridColumnHeader"><Setter Property="Background" Value="{DynamicResource Canvas}"/><Setter Property="Foreground" Value="{DynamicResource Ink}"/><Setter Property="Padding" Value="8,6"/></Style>
<Style TargetType="TabItem"><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="14,12"/><Setter Property="HorizontalContentAlignment" Value="Stretch"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="TabItem"><Border x:Name="NavBorder" Background="Transparent" CornerRadius="5" Margin="4,3" Padding="{TemplateBinding Padding}"><ContentPresenter ContentSource="Header" RecognizesAccessKey="True" TextElement.Foreground="White"><ContentPresenter.Resources><Style TargetType="TextBlock"><Setter Property="Foreground" Value="White"/></Style></ContentPresenter.Resources></ContentPresenter></Border><ControlTemplate.Triggers><Trigger Property="IsSelected" Value="True"><Setter TargetName="NavBorder" Property="Background" Value="#345579"/></Trigger><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="NavBorder" Property="Background" Value="#294765"/></Trigger><Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="NavBorder" Property="BorderBrush" Value="#FBBF24"/><Setter TargetName="NavBorder" Property="BorderThickness" Value="1"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
<Style TargetType="TabControl"><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="TabControl"><Grid><Grid.ColumnDefinitions><ColumnDefinition Width="190"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions><Border Background="#172B44" CornerRadius="8" Padding="6"><TabPanel IsItemsHost="True" KeyboardNavigation.TabIndex="1"/></Border><Border Grid.Column="1" Background="{DynamicResource Surface}" BorderBrush="{DynamicResource Line}" BorderThickness="1" CornerRadius="8" Margin="12,0,0,0"><ContentPresenter x:Name="PART_SelectedContentHost" ContentSource="SelectedContent"/></Border></Grid></ControlTemplate></Setter.Value></Setter></Style>
<Style x:Key="MetricCard" TargetType="Border"><Setter Property="Background" Value="{DynamicResource Canvas}"/><Setter Property="BorderBrush" Value="{DynamicResource Line}"/><Setter Property="BorderThickness" Value="1"/><Setter Property="CornerRadius" Value="8"/><Setter Property="Padding" Value="14"/><Setter Property="Margin" Value="0,0,8,8"/></Style>
</Window.Resources>
<Window.Icon><DrawingImage><DrawingImage.Drawing><DrawingGroup><GeometryDrawing Brush="#172B44" Geometry="M 0,0 L 32,0 32,32 0,32 Z"/><GeometryDrawing Brush="#FFFFFF" Geometry="M 5,10 L 16,5 27,10 27,23 16,28 5,23 Z"/><GeometryDrawing Brush="#215B97" Geometry="M 7,12 L 15,16 15,25 7,21 Z M 17,16 L 25,12 25,21 17,25 Z"/></DrawingGroup></DrawingImage.Drawing></DrawingImage></Window.Icon><DockPanel Margin="18">
<StackPanel DockPanel.Dock="Top" Margin="0,0,0,15">
<CheckBox x:Name="DarkMode" Content="Dark Mode" HorizontalAlignment="Right"/><TextBlock Text="JTL SHIPPING WORKER" FontSize="27" FontWeight="Bold" Foreground="{DynamicResource Ink}"/>
<TextBlock Text="Community Edition | Entwicklungsstand | Keine Buchung | Testdruck nur nach Freigabe" Foreground="{DynamicResource Muted}"/>
</StackPanel>
<TextBlock x:Name="Message" DockPanel.Dock="Bottom" Margin="0,12,0,0" TextWrapping="Wrap" Foreground="{DynamicResource Ink}"/>
<TabControl x:Name="MainTabs" TabStripPlacement="Left">
<TabItem Header="Übersicht"><StackPanel Margin="20">
<TextBlock Text="Versandstatus" FontSize="24" FontWeight="SemiBold"/>
<TextBlock x:Name="EnvironmentLabel" Margin="0,12,0,8"/>
<UniformGrid Columns="2" Margin="0,8,0,6">
<Border Style="{StaticResource MetricCard}"><StackPanel><TextBlock Text="Heute bereitgestellt" Foreground="{DynamicResource Muted}"/><TextBlock x:Name="MetricToday" Text="&#8211;" FontSize="32" FontWeight="SemiBold"/></StackPanel></Border>
<Border Style="{StaticResource MetricCard}"><StackPanel><TextBlock Text="JTL-Import unbest&#228;tigt" Foreground="{DynamicResource Muted}"/><TextBlock x:Name="MetricPending" Text="&#8211;" FontSize="32" FontWeight="SemiBold"/></StackPanel></Border>
<Border Style="{StaticResource MetricCard}"><StackPanel><TextBlock Text="Zur Pr&#252;fung" Foreground="{DynamicResource Muted}"/><TextBlock x:Name="MetricReview" Text="&#8211;" FontSize="32" FontWeight="SemiBold"/></StackPanel></Border>
<Border Style="{StaticResource MetricCard}"><StackPanel><TextBlock Text="Nicht lesbar" Foreground="{DynamicResource Muted}"/><TextBlock x:Name="MetricUnreadable" Text="&#8211;" FontSize="32" FontWeight="SemiBold"/></StackPanel></Border>
</UniformGrid><TextBlock x:Name="Summary" TextWrapping="Wrap" Margin="0,8,0,12"/>
<CheckBox x:Name="AutoRefresh" Content="Automatisch alle 30 Sekunden aktualisieren (optional)" Margin="0,0,0,10"/>
<TextBlock x:Name="LastRefresh" Foreground="{DynamicResource Muted}" Margin="0,0,0,8"/>
<Button x:Name="Refresh" Content="Statusdateien aktualisieren" HorizontalAlignment="Left" Padding="12,6"/>
<TextBlock Text="CSV bereitgestellt ist keine bestätigte JTL-Übernahme. Prozesskandidaten und Aufgabenstatus im Bereich System." TextWrapping="Wrap" Margin="0,16,0,0"/>
</StackPanel></TabItem>
<TabItem Header="JTL / Pfade"><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel Margin="20">
<TextBlock Text="Konfiguration" FontSize="24" FontWeight="SemiBold"/>
<WrapPanel Margin="0,10"><Button x:Name="Load" Content="Bestehende JSON laden" Padding="10,5" Margin="0,0,8,0"/><Button x:Name="Save" Content="Gesperrten Entwurf speichern" Padding="10,5"/></WrapPanel>
<TextBlock Text="Ordnerstruktur" FontSize="18" FontWeight="SemiBold" Margin="0,10,0,5"/>
<ComboBox x:Name="LayoutMode" SelectedIndex="0" Margin="0,0,0,8"><ComboBoxItem Content="Standard - gemeinsamer Hauptordner"/><ComboBoxItem Content="Expertenmodus - individuelle Pfade"/></ComboBox>
<StackPanel x:Name="StandardPanel">
<TextBlock Text="Hauptordner (lokal oder UNC)"/>
<TextBox x:Name="ShippingRoot" Text="C:\JTL-Shipping" Margin="0,4,0,6"/>
<WrapPanel><Button x:Name="ApplyLayout" Content="Pfade übernehmen" Padding="10,5" Margin="0,0,8,0"/><Button x:Name="CreateLayout" Content="Ordner anlegen" Padding="10,5"/></WrapPanel>
<TextBlock x:Name="LayoutPreview" TextWrapping="Wrap" Margin="0,8,0,12" Foreground="{DynamicResource Muted}"/>
</StackPanel>
<StackPanel x:Name="Paths"/>
<WrapPanel Margin="0,10,0,6"><Button x:Name="CheckPaths" Content="Erreichbarkeit prüfen" Padding="10,5" Margin="0,0,8,0"/><Button x:Name="CheckWrites" Content="Schreibrechte prüfen" Padding="10,5"/></WrapPanel>
<TextBlock x:Name="PathIdentity" TextWrapping="Wrap" Foreground="{DynamicResource Muted}"/>
<TextBox x:Name="PathResults" IsReadOnly="True" TextWrapping="Wrap" AcceptsReturn="True" MinHeight="90" MaxHeight="240" VerticalScrollBarVisibility="Auto" Margin="0,5,0,10"/>
<TextBlock Text="Nur neue Sandbox-Entwürfe. Keine vorhandene Konfiguration wird überschrieben." TextWrapping="Wrap" Margin="0,10"/>
</StackPanel></ScrollViewer></TabItem>
<TabItem Header="Versanddienstleister"><StackPanel Margin="20"><Border Background="#FFCC00" CornerRadius="6" Padding="14" Margin="0,0,0,8"><TextBlock Text="DHL" Foreground="#BA0C2F" FontSize="27" FontWeight="Bold"/></Border><TextBlock Text="Bestehender Worker bleibt unabhängig. Zugangsdaten-Einrichtung folgt." TextWrapping="Wrap"/><Border Background="#162A7B" CornerRadius="6" Padding="14" Margin="0,20,0,8"><TextBlock Text="GLS" Foreground="White" FontSize="27" FontWeight="Bold"/></Border><TextBlock Text="Gesperrt bis zur API-Abnahme."/></StackPanel></TabItem>
<TabItem Header="Drucker"><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel Margin="20">
<TextBlock Text="Druckerzuordnung je Versandprodukt" FontSize="23" FontWeight="SemiBold"/>
<TextBlock Text="Lokale und Netzwerkdrucker aus Windows. A4, A5, A6, Thermoformate und Original. PDF bleibt immer gespeichert. Druckwarteschlange separat; automatische Worker-Anbindung noch gesperrt." TextWrapping="Wrap" Margin="0,10"/>
<StackPanel x:Name="PrinterRows"/><TextBlock Text="Testdruck ohne Versandbarcode. Papierformat muss vom Treiber angeboten werden." TextWrapping="Wrap" Margin="0,10"/>
</StackPanel></ScrollViewer></TabItem>
<TabItem Header="Druckwarteschlange"><DockPanel Margin="15"><StackPanel DockPanel.Dock="Top"><TextBlock Text="PDF-Druckwarteschlange" FontSize="22"/><TextBlock Text="Lokale oder zentrale PDF-Warteschlange. Keine Versandbuchung. Freigabe und Client-Zuordnung erforderlich." TextWrapping="Wrap" Margin="0,6"/><TextBlock Text="Pfad zu vertrauenswürdiger SumatraPDF.exe"/><TextBox x:Name="PrintRenderer" Margin="0,4"/><CheckBox x:Name="SharedQueue" Content="Zentrale NAS-Warteschlange verwenden" Margin="0,5"/><TextBlock Text="UNC-Pfad (nur dedizierter Druckordner)"/><TextBox x:Name="SharedPath" Margin="0,4"/><TextBlock Text="Eindeutige Client-ID"/><TextBox x:Name="PrintClientId" Margin="0,4"/><WrapPanel><Button x:Name="BrowseRenderer" Content="Renderer auswählen" Margin="0,0,8,0"/><Button x:Name="SaveClient" Content="Client-Druckprofile speichern"/></WrapPanel><WrapPanel Margin="0,8"><Button x:Name="QueueRefresh" Content="Aktualisieren" Margin="0,0,8,0"/><Button x:Name="QueueSubmit" Content="Warteschlange übergeben"/></WrapPanel><TextBlock x:Name="QueueInfo" TextWrapping="Wrap" Margin="0,5"/></StackPanel><DataGrid x:Name="QueueGrid" IsReadOnly="True" AutoGenerateColumns="True" CanUserAddRows="False"/></DockPanel></TabItem><TabItem Header="Sendungen"><DockPanel Margin="15"><StackPanel DockPanel.Dock="Top">
<WrapPanel><Button x:Name="ReadShipments" Content="Sendungen laden" Padding="10,5"/><Button x:Name="ReviewOnly" Content="Nur Prüffälle" Padding="10,5" Margin="6,0"/><TextBox x:Name="SearchShipments" Width="180" Margin="6,0"/><Button x:Name="SearchButton" Content="Suchen" Padding="10,5"/></WrapPanel>
<TextBlock x:Name="Statistics" Margin="0,10" TextWrapping="Wrap"/>
</StackPanel><StackPanel DockPanel.Dock="Bottom"><TextBlock x:Name="RecoveryHint" Margin="0,8" TextWrapping="Wrap"/><WrapPanel><Button x:Name="CopyTracking" Content="Tracking kopieren" Padding="10,5"/><Button x:Name="ReviewExport" Content="Recovery-Prüfdatei exportieren" Padding="10,5" Margin="6,0"/><Button x:Name="QueueLabel" Content="PDF in Druckwarteschlange" Margin="6,0"/><Button x:Name="OpenLabel" Content="Etikett ansehen / manuell nachdrucken" Padding="10,5"/></WrapPanel></StackPanel>
<DataGrid x:Name="ShipmentGrid" IsReadOnly="True" AutoGenerateColumns="False" SelectionMode="Single" CanUserAddRows="False"><DataGrid.Columns><DataGridTextColumn Header="Paket" Binding="{Binding Paket}"/><DataGridTextColumn Header="Carrier" Binding="{Binding Carrier}"/><DataGridTextColumn Header="Produkt" Binding="{Binding Produkt}"/><DataGridTextColumn Header="Status" Binding="{Binding Status}" Width="*"/><DataGridTextColumn Header="Tracking" Binding="{Binding Tracking}"/><DataGridTextColumn Header="Datum" Binding="{Binding Datum}"/></DataGrid.Columns></DataGrid>
</DockPanel></TabItem>
<TabItem Header="Zugangsdaten"><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel Margin="20"><TextBlock Text="Windows DPAPI" FontSize="24"/><TextBlock Text="Nur neue Dateien. An Windows-Konto und Rechner gebunden. Keine API-Aufrufe." TextWrapping="Wrap" Margin="0,8"/><ComboBox x:Name="CredentialCarrier" SelectedIndex="0"><ComboBoxItem Content="DHL Production"/><ComboBoxItem Content="GLS Sandbox"/></ComboBox>
<TextBlock Text="API Key / Client-ID" Margin="0,8,0,0"/><PasswordBox x:Name="CredId"/><TextBlock Text="API Secret / Client-Secret"/><PasswordBox x:Name="CredSecret"/><TextBlock Text="DHL Benutzername"/><PasswordBox x:Name="CredUser"/><TextBlock Text="DHL Passwort"/><PasswordBox x:Name="CredPassword"/><Button x:Name="SaveCredential" Content="Neue verschlüsselte Datei speichern" HorizontalAlignment="Left" Margin="0,12" Padding="10,5"/></StackPanel></ScrollViewer></TabItem>
<TabItem Header="System"><DockPanel Margin="15"><StackPanel DockPanel.Dock="Top"><TextBlock Text="Windows-Aufgabenplanung und Prozesse" FontSize="22"/><Button x:Name="ReadTasks" Content="Status aktualisieren" HorizontalAlignment="Left" Padding="10,5" Margin="0,8"/><TextBlock x:Name="ProcessSummary" TextWrapping="Wrap"/><TextBlock Text="Nur beobachtete Kandidaten. Keine automatische Start-/Stopp-Freigabe." TextWrapping="Wrap" Margin="0,8"/></StackPanel><StackPanel DockPanel.Dock="Bottom"><Button x:Name="OpenScheduler" Content="Windows-Aufgabenplanung öffnen" HorizontalAlignment="Left" Padding="10,5" Margin="0,8"/><Button x:Name="CheckRelease" Content="Stabiles Release prüfen" HorizontalAlignment="Left" Padding="10,5" Margin="0,6"/><TextBlock x:Name="ReleaseInfo" TextWrapping="Wrap"/><Button x:Name="OpenReleases" Content="GitHub Releases öffnen" HorizontalAlignment="Left" Padding="10,5"/></StackPanel><DataGrid x:Name="TaskGrid" IsReadOnly="True" AutoGenerateColumns="True" CanUserAddRows="False"/></DockPanel></TabItem>
</TabControl></DockPanel></Window>
'@
$window=[Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new($xaml))
$ui=@{}
foreach($name in @('Message','EnvironmentLabel','Summary','Refresh','Load','Save','Paths','PrinterRows','LayoutMode','StandardPanel','ShippingRoot','ApplyLayout','CreateLayout','LayoutPreview','CheckPaths','CheckWrites','PathIdentity','PathResults','DarkMode','MainTabs','ReadShipments','ReviewOnly','SearchShipments','SearchButton','Statistics','RecoveryHint','CopyTracking','ReviewExport','OpenLabel','ShipmentGrid','CredentialCarrier','CredId','CredSecret','CredUser','CredPassword','SaveCredential','ReadTasks','ProcessSummary','OpenScheduler','OpenReleases','CheckRelease','ReleaseInfo','TaskGrid','MetricToday','MetricPending','MetricReview','MetricUnreadable','AutoRefresh','LastRefresh','PrintRenderer','QueueRefresh','QueueSubmit','QueueInfo','QueueGrid','QueueLabel','BrowseRenderer','SaveClient','SharedQueue','SharedPath','PrintClientId')) { $ui[$name]=$window.FindName($name); if($null -eq $ui[$name]){throw "Missing control $name"} }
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
    if($standard){try{[void](Apply-StandardLayout)}catch{$ui.Message.Text='Hauptordner prüfen.'}}
})
$ui.ApplyLayout.Add_Click({
    try{[void](Apply-StandardLayout);$ui.Message.Text='Standardpfade uebernommen. Keine Ordner erstellt.';Refresh-Summary}
    catch{$ui.Message.Text='Hauptordner ungültig.'}
})
$ui.CreateLayout.Add_Click({
    try{
        $plan=Apply-StandardLayout
        $answer=[Windows.MessageBox]::Show("Ordner unter $($plan.Root) anlegen? Keine Dateien werden verschoben oder gelöscht.",'Ordnerstruktur','YesNo','Question')
        if($answer -eq 'Yes'){[void](New-GuiLayoutDirectories -Root $plan.Root);$ui.Message.Text='Ordner angelegt bzw. bereits vorhanden. Keine Migration ausgeführt.'}
    }catch{$ui.Message.Text='Ordneranlage fehlgeschlagen. Berechtigungen und Pfade prüfen; Teilordner können bereits existieren.'}
})
[void](Apply-StandardLayout)
foreach($key in (Get-GuiPathFields)){$boxes[$key].IsReadOnly=$true}
$ui.PathIdentity.Text="Prüfung im aktuellen Windows-Konto: $([Security.Principal.WindowsIdentity]::GetCurrent().Name). Nicht automatisch das Worker-Konto."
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
    }catch{$ui.PathResults.Text="Prüfung nicht möglich: $($_.Exception.Message)"}
}
$ui.CheckPaths.Add_Click({Invoke-PathDiagnostics})
$ui.CheckWrites.Add_Click({
    if([Windows.MessageBox]::Show('In den gewählten Ordnern jeweils eine eigene TMP-Testdatei erstellen, lesen und entfernen? Keine Versanddateien werden angefasst.','Schreibprobe','YesNo','Question') -eq 'Yes'){Invoke-PathDiagnostics -WriteProbe}
})
$printRows=@{}
$printers=@()
try { $printers+=@(Get-CimInstance Win32_Printer -ErrorAction Stop|Select-Object -ExpandProperty Name|Sort-Object -Unique) } catch {}
foreach($product in @('DHL Paket DE','DHL Kleinpaket','DHL Paket EU','DHL Warenpost International','DHL Retoure','GLS Paket (gesperrt)','GLS Retoure (gesperrt)')) {
    if($product -in @('DHL Paket DE','GLS Paket (gesperrt)')){
        $heading=[Windows.Controls.Border]::new();$heading.CornerRadius=[Windows.CornerRadius]::new(5);$heading.Padding=[Windows.Thickness]::new(12,6,12,6);$heading.Margin=[Windows.Thickness]::new(0,8,0,8)
        $brand=[Windows.Controls.TextBlock]::new();$brand.FontSize=20;$brand.FontWeight=[Windows.FontWeights]::Bold
        $converter=[Windows.Media.BrushConverter]::new()
        if($product.StartsWith('DHL')){$brand.Text='DHL';$heading.Background=$converter.ConvertFromString('#FFCC00');$brand.Foreground=$converter.ConvertFromString('#BA0C2F')}else{$brand.Text='GLS - gesperrt';$heading.Background=$converter.ConvertFromString('#162A7B');$brand.Foreground=[Windows.Media.Brushes]::White}
        $heading.Child=$brand;[void]$ui.PrinterRows.Children.Add($heading)
    }
    $card=[Windows.Controls.Border]::new();$card.SetResourceReference([Windows.Controls.Border]::BackgroundProperty,'Canvas');$card.SetResourceReference([Windows.Controls.Border]::BorderBrushProperty,'Line');$card.BorderThickness=[Windows.Thickness]::new(1);$card.CornerRadius=[Windows.CornerRadius]::new(6);$card.Padding=[Windows.Thickness]::new(10);$card.Margin=[Windows.Thickness]::new(0,0,0,6)
    $body=[Windows.Controls.StackPanel]::new();$card.Child=$body
    $label=[Windows.Controls.TextBlock]::new();$label.Text=$product;$label.FontWeight=[Windows.FontWeights]::SemiBold
    $mode=[Windows.Controls.ComboBox]::new();$mode.HorizontalAlignment='Stretch';$mode.Margin=[Windows.Thickness]::new(0,4,0,0);$mode.ItemsSource=@('Nur PDF speichern','PDF speichern und automatisch drucken','PDF speichern und manuell drucken');$mode.SelectedIndex=0
    $details=[Windows.Controls.StackPanel]::new();$details.Margin=[Windows.Thickness]::new(0,7,0,0);$details.Visibility='Collapsed'
    $printerLabel=[Windows.Controls.TextBlock]::new();$printerLabel.Text='Drucker'
    $printer=[Windows.Controls.ComboBox]::new();$printer.HorizontalAlignment='Stretch';$printer.Margin=[Windows.Thickness]::new(0,3,0,3);$printer.ItemsSource=$printers;$printer.SelectedIndex=-1
    $fullName=[Windows.Controls.TextBlock]::new();$fullName.TextWrapping='Wrap';$fullName.FontSize=12;$fullName.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty,'Muted');$fullName.Text='Bitte Drucker auswählen.'
    $printer.Tag=$fullName
    $printer.Add_SelectionChanged({param($sender,$eventArgs) $name=[string]$sender.SelectedItem;$sender.ToolTip=$name;$sender.Tag.Name.Text=if($name){$name}else{'Bitte Drucker auswählen.'}})
    $line=[Windows.Controls.WrapPanel]::new();$line.Margin=[Windows.Thickness]::new(0,6,0,0)
    $format=[Windows.Controls.ComboBox]::new();$format.Width=155;$format.Margin=[Windows.Thickness]::new(0,0,8,0);$format.ItemsSource=@('Original','A4','A5','A6','100 x 150 mm','102 x 152 mm');$format.SelectedIndex=0
    $test=[Windows.Controls.Button]::new();$test.Content='Testdruck';$test.Padding=[Windows.Thickness]::new(10,5,10,5)
    $source=[Windows.Controls.ComboBox]::new();$source.ItemsSource=@('Default');$source.SelectedIndex=0
    $scale=[Windows.Controls.ComboBox]::new();$scale.ItemsSource=@('noscale','fit','shrink');$scale.SelectedIndex=0
    $printer.Tag=@{Name=$fullName;Format=$format;Source=$source}
    $printer.Add_SelectionChanged({param($sender,$eventArgs)
        try{
            $name=[string]$sender.SelectedItem
            $sender.Tag.Format.ItemsSource=@('Original');$sender.Tag.Format.SelectedIndex=0
            $sender.Tag.Source.ItemsSource=@('Default');$sender.Tag.Source.SelectedIndex=0
            if($name){
                $profile=Get-ClientPrinterProfile $name
                $sender.Tag.Format.ItemsSource=@('Original')+@($profile.Papers|ForEach-Object Name|Sort-Object -Unique)
                $sender.Tag.Source.ItemsSource=@('Default')+@($profile.Sources|ForEach-Object Name|Sort-Object -Unique)
                $sender.Tag.Format.SelectedIndex=0;$sender.Tag.Source.SelectedIndex=0
            }
        }catch{$ui.Message.Text='Druckerprofil nicht lesbar.'}
    })
    $test.Content='PDF-Testdruck'
    $test.Tag=@{Printer=$printer;Format=$format;Source=$source;Scale=$scale}
    $test.Add_Click({param($sender,$eventArgs)
        try{
            $p=[string]$sender.Tag.Printer.SelectedItem;$f=[string]$sender.Tag.Format.SelectedItem
            $profile=Get-ClientPrinterProfile $p
            $name=if($f -ceq 'Original'){$profile.DefaultPaper}else{$f}
            $size=@($profile.Papers|Where-Object Name -CEQ $name)
            if($size.Count -ne 1){throw 'Paper not unique.'}
            if([Windows.MessageBox]::Show("PDF-Testseite an $p ($name) senden? Kein Versandlabel.",'Testdruck','YesNo','Question') -eq 'Yes'){
                $tmp=Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N')+'.pdf')
                try{
                    [void](New-ClientTestPdf -Path $tmp -WidthMm ($size[0].Width*0.254) -HeightMm ($size[0].Height*0.254))
                    $q=Join-Path ([IO.Path]::GetTempPath()) ('JTL-PrintTest-'+[guid]::NewGuid().ToString('N'))
                    [void](New-PrintQueueJob -QueuePath $q -PdfPath $tmp -PrinterName $p -Reference 'TEST' -PaperFormat $f -PaperSource ([string]$sender.Tag.Source.SelectedItem) -Scaling ([string]$sender.Tag.Scale.SelectedItem))
                    $result=@(Invoke-PrintQueue -QueuePath $q -SumatraPath $ui.PrintRenderer.Text -Submit)
                    $ui.Message.Text="PDF-Teststatus: $($result[0].Status); physischer Druck nicht bestaetigt."
                }finally{if(Test-Path -LiteralPath $tmp){Remove-Item -LiteralPath $tmp -Force}}
            }
        }catch{$ui.Message.Text="PDF-Test fehlgeschlagen: $($_.Exception.Message)"}
    })
    $mode.Tag=$details
    $mode.Add_SelectionChanged({param($sender,$eventArgs) $sender.Tag.Visibility=if($sender.SelectedIndex -gt 0){'Visible'}else{'Collapsed'}})
    foreach($control in @($format,$test)){[void]$line.Children.Add($control)}
    $paperLabel=[Windows.Controls.TextBlock]::new();$paperLabel.Text='Papierformat'
    $sourceLabel=[Windows.Controls.TextBlock]::new();$sourceLabel.Text='Papierzufuhr'
    $scaleLabel=[Windows.Controls.TextBlock]::new();$scaleLabel.Text='Skalierung'
    foreach($control in @($printerLabel,$printer,$fullName,$paperLabel,$line,$sourceLabel,$source,$scaleLabel,$scale)){[void]$details.Children.Add($control)}
    foreach($control in @($label,$mode,$details)){[void]$body.Children.Add($control)}
    $printRows[$product]=@{Printer=$printer;Format=$format;Mode=$mode;Test=$test;Details=$details;Source=$source;Scale=$scale}
    [void]$ui.PrinterRows.Children.Add($card)
}
function Refresh-Summary {
    foreach($key in @('MetricToday','MetricPending','MetricReview','MetricUnreadable')){$ui[$key].Text=[string][char]0x2013}
    try {
        $ui.EnvironmentLabel.Text="Umgebung aus geladener Konfiguration: $($script:config.Environment)"
        $s=Get-GuiShipmentSummary -StatePath $boxes.StatePath.Text -Environment $script:config.Environment
        if($s.Available){$ui.MetricToday.Text=[string]$s.Today;$ui.MetricPending.Text=[string]$s.Unconfirmed;$ui.MetricReview.Text=[string]$s.Review;$ui.MetricUnreadable.Text=[string]$s.Unreadable}
        $ui.Summary.Text=if($s.Available){"Heute bereitgestellt (Buchungsdatum): $($s.Today)`nJTL-Import unbestätigt (alle): $($s.Unconfirmed)`nAndere Status zur Prüfung: $($s.Review)`nNicht lesbar: $($s.Unreadable)"}else{'Keine Statusablage gefunden. Keine Versandstatistik verfügbar.'}
    } catch { $ui.Summary.Text='Statusablage nicht lesbar.' }
    finally{$ui.LastRefresh.Text='Letzte Abfrage: '+(Get-Date -Format 'HH:mm:ss')}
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
                $r=$printRows[$product];$r.Printer.SelectedIndex=-1;$r.Format.SelectedIndex=0;$r.Mode.SelectedIndex=0
                if($candidate.PSObject.Properties['GuiPrintPlan']){
                    $plan=@($candidate.GuiPrintPlan|Where-Object {$_.Product -ceq $product})
                    if($plan.Count -eq 1){
                        if($printers -ccontains [string]$plan[0].PrinterName){$r.Printer.SelectedItem=[string]$plan[0].PrinterName}else{$r.Printer.SelectedIndex=-1}
                        $paperName=[string]$plan[0].PaperFormat
                        if($r.Format.ItemsSource -ccontains $paperName){$r.Format.SelectedItem=$paperName}else{if($paperName -ne 'Original'){$ui.Message.Text='Altes Papierformat bitte neu auswaehlen.'}}
                        if($plan[0].PSObject.Properties['PaperSource'] -and $r.Source.ItemsSource -ccontains [string]$plan[0].PaperSource){$r.Source.SelectedItem=[string]$plan[0].PaperSource}
                        if($plan[0].PSObject.Properties['Scaling'] -and $r.Scale.ItemsSource -ccontains [string]$plan[0].Scaling){$r.Scale.SelectedItem=[string]$plan[0].Scaling}
                        $r.Mode.SelectedIndex=Get-GuiPrintModeIndex -Plan $plan[0]
                    }
                }
            }
            $ui.Message.Text='Konfiguration geladen, Original unverändert.';Refresh-Summary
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
            New-GuiPrintRoute -Product $product -ModeIndex $r.Mode.SelectedIndex -PrinterName ([string]$r.Printer.SelectedItem) -PaperFormat ([string]$r.Format.SelectedItem) -PaperSource ([string]$r.Source.SelectedItem) -Scaling ([string]$r.Scale.SelectedItem)
        })
        $candidate|Add-Member -NotePropertyName GuiPrintPlan -NotePropertyValue $routes -Force
        $d=[Microsoft.Win32.SaveFileDialog]::new();$d.Filter='JSON (*.json)|*.json';$d.FileName="config.gui-draft.$([guid]::NewGuid().ToString('N')).json"
        if($d.ShowDialog() -eq $true){Save-GuiDraft -Config $candidate -Path $d.FileName;$ui.Message.Text='Gesperrter Entwurf gespeichert. Keine laufende Konfiguration geändert.'}
    } catch {$ui.Message.Text='Speichern nicht möglich. Pfade, Druckerauswahl und neuen Entwurfsdateinamen prüfen.'}
})

$script:localQueuePath=Join-Path $env:LOCALAPPDATA 'JTL-Shipping-Worker\PrintQueue'
$script:queuePath=$script:localQueuePath
$script:printClient=''
$ui.PrintClientId.Text=$env:COMPUTERNAME
function Get-QueueSelection {
    if($ui.SharedQueue.IsChecked){
        $path=$ui.SharedPath.Text.Trim();$client=$ui.PrintClientId.Text.Trim()
        if($path -notmatch '^\\\\[^\\]+\\[^\\]+\\[^\\]+' -or $path -match '(^|\\)\.\.?($|\\)' -or $path.StartsWith('\\?\') -or $path.StartsWith('\\.\')){throw 'Dedizierten UNC-Unterordner angeben.'}
        if($client -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,62}
$script:clientSettings=Join-Path $env:LOCALAPPDATA 'JTL-Shipping-Worker\client-print.json'
$ui.PrintRenderer.Text=Find-PrintRenderer
$ui.BrowseRenderer.Add_Click({
    $d=[Microsoft.Win32.OpenFileDialog]::new();$d.Filter='SumatraPDF|SumatraPDF.exe'
    if($d.ShowDialog() -eq $true){$ui.PrintRenderer.Text=$d.FileName}
})
$ui.SaveClient.Add_Click({
    try{
        Set-QueueSelection
        $profiles=@(foreach($key in $printRows.Keys){$r=$printRows[$key];[pscustomobject]@{Product=$key;Mode=$r.Mode.SelectedIndex;Printer=[string]$r.Printer.SelectedItem;Paper=[string]$r.Format.SelectedItem;Source=[string]$r.Source.SelectedItem;Scaling=[string]$r.Scale.SelectedItem}})
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($script:clientSettings))
        $tmp=$script:clientSettings+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
        [IO.File]::WriteAllText($tmp,(@{Renderer=$ui.PrintRenderer.Text;Profiles=$profiles;Shared=[bool]$ui.SharedQueue.IsChecked;QueuePath=$script:queuePath;Client=$script:printClient}|ConvertTo-Json -Depth 5),[Text.Encoding]::UTF8)
        if(Test-Path -LiteralPath $script:clientSettings){[IO.File]::Replace($tmp,$script:clientSettings,$null)}else{[IO.File]::Move($tmp,$script:clientSettings)}
        $ui.Message.Text='Lokale Client-Druckprofile gespeichert.'
    }catch{$ui.Message.Text='Client-Druckprofile nicht gespeichert.'}
})
if(-not $SmokeTest -and (Test-Path -LiteralPath $script:clientSettings)){
    try{
        $saved=Get-Content -LiteralPath $script:clientSettings -Raw -Encoding UTF8|ConvertFrom-Json
        if(Test-Path -LiteralPath $saved.Renderer -PathType Leaf){$ui.PrintRenderer.Text=$saved.Renderer}
        if($saved.PSObject.Properties['Shared'] -and $saved.Shared -eq $true){$ui.SharedQueue.IsChecked=$true;$ui.SharedPath.Text=$saved.QueuePath;$ui.PrintClientId.Text=$saved.Client}
        foreach($p in $saved.Profiles){
            if(-not $printRows.ContainsKey($p.Product)){continue}
            $r=$printRows[$p.Product]
            if($printers -ccontains $p.Printer){
                $r.Printer.SelectedItem=$p.Printer
                if($r.Format.ItemsSource -ccontains $p.Paper){$r.Format.SelectedItem=$p.Paper}
                if($r.Source.ItemsSource -ccontains $p.Source){$r.Source.SelectedItem=$p.Source}
                if($r.Scale.ItemsSource -ccontains $p.Scaling){$r.Scale.SelectedItem=$p.Scaling}
                if($p.Mode -in @(1,2)){$r.Mode.SelectedIndex=$p.Mode}
            }
        }
    }catch{$ui.Message.Text='Lokales Druckprofil nicht lesbar.'}
}
function Refresh-PrintQueue {
    Set-QueueSelection
    $ui.QueueGrid.ItemsSource=@(Get-PrintQueue -QueuePath $script:queuePath)
    $ui.QueueInfo.Text='submitted = an Renderer uebergeben, kein physischer Drucknachweis. inflight/review = manuell pruefen. Keine automatische Wiederholung.'
}
$ui.QueueRefresh.Add_Click({try{Refresh-PrintQueue}catch{$ui.Message.Text='Druckwarteschlange nicht lesbar.'}})
$ui.QueueSubmit.Add_Click({
    try{
        Set-QueueSelection
        if([Windows.MessageBox]::Show('Alle wartenden PDF-Auftraege an die zugeordneten Drucker senden? Keine Versandbuchung.','Druckwarteschlange','YesNo','Question') -eq 'Yes'){
            $ui.QueueGrid.ItemsSource=@(Invoke-PrintQueue -QueuePath $script:queuePath -SumatraPath $ui.PrintRenderer.Text -Client $script:printClient -Submit)
            Refresh-PrintQueue
        }
    }catch{$ui.Message.Text='Druckuebergabe nicht moeglich. Renderer und Warteschlange pruefen.'}
})
$ui.QueueLabel.Add_Click({
    try{
        Set-QueueSelection
        $row=$ui.ShipmentGrid.SelectedItem
        if(-not $row){throw 'Sendung auswaehlen.'}
        $file=Get-GuiReprintFile -Row $row -LabelRoot $boxes.LabelPath.Text
        # Initially only the verified domestic product code is mapped.
        if($row.Produkt -cne 'V01PAK'){throw 'Produktzuordnung nicht freigegeben.'}
        $route=$printRows['DHL Paket DE']
        if($route.Mode.SelectedIndex -eq 0){throw 'Nur PDF speichern aktiv.'}

        $printer=[string]$route.Printer.SelectedItem
        if(-not $printer){throw 'Drucker auswaehlen.'}
        $answer=[Windows.MessageBox]::Show("Vorhandenes PDF $($row.Paket) an $printer vormerken? Ja = neuer Druckauftrag (auch Nachdruck), keine Versandbuchung.",'PDF-Druck','YesNo','Question')
        if($answer -eq 'Yes'){
            $id=New-PrintQueueJob -QueuePath $script:queuePath -PdfPath $file -PrinterName $printer -Reference ('DHL-'+$row.Paket) -Client $script:printClient -Reprint -PaperFormat ([string]$route.Format.SelectedItem) -PaperSource ([string]$route.Source.SelectedItem) -Scaling ([string]$route.Scale.SelectedItem)
            Refresh-PrintQueue
            $ui.Message.Text="Druckauftrag gespeichert: $id"
        }
    }catch{$ui.Message.Text="Druckauftrag nicht erstellt: $($_.Exception.Message)"}
})
$script:shipmentRows=@()
function Show-Shipments([switch]$Review){
    try{
        $script:shipmentRows=@(Get-GuiShipments -StatePath $boxes.StatePath.Text -Environment $script:config.Environment)
        $stats=Get-GuiStatistics -Rows $script:shipmentRows
        $ui.Statistics.Text="Heute: $($stats.Today) | Woche: $($stats.Week) | Monat: $($stats.Month) (CSV bereitgestellt, Buchungsdatum) | Unbestätigt: $($stats.Unconfirmed) | Prüfen: $($stats.Review)"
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
        if(-not $row){throw 'Sendung auswählen.'}
        $file=Get-GuiReprintFile -Row $row -LabelRoot $boxes.LabelPath.Text
        if([Windows.MessageBox]::Show('Gespeichertes PDF im Standardprogramm öffnen? Manuell drucken; kein neuer Versandauftrag.','Etikett','YesNo','Question') -eq 'Yes'){Start-Process -FilePath $file}
    }catch{$ui.Message.Text='Kein eindeutig zugeordnetes vorhandenes DHL-PDF gefunden.'}
})
$ui.ReviewExport.Add_Click({
    try{
        $row=$ui.ShipmentGrid.SelectedItem
        if(-not $row){throw 'Sendung auswählen.'}
        $path=Export-GuiTrackingReview -Row $row -DestinationDirectory ([IO.Path]::GetTempPath())
        $ui.Message.Text="Prüfdatei (kein Import): $path"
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
function Set-GuiTheme([bool]$Dark){
    $colors=if($Dark){@{Canvas='#182536';Surface='#223248';Ink='#F1F5F9';Muted='#B6C5D8';Line='#42536A';Accent='#356DA5'}}else{@{Canvas='#F3F6FA';Surface='#FFFFFF';Ink='#17263D';Muted='#526579';Line='#D6DEE8';Accent='#215B97'}}
    $converter=[Windows.Media.BrushConverter]::new()
    foreach($key in $colors.Keys){$window.Resources[$key]=$converter.ConvertFromString($colors[$key])}
}
$ui.DarkMode.Add_Checked({Set-GuiTheme $true})
$ui.DarkMode.Add_Unchecked({Set-GuiTheme $false})
$timer=[Windows.Threading.DispatcherTimer]::new()
$timer.Interval=[timespan]::FromSeconds(30)
$timer.Add_Tick({if($ui.MainTabs.SelectedIndex -eq 0){Refresh-Summary}})
$ui.AutoRefresh.Add_Checked({$timer.Start()})
$ui.AutoRefresh.Add_Unchecked({$timer.Stop()})
$window.Add_Closed({$timer.Stop()})
if($SmokeTest){foreach($r in $printRows.Values){if($r.Details.Visibility -ne 'Collapsed'){throw 'Save-only details visible.'};$r.Mode.SelectedIndex=1;if($r.Details.Visibility -ne 'Visible'){throw 'Print details hidden.'};$r.Mode.SelectedIndex=2;if($r.Details.Visibility -ne 'Visible'){throw 'Manual details hidden.'};$r.Mode.SelectedIndex=0;if($r.Details.Visibility -ne 'Collapsed'){throw 'Details not collapsed.'}};Set-GuiTheme $true;Set-GuiTheme $false;for($i=0;$i -lt $ui.MainTabs.Items.Count;$i++){$ui.MainTabs.SelectedIndex=$i;$window.ApplyTemplate()|Out-Null;$window.UpdateLayout()};$window.Close();Write-Host 'WPF construction and theme switch passed.';return}
Refresh-Summary
[void]$window.ShowDialog()
){throw 'Ungueltige Client-ID.'}
        if(-not (Test-Path -LiteralPath $path -PathType Container)){throw 'NAS-Druckordner nicht erreichbar.'}
        return @{Path=$path;Client=$client}
    }
    return @{Path=$script:localQueuePath;Client=''}
}
function Set-QueueSelection {
    $q=Get-QueueSelection
    $script:queuePath=$q.Path;$script:printClient=$q.Client
}
$script:clientSettings=Join-Path $env:LOCALAPPDATA 'JTL-Shipping-Worker\client-print.json'
$ui.PrintRenderer.Text=Find-PrintRenderer
$ui.BrowseRenderer.Add_Click({
    $d=[Microsoft.Win32.OpenFileDialog]::new();$d.Filter='SumatraPDF|SumatraPDF.exe'
    if($d.ShowDialog() -eq $true){$ui.PrintRenderer.Text=$d.FileName}
})
$ui.SaveClient.Add_Click({
    try{
        $profiles=@(foreach($key in $printRows.Keys){$r=$printRows[$key];[pscustomobject]@{Product=$key;Mode=$r.Mode.SelectedIndex;Printer=[string]$r.Printer.SelectedItem;Paper=[string]$r.Format.SelectedItem;Source=[string]$r.Source.SelectedItem;Scaling=[string]$r.Scale.SelectedItem}})
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($script:clientSettings))
        $tmp=$script:clientSettings+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
        [IO.File]::WriteAllText($tmp,(@{Renderer=$ui.PrintRenderer.Text;Profiles=$profiles}|ConvertTo-Json -Depth 5),[Text.Encoding]::UTF8)
        if(Test-Path -LiteralPath $script:clientSettings){[IO.File]::Replace($tmp,$script:clientSettings,$null)}else{[IO.File]::Move($tmp,$script:clientSettings)}
        $ui.Message.Text='Lokale Client-Druckprofile gespeichert.'
    }catch{$ui.Message.Text='Client-Druckprofile nicht gespeichert.'}
})
if(-not $SmokeTest -and (Test-Path -LiteralPath $script:clientSettings)){
    try{
        $saved=Get-Content -LiteralPath $script:clientSettings -Raw -Encoding UTF8|ConvertFrom-Json
        if(Test-Path -LiteralPath $saved.Renderer -PathType Leaf){$ui.PrintRenderer.Text=$saved.Renderer}
        foreach($p in $saved.Profiles){
            if(-not $printRows.ContainsKey($p.Product)){continue}
            $r=$printRows[$p.Product]
            if($printers -ccontains $p.Printer){
                $r.Printer.SelectedItem=$p.Printer
                if($r.Format.ItemsSource -ccontains $p.Paper){$r.Format.SelectedItem=$p.Paper}
                if($r.Source.ItemsSource -ccontains $p.Source){$r.Source.SelectedItem=$p.Source}
                if($r.Scale.ItemsSource -ccontains $p.Scaling){$r.Scale.SelectedItem=$p.Scaling}
                if($p.Mode -in @(1,2)){$r.Mode.SelectedIndex=$p.Mode}
            }
        }
    }catch{$ui.Message.Text='Lokales Druckprofil nicht lesbar.'}
}
function Refresh-PrintQueue {
    $ui.QueueGrid.ItemsSource=@(Get-PrintQueue -QueuePath $script:queuePath)
    $ui.QueueInfo.Text='submitted = an Renderer uebergeben, kein physischer Drucknachweis. inflight/review = manuell pruefen. Keine automatische Wiederholung.'
}
$ui.QueueRefresh.Add_Click({try{Refresh-PrintQueue}catch{$ui.Message.Text='Druckwarteschlange nicht lesbar.'}})
$ui.QueueSubmit.Add_Click({
    try{
        if([Windows.MessageBox]::Show('Alle wartenden PDF-Auftraege an die zugeordneten Drucker senden? Keine Versandbuchung.','Druckwarteschlange','YesNo','Question') -eq 'Yes'){
            $ui.QueueGrid.ItemsSource=@(Invoke-PrintQueue -QueuePath $script:queuePath -SumatraPath $ui.PrintRenderer.Text -Submit)
            Refresh-PrintQueue
        }
    }catch{$ui.Message.Text='Druckuebergabe nicht moeglich. Renderer und Warteschlange pruefen.'}
})
$ui.QueueLabel.Add_Click({
    try{
        $row=$ui.ShipmentGrid.SelectedItem
        if(-not $row){throw 'Sendung auswaehlen.'}
        $file=Get-GuiReprintFile -Row $row -LabelRoot $boxes.LabelPath.Text
        # Initially only the verified domestic product code is mapped.
        if($row.Produkt -cne 'V01PAK'){throw 'Produktzuordnung nicht freigegeben.'}
        $route=$printRows['DHL Paket DE']
        if($route.Mode.SelectedIndex -eq 0){throw 'Nur PDF speichern aktiv.'}

        $printer=[string]$route.Printer.SelectedItem
        if(-not $printer){throw 'Drucker auswaehlen.'}
        $answer=[Windows.MessageBox]::Show("Vorhandenes PDF $($row.Paket) an $printer vormerken? Ja = neuer Druckauftrag (auch Nachdruck), keine Versandbuchung.",'PDF-Druck','YesNo','Question')
        if($answer -eq 'Yes'){
            $id=New-PrintQueueJob -QueuePath $script:queuePath -PdfPath $file -PrinterName $printer -Reference ('DHL-'+$row.Paket) -Reprint -PaperFormat ([string]$route.Format.SelectedItem) -PaperSource ([string]$route.Source.SelectedItem) -Scaling ([string]$route.Scale.SelectedItem)
            Refresh-PrintQueue
            $ui.Message.Text="Druckauftrag gespeichert: $id"
        }
    }catch{$ui.Message.Text="Druckauftrag nicht erstellt: $($_.Exception.Message)"}
})
$script:shipmentRows=@()
function Show-Shipments([switch]$Review){
    try{
        $script:shipmentRows=@(Get-GuiShipments -StatePath $boxes.StatePath.Text -Environment $script:config.Environment)
        $stats=Get-GuiStatistics -Rows $script:shipmentRows
        $ui.Statistics.Text="Heute: $($stats.Today) | Woche: $($stats.Week) | Monat: $($stats.Month) (CSV bereitgestellt, Buchungsdatum) | Unbestätigt: $($stats.Unconfirmed) | Prüfen: $($stats.Review)"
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
        if(-not $row){throw 'Sendung auswählen.'}
        $file=Get-GuiReprintFile -Row $row -LabelRoot $boxes.LabelPath.Text
        if([Windows.MessageBox]::Show('Gespeichertes PDF im Standardprogramm öffnen? Manuell drucken; kein neuer Versandauftrag.','Etikett','YesNo','Question') -eq 'Yes'){Start-Process -FilePath $file}
    }catch{$ui.Message.Text='Kein eindeutig zugeordnetes vorhandenes DHL-PDF gefunden.'}
})
$ui.ReviewExport.Add_Click({
    try{
        $row=$ui.ShipmentGrid.SelectedItem
        if(-not $row){throw 'Sendung auswählen.'}
        $path=Export-GuiTrackingReview -Row $row -DestinationDirectory ([IO.Path]::GetTempPath())
        $ui.Message.Text="Prüfdatei (kein Import): $path"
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
function Set-GuiTheme([bool]$Dark){
    $colors=if($Dark){@{Canvas='#182536';Surface='#223248';Ink='#F1F5F9';Muted='#B6C5D8';Line='#42536A';Accent='#356DA5'}}else{@{Canvas='#F3F6FA';Surface='#FFFFFF';Ink='#17263D';Muted='#526579';Line='#D6DEE8';Accent='#215B97'}}
    $converter=[Windows.Media.BrushConverter]::new()
    foreach($key in $colors.Keys){$window.Resources[$key]=$converter.ConvertFromString($colors[$key])}
}
$ui.DarkMode.Add_Checked({Set-GuiTheme $true})
$ui.DarkMode.Add_Unchecked({Set-GuiTheme $false})
$timer=[Windows.Threading.DispatcherTimer]::new()
$timer.Interval=[timespan]::FromSeconds(30)
$timer.Add_Tick({if($ui.MainTabs.SelectedIndex -eq 0){Refresh-Summary}})
$ui.AutoRefresh.Add_Checked({$timer.Start()})
$ui.AutoRefresh.Add_Unchecked({$timer.Stop()})
$window.Add_Closed({$timer.Stop()})
if($SmokeTest){foreach($r in $printRows.Values){if($r.Details.Visibility -ne 'Collapsed'){throw 'Save-only details visible.'};$r.Mode.SelectedIndex=1;if($r.Details.Visibility -ne 'Visible'){throw 'Print details hidden.'};$r.Mode.SelectedIndex=2;if($r.Details.Visibility -ne 'Visible'){throw 'Manual details hidden.'};$r.Mode.SelectedIndex=0;if($r.Details.Visibility -ne 'Collapsed'){throw 'Details not collapsed.'}};Set-GuiTheme $true;Set-GuiTheme $false;for($i=0;$i -lt $ui.MainTabs.Items.Count;$i++){$ui.MainTabs.SelectedIndex=$i;$window.ApplyTemplate()|Out-Null;$window.UpdateLayout()};$window.Close();Write-Host 'WPF construction and theme switch passed.';return}
Refresh-Summary
[void]$window.ShowDialog()
