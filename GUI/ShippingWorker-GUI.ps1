# SPDX-License-Identifier: GPL-3.0-only
param([switch]$SmokeTest,[string]$PathScreenshot,[switch]$VerifyInitialDraft,[switch]$VerifySamplePreview)
if($VerifySamplePreview -and (-not $SmokeTest -or $VerifyInitialDraft -or $PathScreenshot)){throw 'PDF-Vorschautest nur als separater isolierter Smoke-Test zulässig.'}
$script:samplePreviewTestActive=$false
if($VerifyInitialDraft -and -not $SmokeTest){throw 'Nur im isolierten Smoke-Test zulässig.'}
if($PathScreenshot -and -not $SmokeTest){throw 'Screenshot nur im isolierten Smoke-Test zulässig.'}
$ErrorActionPreference='Stop'
Add-Type -AssemblyName PresentationFramework,PresentationCore,WindowsBase
Import-Module (Join-Path $PSScriptRoot 'GuiCore.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'GuiOperations.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'GuiPrinting.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'DhlPrintProducts.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'PrintAgent.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'ClientPrinting.psm1') -Force
$repo=Split-Path $PSScriptRoot -Parent
Import-Module (Join-Path $repo 'Carriers/CarrierRouting.psm1') -Force
Import-Module (Join-Path $repo 'Carriers/Hermes-Credentials.psm1') -Force
[xml]$xaml=@'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="JTL Shipping Worker - Community Edition | v1.19-dev (Hermes gesperrt)" Width="1050" Height="740" MinWidth="780" MinHeight="540" Background="{DynamicResource Canvas}" Foreground="{DynamicResource Ink}" FontFamily="Segoe UI" FontSize="14">
<Window.Resources>
<SolidColorBrush x:Key="Canvas" Color="#F3F6FA"/><SolidColorBrush x:Key="Surface" Color="#FFFFFF"/><SolidColorBrush x:Key="Ink" Color="#17263D"/><SolidColorBrush x:Key="Muted" Color="#526579"/><SolidColorBrush x:Key="Line" Color="#D6DEE8"/><SolidColorBrush x:Key="Accent" Color="#215B97"/>
<Style TargetType="TextBlock"><Setter Property="Foreground" Value="{DynamicResource Ink}"/></Style>
<Style TargetType="Button"><Setter Property="Background" Value="{DynamicResource Accent}"/><Setter Property="Foreground" Value="White"/><Setter Property="BorderThickness" Value="0"/><Setter Property="Padding" Value="12,7"/><Setter Property="MinHeight" Value="32"/><Setter Property="Cursor" Value="Hand"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="Button"><Border x:Name="ButtonBorder" Background="{TemplateBinding Background}" CornerRadius="5" Padding="{TemplateBinding Padding}"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" TextElement.Foreground="{TemplateBinding Foreground}"><ContentPresenter.Resources><Style TargetType="TextBlock"><Setter Property="Foreground" Value="White"/></Style></ContentPresenter.Resources></ContentPresenter></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="ButtonBorder" Property="Opacity" Value=".85"/></Trigger><Trigger Property="IsEnabled" Value="False"><Setter TargetName="ButtonBorder" Property="Opacity" Value=".45"/></Trigger><Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="ButtonBorder" Property="BorderBrush" Value="#FBBF24"/><Setter TargetName="ButtonBorder" Property="BorderThickness" Value="2"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
<Style TargetType="TextBox"><Setter Property="Background" Value="{DynamicResource Surface}"/><Setter Property="Foreground" Value="{DynamicResource Ink}"/><Setter Property="BorderBrush" Value="{DynamicResource Line}"/><Setter Property="Padding" Value="7,5"/><Setter Property="MinHeight" Value="30"/></Style>
<Style TargetType="PasswordBox"><Setter Property="Background" Value="{DynamicResource Surface}"/><Setter Property="Foreground" Value="{DynamicResource Ink}"/><Setter Property="BorderBrush" Value="{DynamicResource Line}"/><Setter Property="Padding" Value="7,5"/></Style>
<Style TargetType="ComboBoxItem"><Setter Property="Foreground" Value="{DynamicResource Ink}"/><Setter Property="Background" Value="{DynamicResource Surface}"/><Setter Property="Padding" Value="8,6"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ComboBoxItem"><Border x:Name="ItemBorder" Background="{TemplateBinding Background}" Padding="{TemplateBinding Padding}"><ContentPresenter ContentSource="Content"/></Border><ControlTemplate.Triggers><Trigger Property="IsHighlighted" Value="True"><Setter TargetName="ItemBorder" Property="Background" Value="{DynamicResource Canvas}"/></Trigger><Trigger Property="IsSelected" Value="True"><Setter TargetName="ItemBorder" Property="BorderBrush" Value="{DynamicResource Accent}"/><Setter TargetName="ItemBorder" Property="BorderThickness" Value="1"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
<Style TargetType="ComboBox"><Setter Property="Background" Value="{DynamicResource Surface}"/><Setter Property="Foreground" Value="{DynamicResource Ink}"/><Setter Property="BorderBrush" Value="{DynamicResource Line}"/><Setter Property="MinHeight" Value="32"/><Setter Property="HorizontalContentAlignment" Value="Left"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="ComboBox"><Grid><ToggleButton Focusable="False" ClickMode="Press" IsChecked="{Binding IsDropDownOpen,Mode=TwoWay,RelativeSource={RelativeSource TemplatedParent}}" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" Foreground="{TemplateBinding Foreground}"><ToggleButton.Template><ControlTemplate TargetType="ToggleButton"><Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="5"><Path HorizontalAlignment="Right" VerticalAlignment="Center" Margin="0,0,10,0" Data="M 0 0 L 4 4 L 8 0" Stroke="{TemplateBinding Foreground}" StrokeThickness="1.5"/></Border></ControlTemplate></ToggleButton.Template></ToggleButton><ContentPresenter Margin="9,5,28,5" VerticalAlignment="Center" IsHitTestVisible="False" Content="{TemplateBinding SelectionBoxItem}" ContentTemplate="{TemplateBinding SelectionBoxItemTemplate}" ContentTemplateSelector="{TemplateBinding ItemTemplateSelector}"/><Popup x:Name="PART_Popup" Placement="Bottom" IsOpen="{TemplateBinding IsDropDownOpen}" AllowsTransparency="True" Focusable="False"><Border Background="{DynamicResource Surface}" BorderBrush="{DynamicResource Line}" BorderThickness="1" CornerRadius="4" MinWidth="{Binding ActualWidth,RelativeSource={RelativeSource TemplatedParent}}"><ScrollViewer MaxHeight="300" VerticalScrollBarVisibility="Auto"><ItemsPresenter/></ScrollViewer></Border></Popup></Grid><ControlTemplate.Triggers><Trigger Property="IsEnabled" Value="False"><Setter Property="Opacity" Value=".55"/></Trigger><Trigger Property="IsKeyboardFocused" Value="True"><Setter Property="BorderBrush" Value="{DynamicResource Accent}"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
<Style TargetType="CheckBox"><Setter Property="Foreground" Value="{DynamicResource Ink}"/></Style>
<Style TargetType="DataGrid"><Setter Property="Background" Value="{DynamicResource Surface}"/><Setter Property="Foreground" Value="{DynamicResource Ink}"/><Setter Property="RowBackground" Value="{DynamicResource Surface}"/><Setter Property="AlternatingRowBackground" Value="{DynamicResource Canvas}"/><Setter Property="BorderBrush" Value="{DynamicResource Line}"/><Setter Property="GridLinesVisibility" Value="Horizontal"/></Style>
<Style TargetType="DataGridColumnHeader"><Setter Property="Background" Value="{DynamicResource Canvas}"/><Setter Property="Foreground" Value="{DynamicResource Ink}"/><Setter Property="Padding" Value="8,6"/></Style>
<Style TargetType="TabItem"><Setter Property="Foreground" Value="White"/><Setter Property="Padding" Value="14,12"/><Setter Property="HorizontalContentAlignment" Value="Stretch"/><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="TabItem"><Border x:Name="NavBorder" Background="Transparent" CornerRadius="5" Margin="4,3" Padding="{TemplateBinding Padding}"><ContentPresenter ContentSource="Header" RecognizesAccessKey="True" TextElement.Foreground="White"><ContentPresenter.Resources><Style TargetType="TextBlock"><Setter Property="Foreground" Value="White"/></Style></ContentPresenter.Resources></ContentPresenter></Border><ControlTemplate.Triggers><Trigger Property="IsSelected" Value="True"><Setter TargetName="NavBorder" Property="Background" Value="#345579"/></Trigger><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="NavBorder" Property="Background" Value="#294765"/></Trigger><Trigger Property="IsKeyboardFocused" Value="True"><Setter TargetName="NavBorder" Property="BorderBrush" Value="#FBBF24"/><Setter TargetName="NavBorder" Property="BorderThickness" Value="1"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Setter.Value></Setter></Style>
<Style TargetType="TabControl"><Setter Property="Template"><Setter.Value><ControlTemplate TargetType="TabControl"><Grid><Grid.ColumnDefinitions><ColumnDefinition Width="190"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions><Border Background="#172B44" CornerRadius="8" Padding="6"><ScrollViewer x:Name="NavigationScroll" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled" Focusable="False" CanContentScroll="False"><TabPanel IsItemsHost="True" KeyboardNavigation.TabIndex="1"/></ScrollViewer></Border><Border Grid.Column="1" Background="{DynamicResource Surface}" BorderBrush="{DynamicResource Line}" BorderThickness="1" CornerRadius="8" Margin="12,0,0,0"><ContentPresenter x:Name="PART_SelectedContentHost" ContentSource="SelectedContent"/></Border></Grid></ControlTemplate></Setter.Value></Setter></Style>
<Style x:Key="MetricCard" TargetType="Border"><Setter Property="Background" Value="{DynamicResource Canvas}"/><Setter Property="BorderBrush" Value="{DynamicResource Line}"/><Setter Property="BorderThickness" Value="1"/><Setter Property="CornerRadius" Value="8"/><Setter Property="Padding" Value="14"/><Setter Property="Margin" Value="0,0,8,8"/></Style>
</Window.Resources>
<Window.Icon><DrawingImage><DrawingImage.Drawing><DrawingGroup><GeometryDrawing Brush="#172B44" Geometry="M 0,0 L 32,0 32,32 0,32 Z"/><GeometryDrawing Brush="#FFFFFF" Geometry="M 5,10 L 16,5 27,10 27,23 16,28 5,23 Z"/><GeometryDrawing Brush="#215B97" Geometry="M 7,12 L 15,16 15,25 7,21 Z M 17,16 L 25,12 25,21 17,25 Z"/></DrawingGroup></DrawingImage.Drawing></DrawingImage></Window.Icon><DockPanel Margin="18">
<StackPanel DockPanel.Dock="Top" Margin="0,0,0,15">
<CheckBox x:Name="DarkMode" Content="Dunkles Design" HorizontalAlignment="Right"/><TextBlock Text="JTL SHIPPING WORKER" FontSize="27" FontWeight="Bold" Foreground="{DynamicResource Ink}"/>
<TextBlock x:Name="HeaderStatus" Text="Community Edition | v1.19-dev (Hermes gesperrt) | Konfiguration: nicht geladen" Foreground="{DynamicResource Muted}"/>
</StackPanel>
<TextBlock x:Name="Message" DockPanel.Dock="Bottom" Margin="0,12,0,0" TextWrapping="Wrap" Foreground="{DynamicResource Ink}"/>
<TabControl x:Name="MainTabs" TabStripPlacement="Left">
<TabItem Header="Übersicht"><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel Margin="20">
<TextBlock Text="Versand- und Druckübersicht" FontSize="24" FontWeight="SemiBold"/>
<TextBlock x:Name="EnvironmentLabel" Margin="0,12,0,8"/>
<UniformGrid Columns="2" Margin="0,8,0,6">
<Border Style="{StaticResource MetricCard}"><StackPanel><TextBlock Text="Heute bereitgestellt" Foreground="{DynamicResource Muted}"/><TextBlock x:Name="MetricToday" Text="&#8211;" FontSize="32" FontWeight="SemiBold"/></StackPanel></Border>
<Border Style="{StaticResource MetricCard}"><StackPanel><TextBlock Text="JTL-Import unbest&#228;tigt" Foreground="{DynamicResource Muted}"/><TextBlock x:Name="MetricPending" Text="&#8211;" FontSize="32" FontWeight="SemiBold"/></StackPanel></Border>
<Border Style="{StaticResource MetricCard}"><StackPanel><TextBlock Text="Zur Pr&#252;fung" Foreground="{DynamicResource Muted}"/><TextBlock x:Name="MetricReview" Text="&#8211;" FontSize="32" FontWeight="SemiBold"/></StackPanel></Border>
<Border Style="{StaticResource MetricCard}"><StackPanel><TextBlock Text="Nicht lesbar" Foreground="{DynamicResource Muted}"/><TextBlock x:Name="MetricUnreadable" Text="&#8211;" FontSize="32" FontWeight="SemiBold"/></StackPanel></Border>
</UniformGrid><TextBlock x:Name="Summary" TextWrapping="Wrap" Margin="0,8,0,12"/>
<TextBlock Text="Heute nach Versanddienstleister" FontSize="18" FontWeight="SemiBold" Margin="0,8,0,4"/>
<UniformGrid Columns="4" Margin="0,4,0,6">
<Border Style="{StaticResource MetricCard}"><StackPanel><TextBlock Text="DHL" Foreground="{DynamicResource Muted}"/><TextBlock x:Name="MetricDhl" Text="&#8211;" FontSize="24" FontWeight="SemiBold"/></StackPanel></Border>
<Border Style="{StaticResource MetricCard}"><StackPanel><TextBlock Text="GLS" Foreground="{DynamicResource Muted}"/><TextBlock x:Name="MetricGls" Text="&#8211;" FontSize="24" FontWeight="SemiBold"/></StackPanel></Border>
<Border Style="{StaticResource MetricCard}"><StackPanel><TextBlock Text="Hermes" Foreground="{DynamicResource Muted}"/><TextBlock x:Name="MetricHermes" Text="&#8211;" FontSize="24" FontWeight="SemiBold"/></StackPanel></Border>
<Border Style="{StaticResource MetricCard}"><StackPanel><TextBlock Text="Unbekannt" Foreground="{DynamicResource Muted}"/><TextBlock x:Name="MetricUnknownCarrier" Text="&#8211;" FontSize="24" FontWeight="SemiBold"/></StackPanel></Border>
</UniformGrid>
<TextBlock Text="Druckwarteschlange und Druckclients" FontSize="18" FontWeight="SemiBold" Margin="0,8,0,4"/>
<UniformGrid Columns="2" Margin="0,4,0,6">
<Border Style="{StaticResource MetricCard}"><StackPanel><TextBlock Text="Wartende Druckaufträge" Foreground="{DynamicResource Muted}"/><TextBlock x:Name="MetricPrintPending" Text="&#8211;" FontSize="28" FontWeight="SemiBold"/></StackPanel></Border>
<Border Style="{StaticResource MetricCard}"><StackPanel><TextBlock Text="Druckprüffälle" Foreground="{DynamicResource Muted}"/><TextBlock x:Name="MetricPrintReview" Text="&#8211;" FontSize="28" FontWeight="SemiBold"/></StackPanel></Border>
<Border Style="{StaticResource MetricCard}"><StackPanel><TextBlock Text="Clients zur Prüfung" Foreground="{DynamicResource Muted}"/><TextBlock x:Name="MetricAgentReview" Text="&#8211;" FontSize="28" FontWeight="SemiBold"/></StackPanel></Border>
<Border Style="{StaticResource MetricCard}"><StackPanel><TextBlock Text="Offline gemeldete Drucker" Foreground="{DynamicResource Muted}"/><TextBlock x:Name="MetricOfflinePrinters" Text="&#8211;" FontSize="28" FontWeight="SemiBold"/></StackPanel></Border>
</UniformGrid>
<TextBlock x:Name="DashboardPrintInfo" TextWrapping="Wrap" Margin="0,6,0,10"/>
<WrapPanel Margin="0,4,0,8"><Button x:Name="DashboardShipments" Content="Sendungen" Margin="0,0,8,0"/><Button x:Name="DashboardQueue" Content="Druckwarteschlange" Margin="0,0,8,0"/><Button x:Name="DashboardAgents" Content="Druckclients" Margin="0,0,8,0"/><Button x:Name="DashboardWarnings" Content="Warnungen"/><TextBlock x:Name="DashboardWarningInfo" Margin="8,4,0,0" TextWrapping="Wrap"/></WrapPanel>
<CheckBox x:Name="AutoRefresh" Content="Automatisch alle 30 Sekunden aktualisieren (optional)" Margin="0,0,0,10"/>
<TextBlock x:Name="LastRefresh" Foreground="{DynamicResource Muted}" Margin="0,0,0,8"/>
<Button x:Name="Refresh" Content="Statusdateien aktualisieren" HorizontalAlignment="Left" Padding="12,6"/>
<TextBlock Text="CSV bereitgestellt ist keine bestätigte JTL-Übernahme. Prozesskandidaten und Aufgabenstatus im Bereich System." TextWrapping="Wrap" Margin="0,16,0,0"/>
</StackPanel></ScrollViewer></TabItem>
<TabItem Header="Störungsprotokoll"><DockPanel Margin="15"><StackPanel DockPanel.Dock="Top"><TextBlock Text="Lokales Störungsprotokoll" FontSize="22" FontWeight="SemiBold"/><TextBlock Text="Erste und letzte Beobachtung. Nicht mehr gemeldet bedeutet nicht nachweislich behoben." TextWrapping="Wrap" Margin="0,6"/><WrapPanel Margin="0,8"><CheckBox x:Name="IncidentEnabled" Content="Lokal aufzeichnen" VerticalAlignment="Center" IsChecked="False" Margin="0,0,12,0"/><Button x:Name="IncidentRefresh" Content="Jetzt aktualisieren" Margin="0,0,10,0"/><Button x:Name="IncidentExport" Content="CSV exportieren" IsEnabled="False" Margin="0,0,10,0"/><CheckBox x:Name="IncidentOpenOnly" Content="Nur offene Fälle" VerticalAlignment="Center"/></WrapPanel><TextBlock x:Name="IncidentInfo" TextWrapping="Wrap" Margin="0,4"/><TextBlock Text="Aufzeichnung nur bei Statusabfragen dieser GUI. Keine Änderung von Versand- oder Druckaufträgen." TextWrapping="Wrap" Margin="0,4"/></StackPanel><DataGrid x:Name="IncidentGrid" IsReadOnly="True" CanUserAddRows="False" AutoGenerateColumns="True" HorizontalScrollBarVisibility="Auto"/></DockPanel></TabItem><TabItem Header="Warnungen"><DockPanel Margin="15"><StackPanel DockPanel.Dock="Top"><TextBlock Text="Warnungen und Prüffälle" FontSize="22" FontWeight="SemiBold"/><TextBlock Text="Aktuelle Diagnose, kein historisches Ereignisprotokoll. Erkannt = Zeitpunkt der Abfrage; Quellzeit = vorhandene Zeitangabe der Statusdatei." TextWrapping="Wrap" Margin="0,6"/><WrapPanel Margin="0,8"><Button x:Name="WarningRefresh" Content="Warnungen aktualisieren" Margin="0,0,10,0"/><Button x:Name="SupportExport" Content="Bereinigtes Diagnosepaket" IsEnabled="False" Margin="0,0,10,0"/><CheckBox x:Name="WarningCriticalOnly" Content="Nur kritische Prüffälle" VerticalAlignment="Center"/></WrapPanel><TextBlock x:Name="WarningInfo" TextWrapping="Wrap" Margin="0,4"/><TextBlock Text="Keine automatische Buchung, Druckfreigabe oder Wiederholung." TextWrapping="Wrap" Margin="0,4"/></StackPanel><DataGrid x:Name="WarningGrid" IsReadOnly="True" CanUserAddRows="False" AutoGenerateColumns="True" HorizontalScrollBarVisibility="Auto"/></DockPanel></TabItem><TabItem Header="JTL / Pfade"><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel Margin="20">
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
<TabItem Header="Versanddienstleister"><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel Margin="20"><Border Background="#FFCC00" CornerRadius="6" Padding="14" Margin="0,0,0,8"><TextBlock Text="DHL" Foreground="#BA0C2F" FontSize="27" FontWeight="Bold"/></Border><TextBlock Text="DHL API-Etikettenformat (unabhängig vom Windows-Papierformat)" FontWeight="SemiBold" Margin="0,6"/><TextBlock Text="Versandschein"/><ComboBox x:Name="DhlLabelFormat" Margin="0,4,0,10" DisplayMemberPath="Name" SelectedValuePath="Code"/><TextBlock Text="Retouren-Versandschein (optional, nur getrennte OTTO-Retoure)"/><ComboBox x:Name="DhlReturnFormat" Margin="0,4,0,10" DisplayMemberPath="Name" SelectedValuePath="Code"/><TextBlock Text="API-Formate vor Produktivfreigabe validieren. Drucker, Papierzufuhr und Skalierung separat unter Drucker konfigurieren." TextWrapping="Wrap"/><Border Background="#162A7B" CornerRadius="6" Padding="14" Margin="0,20,0,8"><TextBlock Text="GLS" Foreground="White" FontSize="27" FontWeight="Bold"/></Border><TextBlock Text="GLS-Buchungen gesperrt bis zur API-Abnahme." TextWrapping="Wrap"/><TextBlock Text="JTL-Versandarten für GLS (eine pro Zeile)" Margin="0,10,0,4"/><TextBox x:Name="GlsMethods" AcceptsReturn="True" Height="70" VerticalScrollBarVisibility="Auto" Text="GLS Paket"/><Button x:Name="CheckGlsMethods" Content="Versandarten offline prüfen" Margin="0,8,0,0" HorizontalAlignment="Left"/><Border Background="#0088A8" CornerRadius="6" Padding="14" Margin="0,20,0,8"><TextBlock Text="Hermes" Foreground="White" FontSize="27" FontWeight="Bold"/></Border><TextBlock Text="Hermes: kundeneigene OAuth2-Zugangsdaten. Alle API-Aufrufe bis zur Abnahme gesperrt." TextWrapping="Wrap"/><TextBlock Text="JTL-Versandarten für Hermes (eine pro Zeile)" Margin="0,10,0,4"/><TextBox x:Name="HermesMethods" AcceptsReturn="True" Height="70" VerticalScrollBarVisibility="Auto" Text="Hermes Paket"/><Button x:Name="CheckHermesMethods" Content="Hermes-Versandarten offline prüfen" Margin="0,8,0,0" HorizontalAlignment="Left"/></StackPanel></ScrollViewer></TabItem>
<TabItem Header="DHL Stationen"><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel Margin="20">
<TextBlock Text="Packstation und Postfiliale" FontSize="23" FontWeight="SemiBold"/>
<TextBlock Text="Offline-Adressprüfung. Keine Buchung, keine API-Abfrage, keine Speicherung. Die tatsächliche Stationszuordnung prüft DHL beim Versand." TextWrapping="Wrap" Margin="0,8"/>
<TextBlock Text="Stationstyp"/><ComboBox x:Name="StationType" SelectedIndex="0" Margin="0,4,0,10"><ComboBoxItem Content="Packstation"/><ComboBoxItem Content="Postfiliale"/></ComboBox>
<TextBlock Text="Stationsnummer (JTL: Hausnummer)"/><TextBox x:Name="StationNumber" Margin="0,4,0,10"/>
<TextBlock Text="Postnummer (JTL: Adresszusatz)"/><TextBox x:Name="StationPost" Margin="0,4,0,10"/>
<TextBlock Text="PLZ (Deutschland)"/><TextBox x:Name="StationZip" Margin="0,4,0,10"/>
<TextBlock Text="Ort"/><TextBox x:Name="StationCity" Margin="0,4,0,10"/>
<Button x:Name="StationCheck" Content="Adressformat offline prüfen" HorizontalAlignment="Left" Padding="12,6"/>
<TextBlock x:Name="StationResult" TextWrapping="Wrap" Margin="0,10"/>
<TextBlock Text="In JTL zusätzlich Vor- und Nachname des registrierten Empfängers hinterlegen. Warnungen zur Station verhindern die automatische Buchung." TextWrapping="Wrap"/>
</StackPanel></ScrollViewer></TabItem>
<TabItem Header="Drucker"><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel Margin="20">
<TextBlock Text="Druckerzuordnung je Versandprodukt" FontSize="23" FontWeight="SemiBold"/>
<TextBlock Text="Lokale und Netzwerkdrucker aus Windows. A4, A5, A6, Thermoformate und Original. PDF bleibt immer gespeichert. Druckwarteschlange separat; automatische Worker-Anbindung noch gesperrt." TextWrapping="Wrap" Margin="0,10"/>
<StackPanel x:Name="PrinterRows"/><TextBlock Text="Testdruck ohne Versandbarcode. Papierformat muss vom Treiber angeboten werden." TextWrapping="Wrap" Margin="0,10"/>
</StackPanel></ScrollViewer></TabItem>
<TabItem Header="Musteretiketten"><DockPanel Margin="10">
<StackPanel DockPanel.Dock="Top">
<Border Background="{DynamicResource Canvas}" CornerRadius="5" Padding="8,4"><TextBlock Text="Testetiketten | DHL-Druckformate" Foreground="{DynamicResource Ink}" FontSize="20" FontWeight="Bold"/></Border>
<TextBlock Text="44 mitgelieferte NikuTRAX-Testetiketten: fiktive Daten, keine echten Versandcodes, keine Versandbuchung. Nur Druck- und Formatprüfung; Produktionslayout separat prüfen." TextWrapping="Wrap" FontSize="12" Margin="0,3"/>
<DockPanel><Button x:Name="SampleBrowse" DockPanel.Dock="Right" Content="Ordner wählen" Margin="5,0,0,0"/><Button x:Name="SampleBuiltIn" DockPanel.Dock="Right" Content="Mitgelieferte Muster" Margin="5,0,0,0"/><TextBox x:Name="SampleFolder" ToolTip="Mitgelieferte Testetiketten oder eigener lokaler PDF-Ordner"/></DockPanel>
<TextBlock x:Name="SampleCount" FontSize="12" Margin="0,3" TextWrapping="Wrap"/>
</StackPanel>
<StackPanel DockPanel.Dock="Bottom"><TextBlock x:Name="SampleWarning" TextWrapping="Wrap" FontSize="12" FontWeight="SemiBold"/><WrapPanel Margin="0,4"><Button x:Name="SamplePrint" Content="Muster-Testdruck" Margin="0,0,5,0"/><Button x:Name="SamplePreview" Content="PDF öffnen"/></WrapPanel><TextBlock x:Name="SampleStatus" TextWrapping="Wrap" FontSize="12"/></StackPanel>
<Grid><Grid.ColumnDefinitions><ColumnDefinition Width="3*"/><ColumnDefinition Width="4*"/></Grid.ColumnDefinitions>
<ScrollViewer Grid.Column="0" VerticalScrollBarVisibility="Auto" Margin="0,0,8,0"><StackPanel>
<TextBlock Text="Versandprodukt" FontSize="12"/><ComboBox x:Name="SampleProduct" MinHeight="26"/>
<TextBlock Text="Etikettenformat" FontSize="12"/><ComboBox x:Name="SampleFormat" MinHeight="26"/>
<TextBlock x:Name="SampleInfo" FontSize="12" TextWrapping="Wrap" Margin="0,2"/>
<TextBlock Text="Drucker" FontSize="12"/><ComboBox x:Name="SamplePrinter" MinHeight="26"/>
<TextBlock Text="Windows-Papierformat" FontSize="12"/><ComboBox x:Name="SamplePaper" MinHeight="26"/>
<TextBlock Text="Papierzufuhr" FontSize="12"/><ComboBox x:Name="SampleSource" MinHeight="26"/>
<TextBlock Text="Skalierung" FontSize="12"/><ComboBox x:Name="SampleScale" MinHeight="26"/>
</StackPanel></ScrollViewer>
<Border Grid.Column="1" BorderBrush="{DynamicResource Line}" BorderThickness="1" Background="{DynamicResource Surface}" Padding="4"><DockPanel><DockPanel DockPanel.Dock="Top"><ComboBox x:Name="SampleZoom" DockPanel.Dock="Right" Width="100" MinHeight="26"/><TextBlock Text="Vorschau" FontWeight="SemiBold" VerticalAlignment="Center"/></DockPanel><TextBlock x:Name="SamplePreviewStatus" DockPanel.Dock="Top" TextWrapping="Wrap" FontSize="12"/><ScrollViewer x:Name="SampleViewport" HorizontalScrollBarVisibility="Disabled" VerticalScrollBarVisibility="Disabled"><Image x:Name="SampleImage" Stretch="Uniform" HorizontalAlignment="Center" VerticalAlignment="Center"/></ScrollViewer></DockPanel></Border>
</Grid></DockPanel></TabItem><TabItem Header="Druckclients"><DockPanel Margin="15"><StackPanel DockPanel.Dock="Top"><TextBlock Text="Zentrale Druckclient-Überwachung" FontSize="22"/><TextBlock Text="Statusmeldungen der ausgewählten gemeinsamen Druckwarteschlange. Veraltete Meldungen sind kein Beweis, dass der Rechner ausgeschaltet ist." TextWrapping="Wrap" Margin="0,6"/><WrapPanel Margin="0,8"><Button x:Name="AgentStatusRefresh" Content="Status aktualisieren" Margin="0,0,10,0"/><CheckBox x:Name="AgentAutoRefresh" Content="Alle 15 Sekunden aktualisieren" VerticalAlignment="Center" IsChecked="False"/></WrapPanel><TextBlock x:Name="AgentStatusInfo" TextWrapping="Wrap" Margin="0,4"/><TextBlock Text="Nur Diagnose. Keine Druckfreigabe oder Wiederholung. Druckerstatus laut letzter Agent-Meldung." TextWrapping="Wrap" Margin="0,4"/></StackPanel><DataGrid x:Name="AgentStatusGrid" IsReadOnly="True" CanUserAddRows="False" AutoGenerateColumns="True" HorizontalScrollBarVisibility="Auto"/></DockPanel></TabItem><TabItem Header="Druckerstatus"><DockPanel Margin="15"><StackPanel DockPanel.Dock="Top"><TextBlock Text="Druckerübersicht" FontSize="22"/><TextBlock Text="Nur lesende Diagnose. Windows-Status nur für Drucker dieses Clients; andere Clients werden nicht direkt abgefragt." TextWrapping="Wrap" Margin="0,6"/><WrapPanel Margin="0,8"><Button x:Name="PrinterOverviewRefresh" Content="Status aktualisieren" Margin="0,0,10,0"/></WrapPanel><TextBlock x:Name="PrinterOverviewInfo" TextWrapping="Wrap" Margin="0,4"/><TextBlock Text="Übergeben bedeutet nicht physisch gedruckt. Prüffälle werden nicht automatisch nachgedruckt." TextWrapping="Wrap" Margin="0,4"/></StackPanel><DataGrid x:Name="PrinterOverviewGrid" IsReadOnly="True" CanUserAddRows="False" AutoGenerateColumns="True" HorizontalScrollBarVisibility="Auto"/></DockPanel></TabItem><TabItem Header="Druckwarteschlange"><DockPanel Margin="15"><StackPanel DockPanel.Dock="Top"><TextBlock Text="PDF-Druckwarteschlange" FontSize="22"/><TextBlock Text="Lokale oder zentrale PDF-Warteschlange. Keine Versandbuchung. Freigabe und Client-Zuordnung erforderlich." TextWrapping="Wrap" Margin="0,6"/><TextBlock Text="Pfad zu vertrauenswürdiger SumatraPDF.exe"/><TextBox x:Name="PrintRenderer" Margin="0,4"/><CheckBox x:Name="SharedQueue" Content="Zentrale NAS-Warteschlange verwenden" Margin="0,5"/><TextBlock Text="UNC-Pfad (nur dedizierter Druckordner)"/><TextBox x:Name="SharedPath" Margin="0,4"/><TextBlock Text="Eindeutige Druckclient-ID"/><TextBox x:Name="PrintClientId" Margin="0,4"/><WrapPanel><Button x:Name="InstallRenderer" Content="SumatraPDF einrichten" Margin="0,0,8,0"/><Button x:Name="BrowseRenderer" Content="PDF-Programm auswählen" Margin="0,0,8,0"/><Button x:Name="SaveClient" Content="Client-Druckprofile speichern"/></WrapPanel><WrapPanel Margin="0,8"><Button x:Name="QueueRefresh" Content="Aktualisieren" Margin="0,0,8,0"/><Button x:Name="QueueSubmit" Content="Warteschlange übergeben"/></WrapPanel><WrapPanel Margin="0,8"><Button x:Name="PrintTaskInspect" Content="Autostart prüfen" Margin="0,0,8,4"/><Button x:Name="PrintTaskRegister" Content="Deaktiviert registrieren" Margin="0,0,8,4"/><Button x:Name="PrintTaskEnable" Content="Autostart aktivieren" Margin="0,0,8,4"/><Button x:Name="PrintTaskStop" Content="Stoppen + deaktivieren" Margin="0,0,8,4"/><Button x:Name="PrintTaskRemove" Content="Aufgabe entfernen" Margin="0,0,8,4"/></WrapPanel><TextBlock x:Name="PrintTaskInfo" TextWrapping="Wrap" Margin="0,4"/><TextBlock x:Name="QueueInfo" TextWrapping="Wrap" Margin="0,5"/></StackPanel><DataGrid x:Name="QueueGrid" IsReadOnly="True" AutoGenerateColumns="True" CanUserAddRows="False"/></DockPanel></TabItem><TabItem Header="Sendungen"><DockPanel Margin="15"><StackPanel DockPanel.Dock="Top">
<WrapPanel><Button x:Name="ReadShipments" Content="Sendungen laden" Padding="10,5"/><Button x:Name="ReviewOnly" Content="Nur Prüffälle" Padding="10,5" Margin="6,0"/><TextBox x:Name="SearchShipments" Width="180" Margin="6,0"/><Button x:Name="SearchButton" Content="Suchen" Padding="10,5"/></WrapPanel>
<TextBlock x:Name="Statistics" Margin="0,10" TextWrapping="Wrap"/>
</StackPanel><StackPanel DockPanel.Dock="Bottom"><TextBlock x:Name="RecoveryHint" Margin="0,8" TextWrapping="Wrap"/><WrapPanel><Button x:Name="CopyTracking" Content="Sendungsnummer kopieren" Padding="10,5"/><Button x:Name="ReviewExport" Content="Prüfdatei zur Wiederherstellung exportieren" Padding="10,5" Margin="6,0"/><Button x:Name="RecoverPrint" Content="Druckübergabe wiederherstellen" Margin="6,0"/><Button x:Name="QueueLabel" Content="Neuen Nachdruck vormerken" Margin="6,0"/><Button x:Name="OpenLabel" Content="Etikett ansehen / manuell nachdrucken" Padding="10,5"/></WrapPanel></StackPanel>
<DataGrid x:Name="ShipmentGrid" IsReadOnly="True" AutoGenerateColumns="False" SelectionMode="Single" CanUserAddRows="False"><DataGrid.Columns><DataGridTextColumn Header="Paket" Binding="{Binding Paket}"/><DataGridTextColumn Header="Versanddienstleister" Binding="{Binding Carrier}"/><DataGridTextColumn Header="Produkt" Binding="{Binding Produkt}"/><DataGridTextColumn Header="Status" Binding="{Binding Status}" Width="*"/><DataGridTextColumn Header="Druckstatus" Binding="{Binding Druckstatus}" Width="180"/><DataGridTextColumn Header="Sendungsnummer" Binding="{Binding Tracking}"/><DataGridTextColumn Header="Datum" Binding="{Binding Datum}"/></DataGrid.Columns></DataGrid>
</DockPanel></TabItem>
<TabItem Header="Zugangsdaten"><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel Margin="20"><TextBlock Text="Windows DPAPI" FontSize="24"/><TextBlock Text="Nur neue Dateien. An Windows-Konto und Rechner gebunden. Keine API-Aufrufe." TextWrapping="Wrap" Margin="0,8"/><ComboBox x:Name="CredentialCarrier" SelectedIndex="0"><ComboBoxItem Content="DHL – Produktivbetrieb"/><ComboBoxItem Content="GLS – Testbetrieb (Sandbox)"/><ComboBoxItem Content="Hermes – Testbetrieb (Sandbox)"/><ComboBoxItem Content="Hermes – Produktivbetrieb (gesperrt)"/></ComboBox>
<TextBlock Text="API-Schlüssel / Client-ID" Margin="0,8,0,0"/><PasswordBox x:Name="CredId"/><TextBlock Text="Geheimer API-Schlüssel / Client-Secret"/><PasswordBox x:Name="CredSecret"/><TextBlock x:Name="CredUserLabel" Text="DHL Benutzername"/><PasswordBox x:Name="CredUser"/><TextBlock x:Name="CredPasswordLabel" Text="DHL Passwort"/><PasswordBox x:Name="CredPassword"/><Button x:Name="SaveCredential" Content="Neue verschlüsselte Datei speichern" HorizontalAlignment="Left" Margin="0,12" Padding="10,5"/></StackPanel></ScrollViewer></TabItem>
<TabItem Header="System"><ScrollViewer VerticalScrollBarVisibility="Auto"><StackPanel Margin="15">
<TextBlock Text="Windows-Aufgabenplanung und Prozesse" FontSize="22"/>
<WrapPanel Margin="0,8"><Button x:Name="ReadTasks" Content="Status aktualisieren" Margin="0,0,10,0"/><CheckBox x:Name="ServerAutoRefresh" Content="Alle 10 Sekunden aktualisieren" VerticalAlignment="Center" IsChecked="True"/></WrapPanel>
<TextBlock x:Name="ProcessSummary" TextWrapping="Wrap"/>
<TextBlock Text="Server-Diagnose (Sandbox, keine Versandbuchung)" FontWeight="SemiBold" Margin="0,8,0,4"/>
<TextBlock Text="Windows-Ausführungskonto"/><TextBox x:Name="ServerAccount" Margin="0,2,0,5"/>
<TextBlock Text="Lokale Sandbox-Konfigurationsdatei"/><DockPanel Margin="0,2"><Button x:Name="ServerBrowse" DockPanel.Dock="Right" Content="JSON wählen"/><TextBox x:Name="ServerConfig" IsReadOnly="True"/></DockPanel>
<WrapPanel Margin="0,4"><Button x:Name="ServerPlan" Content="Vorschau" Margin="0,0,5,4"/><Button x:Name="ServerRegister" Content="Registrieren (deaktiviert)" Margin="0,0,5,4"/><Button x:Name="ServerEnable" Content="Aktivieren" Margin="0,0,5,4"/><Button x:Name="ServerStart" Content="Starten" Margin="0,0,5,4"/><Button x:Name="ServerStop" Content="Stoppen + deaktivieren" Margin="0,0,5,4"/></WrapPanel>
<TextBlock x:Name="ServerStatus" TextWrapping="Wrap" Margin="0,2,0,6"/>
<TextBox x:Name="ServerPreview" IsReadOnly="True" TextWrapping="Wrap" AcceptsReturn="True" VerticalScrollBarVisibility="Auto" Height="110" Visibility="Collapsed"/>
<TextBlock Text="Windows-Aufgaben" FontWeight="SemiBold" Margin="0,8,0,4"/>
<DataGrid x:Name="TaskGrid" Height="190" IsReadOnly="True" AutoGenerateColumns="False" CanUserAddRows="False" SelectionMode="Single" HorizontalScrollBarVisibility="Auto"><DataGrid.Columns>
<DataGridTextColumn Header="Aufgabe" Binding="{Binding Name}" Width="SizeToCells" MinWidth="250"/>
<DataGridTextColumn Header="Pfad" Binding="{Binding Pfad}" Width="Auto"/>
<DataGridTextColumn Header="Status" Binding="{Binding Status}" Width="100"/>
<DataGridTextColumn Header="Konto" Binding="{Binding Konto}" Width="Auto"/>
<DataGridTextColumn Header="Letzter Start" Binding="{Binding LetzterStart}" Width="145"/>
<DataGridTextColumn Header="Letztes Ergebnis" Binding="{Binding LetzterCode}" Width="SizeToCells" MinWidth="220"/>
</DataGrid.Columns></DataGrid>
<WrapPanel Margin="0,8"><Button x:Name="ServerLogRead" Content="Diagnoseprotokoll lesen" Margin="0,0,5,4"/><Button x:Name="OpenScheduler" Content="Windows-Aufgabenplanung öffnen" Margin="0,0,5,4"/></WrapPanel>
<TextBox x:Name="ServerLog" IsReadOnly="True" TextWrapping="Wrap" AcceptsReturn="True" Height="110" VerticalScrollBarVisibility="Auto"/>
<WrapPanel Margin="0,8"><Button x:Name="CheckRelease" Content="Stabiles Release prüfen" Height="36" VerticalAlignment="Top" Margin="0,0,5,0"/><Button x:Name="OpenReleases" Content="GitHub Releases öffnen" Height="36" VerticalAlignment="Top" Margin="0"/></WrapPanel><TextBlock x:Name="ReleaseInfo" TextWrapping="Wrap"/>
</StackPanel></ScrollViewer></TabItem>
</TabControl></DockPanel></Window>
'@
# Give the GUI its own Windows shell identity instead of the PowerShell host identity.
try{
    if(-not ('JtlShipping.ShellIdentity' -as [type])){
        Add-Type -TypeDefinition @'
using System.Runtime.InteropServices;
namespace JtlShipping {
    public static class ShellIdentity {
        [DllImport("shell32.dll", CharSet=CharSet.Unicode)]
        public static extern int SetCurrentProcessExplicitAppUserModelID(string appId);
    }
}
'@
    }
    $hr=[JtlShipping.ShellIdentity]::SetCurrentProcessExplicitAppUserModelID('NikuTRAX.JTLShippingWorker.Beta')
    if($hr -ne 0){Write-Verbose "Shell identity HRESULT: $hr"}
}catch{Write-Verbose "Shell identity unavailable: $($_.Exception.Message)"}
$window=[Windows.Markup.XamlReader]::Load([System.Xml.XmlNodeReader]::new($xaml))
# Use the installed package icon for the WPF window; source packages may not have one.
try{
    $iconPath=Join-Path (Split-Path $PSScriptRoot -Parent) 'ShippingWorker.ico'
    if(Test-Path -LiteralPath $iconPath -PathType Leaf){
        $decoder=[Windows.Media.Imaging.IconBitmapDecoder]::new([uri]$iconPath,[Windows.Media.Imaging.BitmapCreateOptions]::PreservePixelFormat,[Windows.Media.Imaging.BitmapCacheOption]::OnLoad)
        $window.Icon=$decoder.Frames[0]
    }
}catch{Write-Verbose "Window icon unavailable: $($_.Exception.Message)"}

$ui=@{}
foreach($name in @('HeaderStatus','Message','EnvironmentLabel','Summary','Refresh','Load','Save','Paths','PrinterRows','LayoutMode','StandardPanel','ShippingRoot','ApplyLayout','CreateLayout','LayoutPreview','CheckPaths','CheckWrites','PathIdentity','PathResults','DarkMode','MainTabs','ReadShipments','ReviewOnly','SearchShipments','SearchButton','Statistics','RecoveryHint','CopyTracking','ReviewExport','OpenLabel','ShipmentGrid','CredentialCarrier','CredId','CredSecret','CredUser','CredPassword','SaveCredential','ReadTasks','ProcessSummary','OpenScheduler','OpenReleases','CheckRelease','ReleaseInfo','TaskGrid','ServerAccount','ServerConfig','ServerBrowse','ServerPlan','ServerRegister','ServerEnable','ServerStart','ServerStop','ServerStatus','ServerAutoRefresh','ServerPreview','ServerLogRead','ServerLog','MetricToday','MetricPending','MetricReview','MetricUnreadable','MetricDhl','MetricGls','MetricHermes','MetricUnknownCarrier','MetricPrintPending','MetricPrintReview','MetricAgentReview','MetricOfflinePrinters','DashboardPrintInfo','DashboardShipments','DashboardQueue','DashboardAgents','DashboardWarnings','DashboardWarningInfo','WarningRefresh','WarningCriticalOnly','WarningInfo','WarningGrid','IncidentEnabled','IncidentRefresh','IncidentExport','SupportExport','IncidentOpenOnly','IncidentInfo','IncidentGrid','AutoRefresh','LastRefresh','PrintRenderer','QueueRefresh','QueueSubmit','QueueInfo','QueueGrid','PrintTaskInspect','PrintTaskRegister','PrintTaskEnable','PrintTaskStop','PrintTaskRemove','PrintTaskInfo','PrinterOverviewRefresh','PrinterOverviewInfo','PrinterOverviewGrid','AgentStatusRefresh','AgentAutoRefresh','AgentStatusInfo','AgentStatusGrid','QueueLabel','RecoverPrint','BrowseRenderer','InstallRenderer','SaveClient','SharedQueue','SharedPath','PrintClientId','DhlLabelFormat','DhlReturnFormat','GlsMethods','CheckGlsMethods','HermesMethods','CheckHermesMethods','StationType','StationNumber','StationPost','StationZip','StationCity','StationCheck','StationResult','SampleFolder','SampleBrowse','SampleBuiltIn','SampleProduct','SampleFormat','SampleInfo','SamplePreview','SamplePrinter','SamplePaper','SampleSource','SampleScale','SamplePrint','SampleStatus','SampleCount','SampleImage','SamplePreviewStatus','SampleWarning','SampleZoom','SampleViewport')) { $ui[$name]=$window.FindName($name); if($null -eq $ui[$name]){throw "Missing control $name"} }
$script:config=Read-GuiConfig (Join-Path $repo 'config.example.json')
function Set-DhlFormatControls($config){
    $formats=@(Get-DhlLabelFormats)
    foreach($entry in @(@{Control=$ui.DhlLabelFormat;Key='PrintFormat'},@{Control=$ui.DhlReturnFormat;Key='ReturnPrintFormat'})){
        $value=if($config.PSObject.Properties[$entry.Key]){[string]$config.($entry.Key)}else{''}
        $items=@($formats)
        if($value -and $value -cnotin @($items|ForEach-Object Code)){
            $items+= [pscustomobject]@{Code=$value;Name="Vorhandener API-Wert: $value (nicht validiert)"}
        }
        $entry.Control.ItemsSource=$items
        $entry.Control.SelectedValue=$value
    }
}
Set-DhlFormatControls $script:config
# The grid bindings and selected rows retain their original property names and codes.
$columnLabels=@{
    Id='Auftrags-ID';Reference='Referenz';Printer='Drucker';Client='Druckclient';Status='Status'
    PrinterWaitReason='Wartegrund';CreatedUtc='Erstellt (UTC)';Agent='Druckclient-Status'
    Carrier='Versanddienstleister';Tracking='Sendungsnummer';Pending='Wartend'
    Submitted='Übergeben';Review='Prüffälle';Inflight='In Übergabe';Blocked='Gesperrt'
    Prioritaet='Priorität';ErstmalsUtc='Erstmals (UTC)';ZuletztUtc='Zuletzt (UTC)'
    EndeUtc='Ende (UTC)';LetzteMeldungUtc='Letzte Meldung (UTC)';AlterSekunden='Alter (Sekunden)'
}
foreach($gridName in @('QueueGrid','PrinterOverviewGrid','AgentStatusGrid','IncidentGrid','WarningGrid')){
    $ui[$gridName].Add_AutoGeneratingColumn({
        param($sender,$eventArgs)
        $name=$eventArgs.PropertyName
        if($columnLabels.ContainsKey($name)){$eventArgs.Column.Header=$columnLabels[$name]}
    })
}
$boxes=@{}
$pathLabels=@{}
foreach($name in (Get-GuiPathFields)) {
    $label=[Windows.Controls.TextBlock]::new();$label.Text=Get-GuiPathLabel $name;$label.ToolTip=$name
    $box=[Windows.Controls.TextBox]::new();$box.Margin=[Windows.Thickness]::new(0,4,0,10);$box.Text=[string]$script:config.$name
    [void]$ui.Paths.Children.Add($label);[void]$ui.Paths.Children.Add($box);$boxes[$name]=$box;$pathLabels[$name]=$label
}
function Apply-StandardLayout {
    $plan=New-GuiShippingLayout -Root $ui.ShippingRoot.Text
    foreach($key in (Get-GuiPathFields)){$boxes[$key].Text=[string]$plan.WorkerPaths.$key}
    $ui.LayoutPreview.Text="Gemeinsam: JTL-Export, JTL-Import mit Sicherung, Status und Konfiguration. Je DHL, GLS und Hermes: Versand- und Retourenetiketten, verarbeitete und fehlerhafte Aufträge, Protokolle."
    return $plan
}
$ui.LayoutMode.Add_SelectionChanged({
    $standard=$ui.LayoutMode.SelectedIndex -eq 0
    $ui.StandardPanel.Visibility=if($standard){'Visible'}else{'Collapsed'}
    foreach($key in (Get-GuiPathFields)){$boxes[$key].IsReadOnly=$standard}
    if($standard){try{[void](Apply-StandardLayout)}catch{$ui.Message.Text='Hauptordner prüfen.'}}
})
$ui.ApplyLayout.Add_Click({
    try{[void](Apply-StandardLayout);$ui.Message.Text='Standardpfade übernommen. Keine Ordner erstellt.';Refresh-Summary}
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
            foreach($prop in $plan.Shared.PSObject.Properties){$targets["Gemeinsam / $(Get-GuiPathLabel $prop.Name)"]=[string]$prop.Value}
            foreach($carrier in @('DHL','GLS','HERMES')){foreach($prop in $plan.Carriers.$carrier.PSObject.Properties){$targets["$carrier / $(Get-GuiPathLabel $prop.Name)"]=[string]$prop.Value}}
        }else{
            $config=[ordered]@{}
            foreach($key in (Get-GuiPathFields)){$config[$key]=$boxes[$key].Text;$targets[(Get-GuiPathLabel $key)]=$boxes[$key].Text}
            Test-GuiPaths ([pscustomobject]$config)
        }
        $lines=@(foreach($key in $targets.Keys){
            $r=Test-GuiDirectoryAccess -Path $targets[$key] -WriteProbe:$WriteProbe
            "$key : Erreichbar=$(if($r.Reachable){'Ja'}else{'Nein'}); Auflisten=$(if($r.ListAccess){'Ja'}else{'Nein'}); Schreiben=$($r.WriteAccess) | $($r.Path) | $($r.Detail)"
        })
        $ui.PathResults.Text=$lines -join [Environment]::NewLine
    }catch{$ui.PathResults.Text="Prüfung nicht möglich: $($_.Exception.Message)"}
}
$ui.CheckPaths.Add_Click({Invoke-PathDiagnostics})
$ui.CheckWrites.Add_Click({
    if([Windows.MessageBox]::Show('In den gewählten Ordnern jeweils eine eigene TMP-Testdatei erstellen, lesen und entfernen? Keine Versanddateien werden angefasst.','Schreibprobe','YesNo','Question') -eq 'Yes'){Invoke-PathDiagnostics -WriteProbe}
})
function Get-ScaleCode([string]$Name){switch($Name){'Originalgröße (100 %)'{'noscale'};'An Seite anpassen'{'fit'};'Nur verkleinern'{'shrink'};default{$Name}}}
function Get-ScaleLabel([string]$Code){switch($Code){'noscale'{'Originalgröße (100 %)'};'fit'{'An Seite anpassen'};'shrink'{'Nur verkleinern'};default{$Code}}}
$printRows=@{}
$printers=@()
try { $printers+=@(Get-CimInstance Win32_Printer -ErrorAction Stop|Select-Object -ExpandProperty Name|Sort-Object -Unique) } catch {}
foreach($product in @('DHL Paket DE','DHL Kleinpaket','DHL Paket EU','DHL Warenpost International','DHL Retoure','GLS Paket (gesperrt)','GLS Retoure (gesperrt)','Hermes Paket (gesperrt)','Hermes Retoure (gesperrt)')) {
    if($product -in @('DHL Paket DE','GLS Paket (gesperrt)','Hermes Paket (gesperrt)')){
        $heading=[Windows.Controls.Border]::new();$heading.CornerRadius=[Windows.CornerRadius]::new(5);$heading.Padding=[Windows.Thickness]::new(12,6,12,6);$heading.Margin=[Windows.Thickness]::new(0,8,0,8)
        $brand=[Windows.Controls.TextBlock]::new();$brand.FontSize=20;$brand.FontWeight=[Windows.FontWeights]::Bold
        $converter=[Windows.Media.BrushConverter]::new()
        if($product.StartsWith('DHL')){$brand.Text='DHL';$heading.Background=$converter.ConvertFromString('#FFCC00');$brand.Foreground=$converter.ConvertFromString('#BA0C2F')}elseif($product.StartsWith('Hermes')){$brand.Text='Hermes - gesperrt';$heading.Background=$converter.ConvertFromString('#0088A8');$brand.Foreground=[Windows.Media.Brushes]::White}else{$brand.Text='GLS - gesperrt';$heading.Background=$converter.ConvertFromString('#162A7B');$brand.Foreground=[Windows.Media.Brushes]::White}
        $heading.Child=$brand;[void]$ui.PrinterRows.Children.Add($heading)
    }
    $card=[Windows.Controls.Border]::new();$card.SetResourceReference([Windows.Controls.Border]::BackgroundProperty,'Canvas');$card.SetResourceReference([Windows.Controls.Border]::BorderBrushProperty,'Line');$card.BorderThickness=[Windows.Thickness]::new(1);$card.CornerRadius=[Windows.CornerRadius]::new(6);$card.Padding=[Windows.Thickness]::new(10);$card.Margin=[Windows.Thickness]::new(0,0,0,6)
    $body=[Windows.Controls.StackPanel]::new();$card.Child=$body
    $label=[Windows.Controls.TextBlock]::new();$label.Text=$product;$label.FontWeight=[Windows.FontWeights]::SemiBold
    $mode=[Windows.Controls.ComboBox]::new();$mode.HorizontalAlignment='Stretch';$mode.Margin=[Windows.Thickness]::new(0,4,0,0);$mode.ItemsSource=@('Nur PDF speichern','PDF speichern und automatisch drucken','PDF speichern und manuell drucken');$mode.SelectedIndex=0
    $details=[Windows.Controls.StackPanel]::new();$details.Margin=[Windows.Thickness]::new(0,7,0,0);$details.Visibility='Collapsed'
    $printerLabel=[Windows.Controls.TextBlock]::new();$printerLabel.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty,'Ink');$printerLabel.Margin=[Windows.Thickness]::new(0,6,0,3);$printerLabel.Text='Drucker'
    $printer=[Windows.Controls.ComboBox]::new();$printer.HorizontalAlignment='Stretch';$printer.Margin=[Windows.Thickness]::new(0,3,0,3);$printer.ItemsSource=$printers;$printer.SelectedIndex=-1
    $fullName=[Windows.Controls.TextBlock]::new();$fullName.TextWrapping='Wrap';$fullName.FontSize=12;$fullName.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty,'Muted');$fullName.Text='Bitte Drucker auswählen.'
    $printer.Tag=$fullName
    $printer.Add_SelectionChanged({param($sender,$eventArgs) $name=[string]$sender.SelectedItem;$sender.ToolTip=$name;$sender.Tag.Name.Text=if($name){$name}else{'Bitte Drucker auswählen.'}})
    $line=[Windows.Controls.WrapPanel]::new();$line.Margin=[Windows.Thickness]::new(0,6,0,0)
    $format=[Windows.Controls.ComboBox]::new();$format.Width=155;$format.Margin=[Windows.Thickness]::new(0,0,8,0);$format.ItemsSource=@('Original','A4','A5','A6','100 x 150 mm','102 x 152 mm');$format.SelectedIndex=0
    $test=[Windows.Controls.Button]::new();$test.Content='Testdruck';$test.Padding=[Windows.Thickness]::new(10,5,10,5)
    $source=[Windows.Controls.ComboBox]::new();$source.ItemsSource=@('Default');$source.SelectedIndex=0
    $scale=[Windows.Controls.ComboBox]::new();$scale.ItemsSource=@('Originalgröße (100 %)','An Seite anpassen','Nur verkleinern');$scale.SelectedIndex=0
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
            if($size.Count -ne 1){throw 'Papierformat nicht eindeutig.'}
            if([Windows.MessageBox]::Show("PDF-Testseite an $p ($name) senden? Kein Versandlabel.",'Testdruck','YesNo','Question') -eq 'Yes'){
                $tmp=Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString('N')+'.pdf')
                try{
                    [void](New-ClientTestPdf -Path $tmp -WidthMm ($size[0].Width*0.254) -HeightMm ($size[0].Height*0.254))
                    $q=Join-Path ([IO.Path]::GetTempPath()) ('JTL-PrintTest-'+[guid]::NewGuid().ToString('N'))
                    [void](New-PrintQueueJob -QueuePath $q -PdfPath $tmp -PrinterName $p -Reference 'TEST' -PaperFormat $f -PaperSource ([string]$sender.Tag.Source.SelectedItem) -Scaling (Get-ScaleCode ([string]$sender.Tag.Scale.SelectedItem)))
                    $result=@(Invoke-PrintQueue -QueuePath $q -SumatraPath $ui.PrintRenderer.Text -Submit)
                    $ui.Message.Text="PDF-Teststatus: $(Get-GuiStatusLabel $result[0].Status); physischer Druck nicht bestätigt."
                }finally{if(Test-Path -LiteralPath $tmp){Remove-Item -LiteralPath $tmp -Force}}
            }
        }catch{$ui.Message.Text="PDF-Test fehlgeschlagen: $($_.Exception.Message)"}
    })
    $mode.Tag=$details
    $mode.Add_SelectionChanged({param($sender,$eventArgs) $sender.Tag.Visibility=if($sender.SelectedIndex -gt 0){'Visible'}else{'Collapsed'}})
    foreach($control in @($format,$test)){[void]$line.Children.Add($control)}
    $paperLabel=[Windows.Controls.TextBlock]::new();$paperLabel.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty,'Ink');$paperLabel.Margin=[Windows.Thickness]::new(0,6,0,3);$paperLabel.Text='Papierformat'
    $sourceLabel=[Windows.Controls.TextBlock]::new();$sourceLabel.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty,'Ink');$sourceLabel.Margin=[Windows.Thickness]::new(0,6,0,3);$sourceLabel.Text='Papierzufuhr'
    $scaleLabel=[Windows.Controls.TextBlock]::new();$scaleLabel.SetResourceReference([Windows.Controls.TextBlock]::ForegroundProperty,'Ink');$scaleLabel.Margin=[Windows.Thickness]::new(0,6,0,3);$scaleLabel.Text='Skalierung'
    foreach($control in @($printerLabel,$printer,$fullName,$paperLabel,$line,$sourceLabel,$source,$scaleLabel,$scale)){[void]$details.Children.Add($control)}
    foreach($control in @($label,$mode,$details)){[void]$body.Children.Add($control)}
    $printRows[$product]=@{Printer=$printer;Format=$format;Mode=$mode;Test=$test;Details=$details;Source=$source;Scale=$scale}
    [void]$ui.PrinterRows.Children.Add($card)
}

# Local sandbox sample library. No carrier API and no shared production queue.
$script:sampleProducts=[ordered]@{'DHL Paket DE'='V01PAK';'DHL Kleinpaket'='V62KP';'DHL Paket EU'='V53WPAK';'DHL Warenpost International'='V66WPI';'DHL Retoure'='RETOURE'}
$script:sampleFormats=@('A4','910-300-700','910-300-700-oz','910-300-300','910-300-300-oz','910-300-710','910-300-600','910-300-610','910-300-400','910-300-410','100x70mm')
$script:sampleFolderSetting=Join-Path $env:LOCALAPPDATA 'JTL-Shipping-Worker\sample-folder.txt'
$script:bundledSampleFolder=Join-Path $PSScriptRoot 'TestLabels'
function Get-SampleFormatCodes([string]$Product){
    if($Product -eq 'RETOURE'){'DE';'DE_QR'}else{$script:sampleFormats|Where-Object {$_ -ne '100x70mm' -or $Product -in @('V62KP','V66WPI')}}
}
function Update-SampleZoom {
    $z=[string]$ui.SampleZoom.SelectedItem
    $img=$ui.SampleImage
    if($z -eq 'Einpassen' -or -not $img.Source){
        $img.Width=[double]::NaN;$img.Height=[double]::NaN
        $ui.SampleViewport.HorizontalScrollBarVisibility='Disabled';$ui.SampleViewport.VerticalScrollBarVisibility='Disabled'
    }else{
        $factor=[double]($z.TrimEnd('%'))/100
        $img.Width=$script:samplePageWidth*$factor;$img.Height=$script:samplePageHeight*$factor
        $ui.SampleViewport.HorizontalScrollBarVisibility='Auto';$ui.SampleViewport.VerticalScrollBarVisibility='Auto'
    }
}
function Update-SamplePaperWarning {
    $ui.SampleWarning.Text=''
    if(-not $ui.SampleImage.Source -or -not $ui.SamplePrinter.SelectedItem){return}
    try{
        $profile=Get-ClientPrinterProfile ([string]$ui.SamplePrinter.SelectedItem)
        $paper=[string]$ui.SamplePaper.SelectedItem
        if($paper -eq 'Original'){$paper=$profile.DefaultPaper}
        $size=@($profile.Papers|Where-Object Name -CEQ $paper)
        if($size.Count -ne 1){$ui.SampleWarning.Text='Papierabmessungen nicht eindeutig prüfbar.';return}
        $pdf=@(($script:samplePageWidth*25.4/96),($script:samplePageHeight*25.4/96))|Sort-Object
        $media=@(($size[0].Width*0.254),($size[0].Height*0.254))|Sort-Object
        if([math]::Abs($pdf[0]-$media[0]) -gt 2 -or [math]::Abs($pdf[1]-$media[1]) -gt 2){$ui.SampleWarning.Text='Achtung: PDF-Seitengröße und Druckerpapier weichen ab. Vor Testdruck prüfen.'}
    }catch{$ui.SampleWarning.Text='Papierformat konnte nicht geprüft werden.'}
}
function Update-SampleCount {
    $count=0;$folder=$ui.SampleFolder.Text.Trim()
    if($folder -and [IO.Path]::IsPathRooted($folder)){
        foreach($p in $script:sampleProducts.Values){foreach($f in (Get-SampleFormatCodes $p)){if(Test-Path -LiteralPath (Join-Path $folder ($p+'_'+$f+'.pdf')) -PathType Leaf){$count++}}}
    }
    $ui.SampleCount.Text="$count / 44 Musterdateien vorhanden (Dateinamenprüfung)"
}
function Set-SampleDefaultFormat {
    $p=[string]$ui.SampleProduct.SelectedItem
    $control=if($p -eq 'DHL Retoure'){$ui.DhlReturnFormat}else{$ui.DhlLabelFormat}
    $code=[string]$control.SelectedValue
    if($code){foreach($item in $ui.SampleFormat.Items){if($item.Tag -eq $code){$ui.SampleFormat.SelectedItem=$item;return}}}
}
function Set-SampleProfile {
    $key=[string]$ui.SampleProduct.SelectedItem
    if(-not $printRows.ContainsKey($key)){return}
    $r=$printRows[$key]
    if($r.Printer.SelectedItem){
        $ui.SamplePrinter.SelectedItem=$r.Printer.SelectedItem
        if($ui.SamplePaper.Items.Contains($r.Format.SelectedItem)){$ui.SamplePaper.SelectedItem=$r.Format.SelectedItem}
        if($ui.SampleSource.Items.Contains($r.Source.SelectedItem)){$ui.SampleSource.SelectedItem=$r.Source.SelectedItem}
        if($r.Scale.SelectedItem){foreach($item in $ui.SampleScale.Items){if($item.Tag -eq (Get-ScaleCode ([string]$r.Scale.SelectedItem))){$ui.SampleScale.SelectedItem=$item;break}}}
    }
}
function Save-SampleFolder {
    if($SmokeTest){return}
    $folder=$ui.SampleFolder.Text.Trim()
    if(-not $folder -or -not [IO.Path]::IsPathRooted($folder) -or -not (Test-Path -LiteralPath $folder -PathType Container)){return}
    [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($script:sampleFolderSetting))
    if($folder -ieq $script:bundledSampleFolder){$folder='@BUILTIN@'}
    [IO.File]::WriteAllText($script:sampleFolderSetting,$folder,[Text.Encoding]::UTF8)
}
function Get-SelectedSamplePath {
    $product=$script:sampleProducts[[string]$ui.SampleProduct.SelectedItem]
    $format=[string]$ui.SampleFormat.SelectedItem.Tag
    if(-not $product -or -not $format){return}
    if($product -eq 'RETOURE'){
        if($format -notin @('DE','DE_QR')){return}
    }elseif($format -notin $script:sampleFormats){return}
    $folder=$ui.SampleFolder.Text.Trim()
    if(-not $folder -or -not [IO.Path]::IsPathRooted($folder)){return}
    $file=Join-Path $folder ($product+'_'+$format+'.pdf')
    if(-not (Test-Path -LiteralPath $file -PathType Leaf)){return}
    $file
}
$script:samplePreviewToolRoot=$null
$script:samplePreviewTool=$null
function Close-SamplePreviewTool {
    if($script:samplePreviewToolRoot -and (Test-Path -LiteralPath $script:samplePreviewToolRoot -PathType Container)){
        Remove-Item -LiteralPath $script:samplePreviewToolRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
    $script:samplePreviewToolRoot=$null;$script:samplePreviewTool=$null
}
$window.Add_Closed({Close-SamplePreviewTool})
function Initialize-SamplePreviewTool {
    if($script:samplePreviewTool -and (Test-Path -LiteralPath $script:samplePreviewTool -PathType Leaf)){return}
    Close-SamplePreviewTool
    # Compile only our installed, manifest-managed source; no download or third-party PDF engine.
    $source=Join-Path $PSScriptRoot 'PdfPreviewNative.cs'
    $runtime=[Runtime.InteropServices.RuntimeEnvironment]::GetRuntimeDirectory()
    $compiler=Join-Path $runtime 'csc.exe'
    $metadata=Join-Path $env:SystemRoot 'System32\WinMetadata'
    if(-not (Test-Path -LiteralPath $compiler -PathType Leaf) -or -not (Test-Path -LiteralPath $source -PathType Leaf) -or -not (Test-Path -LiteralPath $metadata -PathType Container)){
        throw 'Windows-PDF-Vorschau benötigt .NET Framework und Windows-Runtime-Metadaten. PDF separat öffnen.'
    }
    # Use the installed split WinMD metadata. The framework assembly provides
    # projected value types (Windows.Foundation.Size); the helper does not use AsTask.
    Add-Type -AssemblyName System.Runtime.WindowsRuntime
    $refs=@([System.WindowsRuntimeSystemExtensions].Assembly.Location)
    $refs+=@(Get-ChildItem -LiteralPath $metadata -Filter '*.winmd' -File|ForEach-Object FullName)
    # Resolve framework facade assemblies by identity. They may be in the GAC rather
    # than next to the runtime/compiler (especially on Windows Server).
    foreach($name in @('System.Runtime','System.Threading.Tasks','System.IO','System.Runtime.InteropServices.WindowsRuntime')){
        $resolved=$null
        try{
            $assembly=[Reflection.Assembly]::Load("$name, Version=4.0.0.0, Culture=neutral, PublicKeyToken=b03f5f7f11d50a3a")
            if($assembly.Location -and (Test-Path -LiteralPath $assembly.Location -PathType Leaf)){$resolved=$assembly.Location}
        }catch{}
        if(-not $resolved){
            $candidates=@((Join-Path (Join-Path $runtime 'Facades') ($name+'.dll')),(Join-Path $runtime ($name+'.dll')))
            foreach($gac in @('GAC_MSIL','GAC_64','GAC_32')){
                $base=Join-Path (Join-Path (Join-Path $env:SystemRoot 'Microsoft.NET\assembly') $gac) $name
                if(Test-Path -LiteralPath $base -PathType Container){
                    $candidates+=@(Get-ChildItem -LiteralPath $base -Filter ($name+'.dll') -File -Recurse|Sort-Object FullName -Descending|ForEach-Object FullName)
                }
            }
            $pf=[Environment]::GetFolderPath('ProgramFilesX86')
            if($pf){
                $referenceRoot=Join-Path $pf 'Reference Assemblies\Microsoft\Framework\.NETFramework'
                if(Test-Path -LiteralPath $referenceRoot -PathType Container){
                    $candidates+=@(Get-ChildItem -LiteralPath $referenceRoot -Directory|Sort-Object Name -Descending|ForEach-Object {Join-Path (Join-Path $_.FullName 'Facades') ($name+'.dll')})
                }
            }
            $resolved=@($candidates|Where-Object {Test-Path -LiteralPath $_ -PathType Leaf}|Select-Object -First 1)[0]
        }
        if($resolved){$refs+=$resolved}
        elseif($name -eq 'System.Runtime'){throw 'System.Runtime-Frameworkreferenz für die Windows-PDF-Vorschau fehlt.'}
    }
    if(-not ($refs|Where-Object {$_ -like '*Windows.Data.winmd'})){throw 'Windows-PDF-Metadaten fehlen.'}
    $script:samplePreviewToolRoot=Join-Path ([IO.Path]::GetTempPath()) ('JtlPdfPreview-'+[guid]::NewGuid().ToString('N'))
    [void][IO.Directory]::CreateDirectory($script:samplePreviewToolRoot)
    $exe=Join-Path $script:samplePreviewToolRoot 'PdfPreviewNative.exe'
    try{
        $compilerArgs=@('/nologo','/target:exe','/optimize+','/platform:anycpu',('/out:'+$exe))
        $compilerArgs+=@($refs|Select-Object -Unique|ForEach-Object {'/reference:'+$_})
        $compilerArgs+=$source
        $messages=@(& $compiler @compilerArgs 2>&1)
        if($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $exe -PathType Leaf)){
            throw ('Windows-PDF-Hilfsprogramm konnte nicht erstellt werden: '+($messages|Out-String))
        }
        $script:samplePreviewTool=$exe
    }catch{Close-SamplePreviewTool;throw}
}
function Get-SamplePdfPreview([string]$Path) {
    Initialize-SamplePreviewTool
    # Keep native WinRT / COM work in a separate, normally terminating process.
    $output=Join-Path $script:samplePreviewToolRoot ([guid]::NewGuid().ToString('N')+'.png')
    $process=[Diagnostics.Process]::new()
    try{
        $process.StartInfo.FileName=$script:samplePreviewTool
        $process.StartInfo.Arguments='"'+[IO.Path]::GetFullPath($Path)+'" "'+$output+'"'
        $process.StartInfo.UseShellExecute=$false
        $process.StartInfo.CreateNoWindow=$true
        $process.StartInfo.RedirectStandardOutput=$true
        $process.StartInfo.RedirectStandardError=$true
        if(-not $process.Start()){throw 'PDF-Hilfsprogramm konnte nicht gestartet werden.'}
        $stdout=$process.StandardOutput.ReadToEndAsync()
        $stderr=$process.StandardError.ReadToEndAsync()
        if(-not $process.WaitForExit(60000)){
            $process.Kill();$process.WaitForExit()
            throw 'Zeitüberschreitung der PDF-Vorschau.'
        }
        $result=$stdout.GetAwaiter().GetResult().Trim()
        $detail=$stderr.GetAwaiter().GetResult().Trim()
        if($process.ExitCode -ne 0){throw "PDF-Hilfsprogramm fehlgeschlagen (Exit $($process.ExitCode)): $detail"}
        $parts=$result.Split(';')
        if($parts.Count -ne 2){throw 'Ungültige PDF-Seitenmaße.'}
        $culture=[Globalization.CultureInfo]::InvariantCulture
        $w=[double]::Parse($parts[0],$culture);$h=[double]::Parse($parts[1],$culture)
        if($w -le 0 -or $h -le 0 -or [double]::IsNaN($w) -or [double]::IsNaN($h) -or [double]::IsInfinity($w) -or [double]::IsInfinity($h)){throw 'Ungültige PDF-Seitenmaße.'}
        $file=Get-Item -LiteralPath $output
        if($file.Length -lt 8 -or $file.Length -gt 67108864){throw 'Ungültige PDF-Vorschaudatei.'}
        $managedImage=[IO.MemoryStream]::new([IO.File]::ReadAllBytes($output),$false)
        try{
            $bitmap=[Windows.Media.Imaging.BitmapImage]::new()
            $bitmap.BeginInit();$bitmap.CacheOption='OnLoad';$bitmap.StreamSource=$managedImage;$bitmap.EndInit();$bitmap.Freeze()
            $script:samplePageWidth=$w;$script:samplePageHeight=$h
            return $bitmap
        }finally{$managedImage.Dispose()}
    }finally{
        $process.Dispose()
        if(Test-Path -LiteralPath $output -PathType Leaf){Remove-Item -LiteralPath $output -Force}
    }
}

function Update-SampleInfo {
    $ui.SamplePreview.IsEnabled=$false;$ui.SamplePrint.IsEnabled=$false;$ui.SampleImage.Source=$null;$ui.SamplePreviewStatus.Text='';$ui.SampleWarning.Text='';
    try{
        $file=Get-SelectedSamplePath
        if(-not $file){$ui.SampleInfo.Text='Musterdatei fehlt. Bitte lokalen PDF-Ordner auswählen.';return}
        $stream=[IO.File]::OpenRead($file)
        try{$header=New-Object byte[] 5;if($stream.Read($header,0,5) -ne 5 -or [Text.Encoding]::ASCII.GetString($header) -cne '%PDF-'){throw 'Ungültiger PDF-Dateikopf.'}}finally{$stream.Dispose()}
        $format=[string]$ui.SampleFormat.SelectedItem.Tag
        $dimensions=switch -Regex ($format){
            '^A4$|^DE_QR$'{'297 x 210 mm';break}
            '^DE$'{'210 x 297 mm';break}
            '^910-300-(700|300)(-oz)?$'{'148.5 x 210 mm';break}
            '^910-300-710$'{'105 x 203 mm';break}
            '^910-300-6(00|10)$'{'99 x 200 mm';break}
            '^910-300-4(00|10)$'{'100 x 149 mm';break}
            '^100x70mm$'{if([string]$ui.SampleProduct.SelectedItem -eq 'DHL Warenpost International'){'99 x 70 mm'}else{'100 x 70 mm'};break}
        }
        $ui.SampleInfo.Text=[IO.Path]::GetFileName($file)+' | Referenzmaß (Testformat): '+$dimensions+' | '+((Get-Item -LiteralPath $file).Length)+' Bytes'
        $ui.SamplePreview.IsEnabled=$true;$ui.SamplePrint.IsEnabled=$true
        # Do not initialize the native WinRT PDF renderer during startup or headless WPF construction tests.
        if(-not $script:samplePreviewTestActive -and ($SmokeTest -or -not $window.IsVisible -or $ui.MainTabs.SelectedItem.Header -ne 'Musteretiketten')){return}
        try{$ui.SampleImage.Source=Get-SamplePdfPreview $file;Update-SampleZoom;Update-SamplePaperWarning}catch{$ui.SamplePreviewStatus.Text='Vorschau: '+$_.Exception.Message; $ui.SamplePreviewStatus.ToolTip=$_.Exception.ToString()}
    }catch{$ui.SampleInfo.Text=$_.Exception.Message}
}
$ui.SampleFolder.Text=$script:bundledSampleFolder
if(-not $SmokeTest -and (Test-Path -LiteralPath $script:sampleFolderSetting)){try{$savedSampleFolder=[IO.File]::ReadAllText($script:sampleFolderSetting).Trim();if($savedSampleFolder -and $savedSampleFolder -cne '@BUILTIN@'){$ui.SampleFolder.Text=$savedSampleFolder}}catch{}}
$ui.SampleZoom.ItemsSource=@('Einpassen','100%','150%','200%');$ui.SampleZoom.SelectedIndex=0;$ui.SampleZoom.Add_SelectionChanged({Update-SampleZoom})
$ui.SamplePaper.Add_SelectionChanged({Update-SamplePaperWarning})
$ui.SampleProduct.ItemsSource=@($script:sampleProducts.Keys)
$ui.SamplePrinter.ItemsSource=$printers
$ui.SamplePaper.ItemsSource=@('Original');$ui.SamplePaper.SelectedIndex=0
$ui.SampleSource.ItemsSource=@('Default');$ui.SampleSource.SelectedIndex=0
$ui.SampleScale.ItemsSource=@(foreach($entry in @(@('noscale','Originalgröße (100 %)'),@('fit','An Seite anpassen'),@('shrink','Nur verkleinern'))){$item=[Windows.Controls.ComboBoxItem]::new();$item.Tag=$entry[0];$item.Content=$entry[1];$item});$ui.SampleScale.SelectedIndex=0
$ui.SampleProduct.Add_SelectionChanged({
    $p=$script:sampleProducts[[string]$ui.SampleProduct.SelectedItem]
    $ui.SampleFormat.ItemsSource=@(foreach($code in (Get-SampleFormatCodes $p)){
        $name=switch($code){'DE'{'Retoure DE (A4)'};'DE_QR'{'Mobiler QR-Code (PDF)'};default{(Get-DhlLabelFormats|Where-Object Code -eq $code).Name}}
        $item=[Windows.Controls.ComboBoxItem]::new();$item.Tag=$code;$short=switch -Regex ($code){'^A4$'{'A4 Normalpapier';break};'700-oz$'{'A5 ohne Zusatz';break};'700$'{'A5 mit Zusatz';break};'300-oz$'{'A5 kompakt ohne Zusatz';break};'300$'{'A5 kompakt';break};'710$'{'Laser schmal';break};'6[01]0$'{'Thermo lang';break};'4[01]0$'{'Thermo kompakt';break};default{$name}}
        $item.Content="$code | $short";$item.ToolTip=$name;$item
    })
    Set-SampleProfile
    $ui.SampleFormat.SelectedIndex=0
    Set-SampleDefaultFormat
    Update-SampleInfo
})
$ui.SampleFormat.Add_SelectionChanged({Update-SampleInfo})
$ui.SampleFolder.Add_TextChanged({Update-SampleCount;Update-SampleInfo})
$ui.SampleFolder.Add_LostFocus({try{Save-SampleFolder}catch{$ui.SampleStatus.Text=$_.Exception.Message}})
$ui.SampleBrowse.Add_Click({
    $d=[Microsoft.Win32.OpenFileDialog]::new();$d.Filter='PDF (*.pdf)|*.pdf'
    if($d.ShowDialog() -eq $true){$ui.SampleFolder.Text=[IO.Path]::GetDirectoryName($d.FileName);try{Save-SampleFolder}catch{$ui.SampleStatus.Text=$_.Exception.Message}}
})
$ui.SampleBuiltIn.Add_Click({
    $ui.SampleFolder.Text=$script:bundledSampleFolder
    try{Save-SampleFolder}catch{$ui.SampleStatus.Text=$_.Exception.Message}
})
$ui.SamplePrinter.Add_SelectionChanged({
    try{
        $p=Get-ClientPrinterProfile ([string]$ui.SamplePrinter.SelectedItem)
        $ui.SamplePaper.ItemsSource=@('Original')+@($p.Papers|ForEach-Object Name|Sort-Object -Unique)
        $ui.SampleSource.ItemsSource=@('Default')+@($p.Sources|ForEach-Object Name|Sort-Object -Unique)
        $ui.SamplePaper.SelectedIndex=0;$ui.SampleSource.SelectedIndex=0
    }catch{$ui.SampleStatus.Text=$_.Exception.Message}
})
$ui.SamplePreview.Add_Click({try{$f=Get-SelectedSamplePath;if($f){Start-Process -FilePath $f}}catch{$ui.SampleStatus.Text=$_.Exception.Message}})
$ui.SamplePrint.Add_Click({
    try{
        $f=Get-SelectedSamplePath;if(-not $f){throw 'Musterdatei fehlt.'}
        $p=[string]$ui.SamplePrinter.SelectedItem;if(-not $p){throw 'Drucker auswählen.'}
        $paper=[string]$ui.SamplePaper.SelectedItem
        Update-SamplePaperWarning
        if($ui.SampleWarning.Text){if([Windows.MessageBox]::Show($ui.SampleWarning.Text+ " Trotzdem Testdruck fortsetzen?", "Papierformat", "YesNo", "Warning") -ne "Yes"){return}}
        if([Windows.MessageBox]::Show("Testetikett an $p ($paper) senden? Keine Versandbuchung. Nicht für Versand verwenden.",'Muster-Testdruck','YesNo','Question') -ne 'Yes'){return}
        $q=Join-Path ([IO.Path]::GetTempPath()) ('JTL-SampleTest-'+[guid]::NewGuid().ToString('N'))
        [void](New-PrintQueueJob -QueuePath $q -PdfPath $f -PrinterName $p -Reference 'SAMPLE-TEST' -PaperFormat $paper -PaperSource ([string]$ui.SampleSource.SelectedItem) -Scaling ([string]$ui.SampleScale.SelectedItem.Tag))
        $result=@(Invoke-PrintQueue -QueuePath $q -SumatraPath $ui.PrintRenderer.Text -Submit)
        $ui.SampleStatus.Text="Status: $(Get-GuiStatusLabel $result[0].Status); physischer Druck nicht bestätigt. Lokale Testwarteschlange: $q"
    }catch{$ui.SampleStatus.Text=$_.Exception.Message}
})
$ui.SampleProduct.SelectedIndex=0
Update-SampleCount
$ui.MainTabs.Add_SelectionChanged({
    param($sender,$eventArgs)
    if(-not $SmokeTest -and $eventArgs.Source -eq $ui.MainTabs -and $ui.MainTabs.SelectedItem.Header -eq 'Musteretiketten'){Update-SampleInfo}
})

function Update-HeaderStatus {
    $dark=($ui.DarkMode.IsChecked -eq $true)
    $environment=[string]$script:config.Environment
    $label='Konfiguration: unbekannt'
    $color=if($dark){'#B6C5D8'}else{'#526579'}
    switch ($environment) {
        'Sandbox' {$label='Testbetrieb (Sandbox)';$color=if($dark){'#FACC15'}else{'#8A6100'}}
        'Production' {$label='Produktivkonfiguration';$color=if($dark){'#86EFAC'}else{'#166534'}}
    }
    $ui.HeaderStatus.Text="Community Edition | v1.19-dev (Hermes gesperrt) | $label"
    $ui.HeaderStatus.Foreground=([Windows.Media.BrushConverter]::new()).ConvertFromString($color)
}
$script:incidentRows=@()
$script:incidentLoaded=$false
$script:lastDiagnosticDashboard=$null
function Update-IncidentView {
    $rows=@($script:incidentRows)
    if($ui.IncidentOpenOnly.IsChecked){$rows=@($rows|Where-Object Status -CEQ 'Offen')}
    $ui.IncidentGrid.ItemsSource=$rows
    $ui.IncidentExport.IsEnabled=($script:incidentLoaded -and $ui.IncidentEnabled.IsChecked -and $rows.Count -gt 0)
    if(-not $ui.IncidentEnabled.IsChecked){$ui.IncidentInfo.Text='Lokale Aufzeichnung deaktiviert. Vorhandene Dateien bleiben erhalten.';return}
    if(-not $script:incidentLoaded){$ui.IncidentInfo.Text='Keine auswertbare Protokollabfrage. Vorhandene Dateien bleiben erhalten.';return}
    $open=@($script:incidentRows|Where-Object Status -CEQ 'Offen').Count
    $ui.IncidentInfo.Text="$($rows.Count) angezeigte Fälle | $open offen | Zeitangaben UTC"
}
$script:warningRows=@()
$script:warningLoaded=$false
function Update-WarningView {
    $rows=@($script:warningRows)
    if($ui.WarningCriticalOnly.IsChecked){$rows=@($rows|Where-Object Prioritaet -CEQ 'Kritisch')}
    $ui.WarningGrid.ItemsSource=$rows
    if(-not $script:warningLoaded){
        $ui.WarningInfo.Text='Noch keine auswertbare Abfrage.'
        $ui.DashboardWarningInfo.Text='Warnstatus unbekannt'
        return
    }
    $critical=@($script:warningRows|Where-Object Prioritaet -CEQ 'Kritisch').Count
    $warning=@($script:warningRows|Where-Object Prioritaet -CEQ 'Warnung').Count
    $ui.WarningInfo.Text="$($rows.Count) angezeigte Meldungen | $critical kritisch | $warning Warnungen | Stand: $($script:warningReadTime)"
    $ui.DashboardWarningInfo.Text="$critical kritisch / $warning Warnungen"
}
function Refresh-Summary {
    $metricMap=[ordered]@{MetricToday='Today';MetricPending='Unconfirmed';MetricReview='ShipmentReview';MetricUnreadable='ShipmentUnreadable';MetricPrintPending='PrintPending';MetricPrintReview='PrintReview';MetricAgentReview='AgentReview';MetricOfflinePrinters='OfflinePrinters'}
    $carrierMap=@{DHL='MetricDhl';GLS='MetricGls';HERMES='MetricHermes';Unbekannt='MetricUnknownCarrier'}
    foreach($key in @($metricMap.Keys)+@($carrierMap.Values)){$ui[$key].Text=[string][char]0x2013}
    $ui.Summary.Text='Versandstatus nicht verfügbar.'
    $ui.DashboardPrintInfo.Text='Druck- und Agentstatus nicht verfügbar.'
    $script:warningRows=@();$script:warningLoaded=$false
    $script:lastDiagnosticDashboard=$null;$ui.SupportExport.IsEnabled=$false
    Update-WarningView
    $script:incidentRows=@();$script:incidentLoaded=$false
    Update-IncidentView
    try {
        $environment=[string]$script:config.Environment
        $environmentDisplay=switch($environment){'Sandbox'{'Testbetrieb (Sandbox)'};'Production'{'Produktivbetrieb'};default{'Unbekannt'}}
        $ui.EnvironmentLabel.Text="Umgebung aus geladener Konfiguration: $environmentDisplay"
        Update-HeaderStatus
        $shipments=@();$jobs=@();$agents=@()
        $shipAvailable=$false;$queueAvailable=$false;$agentAvailable=$false
        $scope=if($ui.SharedQueue.IsChecked){'NAS-Warteschlange'}else{'Lokale Warteschlange'}
        try{
            $shipments=@(Get-GuiShipments -StatePath $boxes.StatePath.Text -Environment $environment -ErrorAction Stop)
            $shipAvailable=$true
        }catch{}
        try{
            $q=Get-QueueSelection
            if(Test-Path -LiteralPath $q.Path -PathType Container){
                $jobs=@(Get-PrintQueue -QueuePath $q.Path -ErrorAction Stop)
                $queueAvailable=$true
                if($ui.SharedQueue.IsChecked){
                    $expected=@($q.Client)+@($jobs|ForEach-Object Client)
                    if($script:config.PSObject.Properties['SharedPrintQueuePath'] -and $script:config.SharedPrintQueuePath -ieq $q.Path -and $script:config.PSObject.Properties['SharedPrintRoutes']){
                        $expected+=@($script:config.SharedPrintRoutes|ForEach-Object Client)
                    }
                    try{
                        $agents=@(Get-PrintAgentHeartbeatRows -QueuePath $q.Path -ExpectedClients @($expected|Where-Object {$_}|Sort-Object -Unique))
                        $agentAvailable=$true
                    }catch{}
                }
            }
        }catch{}
        $s=Get-GuiDashboard -Environment $environment -Shipments $shipments -Jobs $jobs -AgentRows $agents -ShipmentAvailable $shipAvailable -QueueAvailable $queueAvailable -AgentAvailable $agentAvailable
        foreach($key in $metricMap.Keys){$value=$s.($metricMap[$key]);if($null -ne $value){$ui[$key].Text=[string]$value}}
        foreach($r in $s.Carriers){if($null -ne $r.HeuteBereitgestellt){$ui[$carrierMap[$r.Carrier]].Text=[string]$r.HeuteBereitgestellt}}
        $ui.Summary.Text=if($shipAvailable){"Heute bereitgestellt (Buchungsdatum): $($s.Today) | JTL-Import unbestätigt: $($s.Unconfirmed) | Datum nicht auswertbar: $($s.DateUnknown)"}else{'Keine lesbare Statusablage. Keine Versandstatistik verfügbar.'}
        $printText=if($queueAvailable){"$scope (alle Umgebungen): $($s.PrintBlocked) mit Wartegrund, $($s.PrintSubmitted) übergeben (kein Drucknachweis)."}else{"$scope nicht verfügbar. Keine Druckzahlen."}
        $agentText=if($agentAvailable){"Clients mit oder ohne Meldung: $($s.AgentCount) | Ungültige Statusmeldungen: $($s.InvalidReports). Offline-Zahl nur aus aktuellen eindeutigen Agent-Meldungen."}else{'Keine zentrale Agent-Abfrage verfügbar.'}
        $ui.DashboardPrintInfo.Text="$printText $agentText"
        $script:warningRows=@(Get-GuiOperationalWarnings -Environment $environment -Shipments $shipments -Jobs $jobs -AgentRows $agents -ShipmentAvailable $shipAvailable -QueueAvailable $queueAvailable -AgentAvailable $agentAvailable -ExpectAgents ([bool]$ui.SharedQueue.IsChecked))
        $script:warningReadTime=Get-Date -Format 'dd.MM.yyyy HH:mm:ss'
        $script:warningLoaded=$true
        $script:lastDiagnosticDashboard=$s;$ui.SupportExport.IsEnabled=$true
        Update-WarningView
        if($ui.IncidentEnabled.IsChecked -and -not $SmokeTest){
            try{
                $queueIdentity=if($ui.SharedQueue.IsChecked){$ui.SharedPath.Text.Trim()}else{$script:localQueuePath}
                $clientIdentity=if($ui.SharedQueue.IsChecked){$ui.PrintClientId.Text.Trim()}else{''}
                $scopeId=Get-GuiIncidentScopeId -Environment $environment -StatePath $boxes.StatePath.Text -QueuePath $queueIdentity -Shared ([bool]$ui.SharedQueue.IsChecked) -Client $clientIdentity
                $historyDir=Join-Path $env:LOCALAPPDATA 'JTL-Shipping-Worker\IncidentHistory'
                $script:incidentRows=@(Update-GuiIncidentHistory -Directory $historyDir -ScopeId $scopeId -Findings $script:warningRows -ShipmentAvailable $shipAvailable -QueueAvailable $queueAvailable -AgentAvailable $agentAvailable)
                $script:incidentLoaded=$true
                Update-IncidentView
            }catch{$ui.IncidentInfo.Text='Lokales Protokoll nicht aktualisiert. Dateizugriff, Uhrzeit und Speichergrenzen prüfen.'}
        }
    }catch{$ui.Summary.Text='Übersicht nicht lesbar.'}
    finally{$ui.LastRefresh.Text='Letzte Abfrage: '+(Get-Date -Format 'HH:mm:ss')}
}
function Open-DashboardTab([string]$Header){
    foreach($tab in $ui.MainTabs.Items){if($tab.Header -ceq $Header){$ui.MainTabs.SelectedItem=$tab;return}}
}
$ui.DashboardShipments.Add_Click({Open-DashboardTab 'Sendungen'})
$ui.DashboardQueue.Add_Click({Open-DashboardTab 'Druckwarteschlange'})
$ui.DashboardAgents.Add_Click({Open-DashboardTab 'Druckclients'})
$ui.DashboardWarnings.Add_Click({Open-DashboardTab 'Warnungen'})
$ui.WarningRefresh.Add_Click({Refresh-Summary})
$ui.IncidentRefresh.Add_Click({Refresh-Summary})
function Get-DiagnosticExportPath([string]$Prefix,[string]$Extension){
    $dir=Join-Path $env:LOCALAPPDATA 'JTL-Shipping-Worker\DiagnosticExports'
    $parent=$dir
    while($parent){
        if(Test-Path -LiteralPath $parent){
            $item=Get-Item -LiteralPath $parent -Force
            if(-not $item.PSIsContainer -or ($item.Attributes -band [IO.FileAttributes]::ReparsePoint)){throw 'Ungültiger Diagnoseordner.'}
        }
        $parent=[IO.Path]::GetDirectoryName($parent)
    }
    # Keep exports away from configured shipment/import/queue directories.
    $full=[IO.Path]::GetFullPath($dir).TrimEnd('\')+'\'
    $runtime=@(foreach($name in (Get-GuiPathFields)){if($boxes[$name]){$boxes[$name].Text}})
    if($ui.SharedQueue.IsChecked){$runtime+=$ui.SharedPath.Text}else{$runtime+=$script:localQueuePath}
    foreach($path in $runtime){
        if(-not $path){continue}
        $r=[IO.Path]::GetFullPath($path).TrimEnd('\')+'\'
        if($full.StartsWith($r,[StringComparison]::OrdinalIgnoreCase) -or $r.StartsWith($full,[StringComparison]::OrdinalIgnoreCase)){throw 'Diagnoseordner überschneidet sich mit Betriebsdaten.'}
    }
    [void][IO.Directory]::CreateDirectory($dir)
    Join-Path $dir ($Prefix+(Get-Date -Format 'yyyyMMdd-HHmmss')+'-'+[guid]::NewGuid().ToString('N')+$Extension)
}
$ui.IncidentExport.Add_Click({
    try{
        if(-not $script:incidentLoaded){return}
        if([Windows.MessageBox]::Show('CSV enthält interne Referenzen und Meldungen. Nur lokal speichern und vor Weitergabe prüfen?','Störungsprotokoll','YesNo','Question') -ne 'Yes'){return}
        $rows=@($script:incidentRows)
        if($ui.IncidentOpenOnly.IsChecked){$rows=@($rows|Where-Object Status -CEQ 'Offen')}
        $path=Export-GuiIncidentCsv -Path (Get-DiagnosticExportPath 'Stoerungsprotokoll-' '.csv') -Rows $rows
        $ui.IncidentInfo.Text="CSV gespeichert: $path"
    }catch{$ui.IncidentInfo.Text='CSV nicht exportiert. Diagnoseordner und Rechte prüfen.'}
})
$ui.SupportExport.Add_Click({
    try{
        if(-not $script:warningLoaded -or $null -eq $script:lastDiagnosticDashboard){return}
        if([Windows.MessageBox]::Show('Nur aggregierte Diagnosezahlen der letzten Abfrage als ZIP speichern? Keine automatische Weitergabe.','Diagnosepaket','YesNo','Question') -ne 'Yes'){return}
        $path=Export-GuiSupportPackage -Path (Get-DiagnosticExportPath 'JTL-Diagnose-' '.zip') -Dashboard $script:lastDiagnosticDashboard -Findings $script:warningRows
        $ui.WarningInfo.Text="Diagnosepaket gespeichert: $path"
    }catch{$ui.WarningInfo.Text='Diagnosepaket nicht exportiert. Diagnoseordner und Rechte prüfen.'}
})
$ui.IncidentEnabled.Add_Checked({if(-not $SmokeTest){Refresh-Summary}})
$ui.IncidentEnabled.Add_Unchecked({$script:incidentRows=@();$script:incidentLoaded=$false;Update-IncidentView})
$ui.IncidentOpenOnly.Add_Checked({Update-IncidentView})
$ui.IncidentOpenOnly.Add_Unchecked({Update-IncidentView})
$ui.WarningCriticalOnly.Add_Checked({Update-WarningView})
$ui.WarningCriticalOnly.Add_Unchecked({Update-WarningView})
$ui.Refresh.Add_Click({Refresh-Summary})
function Set-LoadedGuiConfig($candidate,[switch]$PreservePrintProfiles){

            foreach($key in (Get-GuiPathFields)){if(-not $candidate.PSObject.Properties[$key]){throw "Pfadangabe fehlt: $(Get-GuiPathLabel $key)"}}
            $ui.LayoutMode.SelectedIndex=1
            $script:config=$candidate
            Set-DhlFormatControls $candidate
            $ui.GlsMethods.Text=if($candidate.PSObject.Properties['GlsShippingMethods']){ @($candidate.GlsShippingMethods) -join "`n" }else{'GLS Paket'}
            $ui.HermesMethods.Text=if($candidate.PSObject.Properties['HermesShippingMethods']){ @($candidate.HermesShippingMethods) -join "`n" }else{'Hermes Paket'}
            foreach($key in (Get-GuiPathFields)){$boxes[$key].Text=[string]$candidate.$key}
            $standardRoot=Get-GuiStandardRoot -Config $candidate
            if($standardRoot){
                $ui.ShippingRoot.Text=$standardRoot
                $ui.LayoutMode.SelectedIndex=0
            }

            if(-not $PreservePrintProfiles){
            foreach($product in $printRows.Keys){
                $r=$printRows[$product];$r.Printer.SelectedIndex=-1;$r.Format.SelectedIndex=0;$r.Mode.SelectedIndex=0
                if($candidate.PSObject.Properties['GuiPrintPlan']){
                    $plan=@($candidate.GuiPrintPlan|Where-Object {$_.Product -ceq $product})
                    if($plan.Count -eq 1){
                        if($printers -ccontains [string]$plan[0].PrinterName){$r.Printer.SelectedItem=[string]$plan[0].PrinterName}else{$r.Printer.SelectedIndex=-1}
                        $paperName=[string]$plan[0].PaperFormat
                        if($r.Format.ItemsSource -ccontains $paperName){$r.Format.SelectedItem=$paperName}else{if($paperName -ne 'Original'){$ui.Message.Text='Altes Papierformat bitte neu auswählen.'}}
                        if($plan[0].PSObject.Properties['PaperSource'] -and $r.Source.ItemsSource -ccontains [string]$plan[0].PaperSource){$r.Source.SelectedItem=[string]$plan[0].PaperSource}
                        if($plan[0].PSObject.Properties['Scaling'] -and $r.Scale.ItemsSource -ccontains (Get-ScaleLabel ([string]$plan[0].Scaling))){$r.Scale.SelectedItem=Get-ScaleLabel ([string]$plan[0].Scaling)}
                        $r.Mode.SelectedIndex=Get-GuiPrintModeIndex -Plan $plan[0]
                    }
                }
            }
            }
            $ui.Message.Text='Konfiguration geladen, Original unverändert.'
}
$ui.Load.Add_Click({
    try {
        $d=[Microsoft.Win32.OpenFileDialog]::new();$d.Filter='JSON (*.json)|*.json'
        if($d.ShowDialog() -eq $true){
            Set-LoadedGuiConfig (Read-GuiConfig $d.FileName)
            Refresh-Summary
        }
    } catch {$ui.Message.Text='Konfiguration konnte nicht geladen werden.'}
})
function Get-GuiGlsMethods {
    $methods=@($ui.GlsMethods.Text -split '\r?\n' | Where-Object {$_ -ne ''})
    $probe=[pscustomobject]@{GlsShippingMethods=$methods;HermesShippingMethods=@($ui.HermesMethods.Text -split '\r?\n' | Where-Object {$_ -ne ''})}
    [void](Get-ShippingCarrier -ShippingMethod 'Versicherter Versand DHL' -Config $probe)
    foreach($method in $methods){if((Get-ShippingCarrier -ShippingMethod $method -Config $probe) -cne 'GLS'){throw 'Ungültige GLS-Versandart.'}}
    return ,$methods
}
function Get-GuiHermesMethods {
    $methods=@($ui.HermesMethods.Text -split '\r?\n' | Where-Object {$_ -ne ''})
    $probe=[pscustomobject]@{HermesShippingMethods=$methods;GlsShippingMethods=@($ui.GlsMethods.Text -split '\r?\n' | Where-Object {$_ -ne ''})}
    [void](Get-ShippingCarrier -ShippingMethod 'Versicherter Versand DHL' -Config $probe)
    foreach($method in $methods){if((Get-ShippingCarrier -ShippingMethod $method -Config $probe) -cne 'HERMES'){throw 'Ungültige Hermes-Versandart.'}}
    return ,$methods
}
$ui.CheckHermesMethods.Add_Click({try{$m=Get-GuiHermesMethods;$ui.Message.Text="Hermes: $($m.Count) Versandarten offline geprüft. API-Aufrufe gesperrt."}catch{$ui.Message.Text='Ungültige oder kollidierende Hermes-Versandart.'}})
$ui.StationCheck.Add_Click({
    $kind = [string]$ui.StationType.SelectedItem.Content
    $number = $ui.StationNumber.Text.Trim()
    $post = $ui.StationPost.Text.Trim()
    $zip = $ui.StationZip.Text.Trim()
    $city = $ui.StationCity.Text.Trim()
    if ($number -notmatch '^\d{3}$' -or [int]$number -lt 100 -or ($kind -eq 'Postfiliale' -and [int]$number -lt 401)) { $ui.StationResult.Text='Stationsnummer ungültig.'; return }
    if ($post -notmatch '^\d{6,10}$') { $ui.StationResult.Text='Postnummer muss 6 bis 10 Ziffern enthalten.'; return }
    if ($zip -notmatch '^\d{5}$' -or -not $city) { $ui.StationResult.Text='Deutsche PLZ und Ort erforderlich.'; return }
    $ui.StationResult.Text="Adressformat plausibel. JTL: Straße=$kind; Hausnummer=$number; Adresszusatz=$post; PLZ=$zip; Ort=$city; Land=DE. Keine DHL-Bestätigung."
})
$ui.CheckGlsMethods.Add_Click({try{$m=Get-GuiGlsMethods;$ui.Message.Text="GLS: $($m.Count) $(if($m.Count -eq 1){'Versandart'}else{'Versandarten'}) offline geprüft. Buchungen gesperrt."}catch{$ui.Message.Text='Ungültige oder kollidierende GLS-Versandart.'}})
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
            New-GuiPrintRoute -Product $product -ModeIndex $r.Mode.SelectedIndex -PrinterName ([string]$r.Printer.SelectedItem) -PaperFormat ([string]$r.Format.SelectedItem) -PaperSource ([string]$r.Source.SelectedItem) -Scaling (Get-ScaleCode ([string]$r.Scale.SelectedItem))
        })
        $candidate|Add-Member -NotePropertyName GuiPrintPlan -NotePropertyValue $routes -Force
        $candidate|Add-Member -NotePropertyName GlsShippingMethods -NotePropertyValue (Get-GuiGlsMethods) -Force
        $candidate|Add-Member -NotePropertyName HermesShippingMethods -NotePropertyValue (Get-GuiHermesMethods) -Force
        $candidate|Add-Member -NotePropertyName HermesDispatchEnabled -NotePropertyValue $false -Force
        $draftClient=$ui.PrintClientId.Text.Trim()
        $hermesDraft=New-GuiHermesPrintDraft -Route $routes -Config $candidate -Client $draftClient
        $candidate|Add-Member -NotePropertyName GuiHermesPrintDraft -NotePropertyValue $hermesDraft -Force
        $glsDraft=New-GuiGlsPrintDraft -Route $routes -ShippingMethods $candidate.GlsShippingMethods -Client $draftClient
        $candidate|Add-Member -NotePropertyName GuiGlsPrintDraft -NotePropertyValue $glsDraft -Force
        $candidate|Add-Member -NotePropertyName PrintFormat -NotePropertyValue ([string]$ui.DhlLabelFormat.SelectedValue) -Force
        $candidate|Add-Member -NotePropertyName ReturnPrintFormat -NotePropertyValue ([string]$ui.DhlReturnFormat.SelectedValue) -Force
        if($ui.SharedQueue.IsChecked){
            $q=Get-QueueSelection
            $serverPlan=New-GuiServerPrintPlan -Route $routes -QueuePath $q.Path -Client $q.Client
            foreach($property in $serverPlan.PSObject.Properties){$candidate|Add-Member -NotePropertyName $property.Name -NotePropertyValue $property.Value -Force}
        }else{
            $candidate|Add-Member -NotePropertyName SharedPrintEnabled -NotePropertyValue $false -Force
            $candidate|Add-Member -NotePropertyName SharedPrintQueuePath -NotePropertyValue '' -Force
            $candidate|Add-Member -NotePropertyName SharedPrintRoutes -NotePropertyValue @() -Force
        }
        $d=[Microsoft.Win32.SaveFileDialog]::new();$d.Filter='JSON (*.json)|*.json';$d.FileName="config.gui-draft.$([guid]::NewGuid().ToString('N')).json"
        if($d.ShowDialog() -eq $true){Save-GuiDraft -Config $candidate -Path $d.FileName;$ui.Message.Text='Gesperrter Entwurf mit Druckplan gespeichert. Keine laufende Konfiguration geändert.'}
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
        if($client -notmatch '^[A-Za-z0-9][A-Za-z0-9_-]{0,62}$'){throw 'Ungültige Druckclient-ID.'}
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
$ui.InstallRenderer.Add_Click({
    try{
        $existing=Find-PrintRenderer
        $selected=$ui.PrintRenderer.Text.Trim()
        if($selected -and (Test-Path -LiteralPath $selected -PathType Leaf)){$existing=$selected}
        if(-not $existing){
            $answer=[Windows.MessageBox]::Show('SumatraPDF fehlt. Jetzt über Microsoft WinGet installieren und die Paket-/Quellbedingungen akzeptieren?','PDF-Druck einrichten','YesNo','Question')
            if($answer -ne 'Yes'){return}
        }
        $setup=Join-Path $PSScriptRoot 'Setup-PrintClient.ps1'
        if($existing){& $setup -Mode Print -Renderer $existing}else{& $setup -Mode Print -InstallMissing}
        $saved=Get-Content -LiteralPath $script:clientSettings -Raw -Encoding UTF8|ConvertFrom-Json
        $ui.PrintRenderer.Text=$saved.Renderer
        $ui.Message.Text='SumatraPDF bereit. PDF-Testdruck im Druckerbereich ausführen.'
    }catch{$ui.Message.Text="PDF-Einrichtung fehlgeschlagen: $($_.Exception.Message)"}
})
$ui.BrowseRenderer.Add_Click({
    $d=[Microsoft.Win32.OpenFileDialog]::new();$d.Filter='SumatraPDF|SumatraPDF.exe'
    if($d.ShowDialog() -eq $true){$ui.PrintRenderer.Text=$d.FileName}
})
$ui.SaveClient.Add_Click({
    try{
        Set-QueueSelection
        $profiles=@(foreach($key in $printRows.Keys){$r=$printRows[$key];[pscustomobject]@{Product=$key;Mode=$r.Mode.SelectedIndex;Printer=[string]$r.Printer.SelectedItem;Paper=[string]$r.Format.SelectedItem;Source=[string]$r.Source.SelectedItem;Scaling=(Get-ScaleCode ([string]$r.Scale.SelectedItem))}})
        [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($script:clientSettings))
        $tmp=$script:clientSettings+'.'+[guid]::NewGuid().ToString('N')+'.tmp'
        [IO.File]::WriteAllText($tmp,(@{Renderer=$ui.PrintRenderer.Text;Profiles=$profiles;Shared=[bool]$ui.SharedQueue.IsChecked;QueuePath=$script:queuePath;Client=$script:printClient}|ConvertTo-Json -Depth 5),[Text.Encoding]::UTF8)
        if(Test-Path -LiteralPath $script:clientSettings){[IO.File]::Replace($tmp,$script:clientSettings,($script:clientSettings+'.bak'))}else{[IO.File]::Move($tmp,$script:clientSettings)}
        $ui.Message.Text='Lokale Client-Druckprofile gespeichert.'
    }catch{$ui.Message.Text='Client-Druckprofile nicht gespeichert.'}
})
function Invoke-PrintTaskControl([string]$Action){
    try{
        $scriptPath=Join-Path $PSScriptRoot 'Install-PrintClientTask.ps1'
        if($Action -eq 'Inspect'){
            $result=& $scriptPath -Action Inspect
        }else{
            if($Action -eq 'Enable'){
                $q=Get-QueueSelection
                if(-not $ui.SharedQueue.IsChecked){throw 'Zentrale Warteschlange auswählen und Druckprofile speichern.'}
                $saved=Get-Content -LiteralPath $script:clientSettings -Raw -Encoding UTF8|ConvertFrom-Json
                if($saved.QueuePath -cne $q.Path -or $saved.Client -cne $q.Client -or $saved.Renderer -ine $ui.PrintRenderer.Text){throw 'Aktuelle Druckprofile zuerst speichern.'}
            }
            $question=switch($Action){
                'Register'{'Druckclient-Aufgabe deaktiviert registrieren? Kein Druckstart.'}
                'Enable'{'Autostart aktivieren? Wartende, diesem Client zugeordnete PDF-Aufträge können automatisch gedruckt werden. Keine Versandbuchung.'}
                'Stop'{'Eigene Druckclient-Aufgabe deaktivieren und stoppen? Eine laufende Übergabe kann einen Prüffall verursachen.'}
                'Remove'{'Eigene deaktivierte Druckclient-Aufgabe entfernen? Druckdaten bleiben erhalten.'}
            }
            if([Windows.MessageBox]::Show($question,'Druckclient-Autostart','YesNo','Question') -ne 'Yes'){return}
            $result=& $scriptPath -Action $Action -Apply
        }
        $ui.PrintTaskInfo.Text=($result|Format-List|Out-String).Trim()
    }catch{$ui.PrintTaskInfo.Text="Aufgabenverwaltung nicht ausgeführt: $($_.Exception.Message)"}
}
$ui.PrintTaskInspect.Add_Click({Invoke-PrintTaskControl 'Inspect'})
$ui.PrintTaskRegister.Add_Click({Invoke-PrintTaskControl 'Register'})
$ui.PrintTaskEnable.Add_Click({Invoke-PrintTaskControl 'Enable'})
$ui.PrintTaskStop.Add_Click({Invoke-PrintTaskControl 'Stop'})
$ui.PrintTaskRemove.Add_Click({Invoke-PrintTaskControl 'Remove'})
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
                if($r.Scale.ItemsSource -ccontains (Get-ScaleLabel $p.Scaling)){$r.Scale.SelectedItem=Get-ScaleLabel $p.Scaling}
                if($p.Mode -in @(1,2)){$r.Mode.SelectedIndex=$p.Mode}
            }
        }
    }catch{$ui.Message.Text='Lokales Druckprofil nicht lesbar.'}
}
function Refresh-AgentStatus {
    $ui.AgentStatusGrid.ItemsSource=$null
    if(-not $ui.SharedQueue.IsChecked){
        $ui.AgentStatusInfo.Text='Zentrale NAS-Warteschlange unter Druckwarteschlange auswählen.'
        return
    }
    try{
        $q=Get-QueueSelection
        $expected=@($q.Client)
        $expected+=@(Get-PrintQueue -QueuePath $q.Path -ErrorAction Stop|ForEach-Object Client)
        if($script:config.PSObject.Properties['SharedPrintQueuePath'] -and $script:config.SharedPrintQueuePath -ieq $q.Path -and $script:config.PSObject.Properties['SharedPrintRoutes']){
            $expected+=@($script:config.SharedPrintRoutes|ForEach-Object Client)
        }
        $rows=@(Get-PrintAgentHeartbeatRows -QueuePath $q.Path -ExpectedClients @($expected|Where-Object {$_}|Sort-Object -Unique))
        $ui.AgentStatusGrid.ItemsSource=$rows
        $ui.AgentStatusInfo.Text="Letzte Abfrage: $(Get-Date -Format 'dd.MM.yyyy HH:mm:ss') | Meldungen älter als 60 Sekunden gelten als veraltet."
    }catch{
        $ui.AgentStatusGrid.ItemsSource=$null
        $ui.AgentStatusInfo.Text='Statusordner oder Warteschlange nicht lesbar. Keine Aussage über die Clients möglich.'
    }
}
$ui.AgentStatusRefresh.Add_Click({Refresh-AgentStatus})
$agentTimer=[Windows.Threading.DispatcherTimer]::new()
$agentTimer.Interval=[timespan]::FromSeconds(15)
$agentTimer.Add_Tick({
    if(-not $SmokeTest -and $ui.AgentAutoRefresh.IsChecked -and $ui.MainTabs.SelectedItem.Header -eq 'Druckclients'){Refresh-AgentStatus}
})
$ui.AgentAutoRefresh.Add_Checked({
    if(-not $SmokeTest -and $ui.MainTabs.SelectedItem.Header -eq 'Druckclients'){Refresh-AgentStatus;$agentTimer.Start()}
})
$ui.AgentAutoRefresh.Add_Unchecked({$agentTimer.Stop()})
$ui.MainTabs.Add_SelectionChanged({
    param($sender,$eventArgs)
    if($eventArgs.Source -ne $ui.MainTabs){return}
    if(-not $SmokeTest -and $ui.AgentAutoRefresh.IsChecked -and $ui.MainTabs.SelectedItem.Header -eq 'Druckclients'){Refresh-AgentStatus;$agentTimer.Start()}
    else{$agentTimer.Stop()}
})
$window.Add_Closed({$agentTimer.Stop()})
function Refresh-PrinterOverview {
    $ui.PrinterOverviewGrid.ItemsSource=$null
    $available=$false
    $jobs=@()
    $localClient=''
    try{
        $q=Get-QueueSelection
        $localClient=$q.Client
        if(Test-Path -LiteralPath $q.Path -PathType Container){
            $jobs=@(Get-PrintQueue -QueuePath $q.Path -ErrorAction Stop)
            $available=$true
        }
    }catch{}
    # If the shared queue cannot be opened, retain its intended client identity.
    if($ui.SharedQueue.IsChecked){$localClient=$ui.PrintClientId.Text.Trim()}
    $names=@()
    try{$names=@(Get-CimInstance -ClassName Win32_Printer -OperationTimeoutSec 5 -ErrorAction Stop|Select-Object -ExpandProperty Name)}catch{}
    $ui.PrinterOverviewGrid.ItemsSource=@(Get-PrintQueueOverview -Jobs $jobs -LocalPrinterNames $names -LocalClient $localClient -QueueAvailable $available)
    $scope=if($ui.SharedQueue.IsChecked){'NAS-Warteschlange'}else{'Lokale Warteschlange'}
    $summary=if($available){"$($jobs.Count) Druckaufträge gelesen."}else{'Warteschlange fehlt oder ist nicht erreichbar; keine Auftragszahlen.'}
    $ui.PrinterOverviewInfo.Text="$scope | $summary | Abfrage: $(Get-Date -Format 'dd.MM.yyyy HH:mm:ss')"
}
$ui.PrinterOverviewRefresh.Add_Click({
    try{Refresh-PrinterOverview}catch{$ui.PrinterOverviewGrid.ItemsSource=$null;$ui.PrinterOverviewInfo.Text='Druckerstatus nicht lesbar.'}
})
function Refresh-PrintQueue {
    Set-QueueSelection
    $ui.QueueGrid.ItemsSource=@(Get-PrintQueue -QueuePath $script:queuePath)
    $ui.QueueInfo.Text='Wartet mit Wartegrund: Der Druckclient prüft erneut. Übergeben bedeutet nicht physisch gedruckt. Laufende Übergabe oder Prüffall: manuell prüfen, keine automatische Wiederholung.'
}
$ui.QueueRefresh.Add_Click({try{Refresh-PrintQueue}catch{$ui.Message.Text='Druckwarteschlange nicht lesbar.'}})
$ui.QueueSubmit.Add_Click({
    try{
        Set-QueueSelection
        if([Windows.MessageBox]::Show('Alle wartenden PDF-Aufträge an die zugeordneten Drucker senden? Keine Versandbuchung.','Druckwarteschlange','YesNo','Question') -eq 'Yes'){
            $ui.QueueGrid.ItemsSource=@(Invoke-PrintQueue -QueuePath $script:queuePath -SumatraPath $ui.PrintRenderer.Text -Client $script:printClient -Submit)
            Refresh-PrintQueue
        }
    }catch{$ui.Message.Text='Druckübergabe nicht möglich. PDF-Programm und Warteschlange prüfen.'}
})
$ui.RecoverPrint.Add_Click({
    try{
        $row=$ui.ShipmentGrid.SelectedItem
        if(-not $row -or $row.Umgebung -cne 'Production' -or $row.Carrier -cne 'DHL' -or $row.Produkt -cnotin @(Get-DhlPrintProducts|ForEach-Object Product) -or $row.Status -cne 'CSV_PUBLISHED_UNCONFIRMED' -or $row.Paket -cnotmatch '^P[1-9][0-9]*$'){throw 'Keine geeignete abgeschlossene DHL-Buchung ausgewaehlt.'}
        $q=Get-QueueSelection
        if(-not $ui.SharedQueue.IsChecked){throw 'Zentrale Warteschlange erforderlich.'}
        $cfg=$script:config
        if(-not $cfg.PSObject.Properties['SharedPrintEnabled'] -or $cfg.SharedPrintEnabled -isnot [bool] -or -not $cfg.SharedPrintEnabled){throw 'Geladene Server-Konfiguration hat keine freigegebene automatische Druckroute.'}
        if($cfg.SharedPrintQueuePath -ine $q.Path -or $cfg.StatePath -ine $boxes.StatePath.Text -or $cfg.LabelPath -ine $boxes.LabelPath.Text){throw 'Geladene Server-Pfade und GUI müssen übereinstimmen.'}
        $stateFile=Join-Path (Join-Path $cfg.StatePath 'Production') ($row.Paket+'.json')
        $state=Get-Content -LiteralPath $stateFile -Raw -Encoding UTF8|ConvertFrom-Json
        if($state.paketRef -cne $row.Paket -or $state.tracking -cne $row.Tracking){throw 'Sendungsidentität geändert.'}
        [void](Get-GuiReprintFile -Row $row -LabelRoot $cfg.LabelPath)
        if([Windows.MessageBox]::Show("Druckübergabe für $($row.Paket) wiederherstellen? Fehlender Auftrag kann sofort gedruckt werden. Bestehende Aufträge werden nicht erneut freigegeben. Keine Neubuchung.",'Druckwiederherstellung','YesNo','Question') -ne 'Yes'){return}
        Import-Module (Join-Path $PSScriptRoot 'WorkerPrintBridge.psm1') -Force
        $id=Publish-WorkerPrintJob -Config $cfg -State $state
        if(-not $id){throw 'Keine passende automatische Druckroute.'}
        Show-Shipments
        $ui.Message.Text="Druckauftrag vorhanden oder erstellt: $id. Kein physischer Drucknachweis."
    }catch{$ui.Message.Text="Wiederherstellung nicht ausgeführt: $($_.Exception.Message)"}
})
$ui.QueueLabel.Add_Click({
    try{
        Set-QueueSelection
        $row=$ui.ShipmentGrid.SelectedItem
        if(-not $row){throw 'Sendung auswählen.'}
        $file=Get-GuiReprintFile -Row $row -LabelRoot $boxes.LabelPath.Text
        # Initially only the verified domestic product code is mapped.
        $mapping=@(Get-DhlPrintProducts|Where-Object {$_.Product -ceq $row.Produkt -and $_.ShippingMethod -ceq $row.Versandart})
        if($mapping.Count -ne 1){throw 'Produktzuordnung nicht freigegeben.'}
        $route=$printRows[$mapping[0].GuiProduct]
        if($route.Mode.SelectedIndex -eq 0){throw 'Nur PDF speichern aktiv.'}

        $printer=[string]$route.Printer.SelectedItem
        if(-not $printer){throw 'Drucker auswählen.'}
        $answer=[Windows.MessageBox]::Show("Vorhandenes PDF $($row.Paket) an $printer vormerken? Ja = neuer Druckauftrag (auch Nachdruck), keine Versandbuchung.",'PDF-Druck','YesNo','Question')
        if($answer -eq 'Yes'){
            $id=New-PrintQueueJob -QueuePath $script:queuePath -PdfPath $file -PrinterName $printer -Reference ('DHL-'+$row.Paket) -Client $script:printClient -Reprint -PaperFormat ([string]$route.Format.SelectedItem) -PaperSource ([string]$route.Source.SelectedItem) -Scaling (Get-ScaleCode ([string]$route.Scale.SelectedItem))
            Refresh-PrintQueue
            $ui.Message.Text="Druckauftrag gespeichert: $id"
        }
    }catch{$ui.Message.Text="Druckauftrag nicht erstellt: $($_.Exception.Message)"}
})
$script:shipmentRows=@()
function Show-Shipments([switch]$Review){
    try{
        $script:shipmentRows=@(Get-GuiShipments -StatePath $boxes.StatePath.Text -Environment $script:config.Environment)
        $queueJobs=@();$available=$false
        try{
            $q=Get-QueueSelection
            if(Test-Path -LiteralPath $q.Path -PathType Container){
                $queueJobs=@(Get-PrintQueue -QueuePath $q.Path)
                $available=$true
            }
        }catch{}
        $script:shipmentRows=@(Add-GuiPrintStatus -Rows $script:shipmentRows -Jobs $queueJobs -QueueAvailable $available)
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
    }catch{$ui.Message.Text='Kein eindeutiger Sendungsnummernnachweis für den Export.'}
})

$ui.ServerAccount.Text=[Security.Principal.WindowsIdentity]::GetCurrent().Name
$script:serverTaskName='JTL-Shipping-Server-Sandbox-Diagnostic'
$script:serverInstaller=Join-Path $PSScriptRoot 'Install-ServerWorkerTask.ps1'
function Get-OwnedDiagnosticTask {
    param($Task)
    $task=if($PSBoundParameters.ContainsKey('Task')){$Task}else{Get-ScheduledTask -TaskName $script:serverTaskName -TaskPath '\' -ErrorAction Stop}
    if(-not $task -or $task.TaskName -ne $script:serverTaskName -or $task.TaskPath -ne '\'){throw 'Diagnoseaufgabe nicht eindeutig.'}
    $expected='-NoProfile -NonInteractive -ExecutionPolicy Bypass -WindowStyle Hidden -File "'+(Join-Path $PSScriptRoot 'Invoke-ServerDiagnostic.ps1')+'" -ConfigPath "'+$ui.ServerConfig.Text+'"'
    $actions=@($task.Actions)
    if($actions.Count -ne 1 -or $actions[0].Arguments -cne $expected -or $actions[0].Execute -ine (Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe') -or $actions[0].WorkingDirectory -ine $repo -or $task.Principal.LogonType -ne 'Password' -or $task.Principal.RunLevel -ne 'Limited'){throw 'Aufgabe gehört nicht eindeutig zu dieser Installation und JSON-Datei.'}
    $expectedSid=([Security.Principal.NTAccount]::new($ui.ServerAccount.Text)).Translate([Security.Principal.SecurityIdentifier]).Value
    $actualSid=([Security.Principal.NTAccount]::new([string]$task.Principal.UserId)).Translate([Security.Principal.SecurityIdentifier]).Value
    if($expectedSid -ne $actualSid){throw 'Ausführungskonto stimmt nicht überein.'}
    return $task
}
function Assert-ServerAdmin {
    if(-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)){throw 'GUI als Administrator starten.'}
}

function Update-ServerButtons {
    param([AllowEmptyCollection()][object[]]$Tasks)
    $admin=([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    $hasConfig= -not [string]::IsNullOrWhiteSpace($ui.ServerConfig.Text)
    $hasAccount= -not [string]::IsNullOrWhiteSpace($ui.ServerAccount.Text)
    $ui.ServerPlan.IsEnabled=$hasConfig -and $hasAccount
    $ui.ServerRegister.IsEnabled=$false
    $ui.ServerEnable.IsEnabled=$false
    $ui.ServerStart.IsEnabled=$false
    $ui.ServerStop.IsEnabled=$false
    if(-not $admin -or -not $hasConfig -or -not $hasAccount){return}
    try{
        if(-not $PSBoundParameters.ContainsKey('Tasks')){$Tasks=@(Get-ScheduledTask -ErrorAction Stop)}
        $all=@($Tasks | Where-Object {$_.TaskName -eq $script:serverTaskName})
        if($all.Count -eq 0){$ui.ServerRegister.IsEnabled=$true;return}
        if($all.Count -ne 1){return}
        $task=Get-OwnedDiagnosticTask -Task $all[0]
        $ui.ServerEnable.IsEnabled=($task.State -eq 'Disabled')
        $ui.ServerStart.IsEnabled=($task.State -eq 'Ready')
        $ui.ServerStop.IsEnabled=($task.State -ne 'Disabled')
    }catch{}
}
$ui.ServerAccount.Add_TextChanged({Update-ServerButtons})
$ui.ServerConfig.Add_TextChanged({Update-ServerButtons})
$ui.ServerLogRead.Add_Click({
    try{
        $log=Join-Path $env:LOCALAPPDATA 'JTL-Shipping-Worker\server-diagnostic.log'
        $ui.ServerLog.Text="Protokoll des aktuellen Windows-Kontos: $([Security.Principal.WindowsIdentity]::GetCurrent().Name)"+[Environment]::NewLine
        if(Test-Path -LiteralPath $log){$ui.ServerLog.Text+=((Get-Content -LiteralPath $log -Tail 30 -ErrorAction Stop) -join [Environment]::NewLine)}
        else{$ui.ServerLog.Text+='Kein lokales Diagnoseprotokoll vorhanden.'}
    }catch{$ui.ServerLog.Text=$_.Exception.Message}
})
Update-ServerButtons

$ui.ServerBrowse.Add_Click({
    $d=[Microsoft.Win32.OpenFileDialog]::new();$d.Filter='JSON (*.json)|*.json'
    if($d.ShowDialog() -eq $true){$ui.ServerConfig.Text=$d.FileName}
})
$ui.ServerPlan.Add_Click({
    try{
        $result=& $script:serverInstaller -ConfigPath $ui.ServerConfig.Text -RunAsUser $ui.ServerAccount.Text -TaskName $script:serverTaskName 3>&1
        $ui.ServerPreview.Text=($result|Out-String).Trim();$ui.ServerPreview.Visibility='Visible';$ui.ServerStatus.Text='Vorschau: keine Änderung vorgenommen.'
    }catch{$ui.ServerStatus.Text=$_.Exception.Message}
})
$ui.ServerRegister.Add_Click({
    try{
        Assert-ServerAdmin
        if([Windows.MessageBox]::Show('Separate Sandbox-Diagnoseaufgabe deaktiviert registrieren? Keine Versandbuchung.','Server-Diagnose','YesNo','Question') -ne 'Yes'){return}
        & $script:serverInstaller -ConfigPath $ui.ServerConfig.Text -RunAsUser $ui.ServerAccount.Text -TaskName $script:serverTaskName -Apply | Out-Null
        $task=Get-OwnedDiagnosticTask
        $ui.ServerStatus.Text='Registriert: deaktiviert.';$ui.ServerPreview.Visibility='Collapsed'
        Refresh-ServerStatus
    }catch{$ui.ServerStatus.Text=$_.Exception.Message}
})
$ui.ServerEnable.Add_Click({
    try{
        Assert-ServerAdmin
        $task=Get-OwnedDiagnosticTask
        if([Windows.MessageBox]::Show('Diagnose aktivieren? Der Watchdog kann sie automatisch starten. Keine Versandbuchung.','Server-Diagnose','YesNo','Question') -ne 'Yes'){return}
        Enable-ScheduledTask -TaskName $task.TaskName -TaskPath $task.TaskPath | Out-Null
        $ui.ServerStatus.Text='Diagnose aktiviert.'
        Refresh-ServerStatus
    }catch{$ui.ServerStatus.Text=$_.Exception.Message}
})
$ui.ServerStart.Add_Click({
    try{
        Assert-ServerAdmin
        $task=Get-OwnedDiagnosticTask
        if($task.State -ne 'Ready'){throw 'Diagnose ist nicht im Status Bereit. Bitte Status aktualisieren.'}
        Start-ScheduledTask -TaskName $task.TaskName -TaskPath $task.TaskPath
        $ui.ServerStatus.Text='Diagnosestart angefordert.'
        Refresh-ServerStatus
    }catch{$ui.ServerStatus.Text=$_.Exception.Message}
})
$ui.ServerStop.Add_Click({
    try{
        Assert-ServerAdmin
        $task=Get-OwnedDiagnosticTask
        Disable-ScheduledTask -TaskName $task.TaskName -TaskPath $task.TaskPath | Out-Null
        Stop-ScheduledTask -TaskName $task.TaskName -TaskPath $task.TaskPath
        $ui.ServerStatus.Text='Diagnose deaktiviert; Stopp angefordert.'
        Refresh-ServerStatus
    }catch{$ui.ServerStatus.Text=$_.Exception.Message}
})

function Refresh-ServerStatus {
    try{
        $tasks=@(Get-ScheduledTask -ErrorAction Stop)
        $ui.TaskGrid.ItemsSource=@(Get-GuiWorkerTasks -Tasks $tasks)
        Update-ServerButtons -Tasks $tasks
    }catch{
        $ui.TaskGrid.ItemsSource=@()
        $ui.Message.Text='Aufgabenstatus nicht lesbar.'
        foreach($key in @('ServerRegister','ServerEnable','ServerStart','ServerStop')){$ui[$key].IsEnabled=$false}
    }
    try{$p=@(Get-GuiWorkerProcesses);$ui.ProcessSummary.Text=if($p.Count){'Worker-Prozesskandidaten: '+(($p|ForEach-Object {$_.PID}) -join ', ')}else{'Keine sichtbaren Worker-Prozesskandidaten.'}}catch{$ui.ProcessSummary.Text='Prozessstatus nicht lesbar.'}
}
$ui.ReadTasks.Add_Click({Refresh-ServerStatus})
$serverTimer=[Windows.Threading.DispatcherTimer]::new()
$serverTimer.Interval=[timespan]::FromSeconds(10)
$serverTimer.Add_Tick({
    if($ui.ServerAutoRefresh.IsChecked -and $ui.MainTabs.SelectedItem.Header -eq 'System'){Refresh-ServerStatus}
})
$ui.MainTabs.Add_SelectionChanged({
    if(-not $SmokeTest -and $ui.MainTabs.SelectedItem.Header -eq 'System' -and $ui.ServerAutoRefresh.IsChecked){Refresh-ServerStatus}
})
$window.Add_Closed({$serverTimer.Stop()})
if(-not $SmokeTest){$serverTimer.Start()}

$ui.OpenScheduler.Add_Click({Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\taskschd.msc')})
$ui.CheckRelease.Add_Click({
    try{$r=Get-GuiReleaseInfo;$ui.ReleaseInfo.Text="Stabiles GitHub-Release: $($r.Version). GUI: v1.19-dev (Hermes gesperrt). Keine automatische Installation."}catch{$ui.ReleaseInfo.Text='Release-Abfrage fehlgeschlagen.'}
})
$ui.OpenReleases.Add_Click({Start-Process 'https://github.com/Nikutrax/JTL-DHL-Worker/releases'})
$ui.SaveCredential.Add_Click({
    try{
        if($ui.CredentialCarrier.SelectedIndex -in @(2,3)){
            $environment=if($ui.CredentialCarrier.SelectedIndex -eq 2){'Sandbox'}else{'Production'}
            $d=[Microsoft.Win32.SaveFileDialog]::new();$d.Filter='DPAPI (*.dpapi)|*.dpapi';$d.FileName="hermes-$($environment.ToLowerInvariant())-credentials.dpapi"
            if($d.ShowDialog() -eq $true){
                if([IO.Path]::GetFileName($d.FileName) -cne "hermes-$($environment.ToLowerInvariant())-credentials.dpapi"){throw 'Ungültiger Dateiname für Zugangsdaten.'}
                $idPtr=[Runtime.InteropServices.Marshal]::SecureStringToBSTR($ui.CredId.SecurePassword)
                try{
                    $credential=[pscredential]::new([Runtime.InteropServices.Marshal]::PtrToStringBSTR($idPtr),$ui.CredSecret.SecurePassword)
                    Save-HermesCredential -Credential $credential -Path $d.FileName -Environment $environment
                }finally{[Runtime.InteropServices.Marshal]::ZeroFreeBSTR($idPtr)}
                $ui.Message.Text='Hermes DPAPI-Datei gespeichert. Keine API-Freigabe.'
            }
            return
        }
        $carrier=if($ui.CredentialCarrier.SelectedIndex -eq 0){'DHL'}else{'GLS'}
        $fields=if($carrier -ceq 'DHL'){@{ApiKey=$ui.CredId.SecurePassword;ApiSecret=$ui.CredSecret.SecurePassword;Username=$ui.CredUser.SecurePassword;Password=$ui.CredPassword.SecurePassword}}else{@{ClientId=$ui.CredId.SecurePassword;ClientSecret=$ui.CredSecret.SecurePassword}}
        $d=[Microsoft.Win32.SaveFileDialog]::new();$d.Filter='JSON (*.json)|*.json';$d.FileName=if($carrier -ceq 'DHL'){'production-credentials.json'}else{'gls-sandbox-credentials.json'}
        if($d.ShowDialog() -eq $true){Save-GuiCarrierCredential -Carrier $carrier -Fields $fields -Path $d.FileName;$ui.Message.Text='Neue DPAPI-Datei gespeichert. Keine API-Freigabe.'}
    }catch{$ui.Message.Text='Zugangsdaten konnten nicht gespeichert werden. Bestehende Dateien werden nicht ersetzt.'}
    finally{foreach($key in @('CredId','CredSecret','CredUser','CredPassword')){$ui[$key].Clear()}}
})
function Update-CredentialFields {
    $isDhl = $ui.CredentialCarrier.SelectedIndex -eq 0

    $visibility = if ($isDhl) {
        'Visible'
    } else {
        'Collapsed'
    }

    $ui.CredUser.Visibility = $visibility
    $ui.CredPassword.Visibility = $visibility

    $window.FindName('CredUserLabel').Visibility = $visibility
    $window.FindName('CredPasswordLabel').Visibility = $visibility

    $valid = (
        $ui.CredId.SecurePassword.Length -gt 0 -and
        $ui.CredSecret.SecurePassword.Length -gt 0
    )

    if ($isDhl) {
        $valid = $valid -and (
            $ui.CredUser.SecurePassword.Length -gt 0 -and
            $ui.CredPassword.SecurePassword.Length -gt 0
        )
    }

    $ui.SaveCredential.IsEnabled = $valid
}

$ui.CredentialCarrier.Add_SelectionChanged({
    foreach ($key in @(
        'CredId','CredSecret','CredUser','CredPassword'
    )) {
        $ui[$key].Clear()
    }
    Update-CredentialFields
})

foreach ($key in @(
    'CredId','CredSecret','CredUser','CredPassword'
)) {
    $ui[$key].Add_PasswordChanged({
        Update-CredentialFields
    })
}

Update-CredentialFields

function Set-GuiTheme([bool]$Dark){
    $colors=if($Dark){@{Canvas='#182536';Surface='#223248';Ink='#F1F5F9';Muted='#B6C5D8';Line='#42536A';Accent='#356DA5'}}else{@{Canvas='#F3F6FA';Surface='#FFFFFF';Ink='#17263D';Muted='#526579';Line='#D6DEE8';Accent='#215B97'}}
    $converter=[Windows.Media.BrushConverter]::new()
    foreach($key in $colors.Keys){$window.Resources[$key]=$converter.ConvertFromString($colors[$key])}
    Update-HeaderStatus
}
$script:themeFile=Join-Path $env:LOCALAPPDATA 'JTL-Shipping-Worker\theme.txt'
function Save-GuiTheme {
    if($SmokeTest){return}
    try{[void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($script:themeFile));[IO.File]::WriteAllText($script:themeFile,([string]$ui.DarkMode.IsChecked))}catch{$ui.Message.Text='Design-Einstellung konnte nicht gespeichert werden.'}
}
$ui.DarkMode.Add_Checked({Set-GuiTheme $true;Save-GuiTheme})
$ui.DarkMode.Add_Unchecked({Set-GuiTheme $false;Save-GuiTheme})
if(-not $SmokeTest -and (Test-Path -LiteralPath $script:themeFile)){try{$ui.DarkMode.IsChecked=([IO.File]::ReadAllText($script:themeFile).Trim() -eq 'True')}catch{}}
$timer=[Windows.Threading.DispatcherTimer]::new()
$timer.Interval=[timespan]::FromSeconds(30)
$timer.Add_Tick({if($ui.MainTabs.SelectedIndex -eq 0){Refresh-Summary}})
$ui.AutoRefresh.Add_Checked({$timer.Start()})
$ui.AutoRefresh.Add_Unchecked({$timer.Stop()})
$window.Add_Closed({$timer.Stop()})
$ui.MainTabs.Add_SelectionChanged({
    param($sender,$eventArgs)
    if($eventArgs.Source -eq $ui.MainTabs -and $ui.MainTabs.SelectedItem -is [Windows.Controls.TabItem]){
        $selected=$ui.MainTabs.SelectedItem
        $selected.BringIntoView()
    }
})

if($SmokeTest){
    if($ui.SampleFolder.Text -ine $script:bundledSampleFolder -or $ui.SampleCount.Text -notmatch '^44 / 44 '){throw 'Bundled sample library missing or incomplete.'}
    $sampleFile=Get-SelectedSamplePath
    if(-not $sampleFile -or -not $ui.SamplePreview.IsEnabled -or -not $ui.SamplePrint.IsEnabled){throw 'Bundled sample selection failed.'}
    Write-Host '44 bundled test labels available in WPF selection (no printing).'
    if($VerifySamplePreview){
        # Exercise the actual product/format selectors and the same preview function as the live GUI.
        # No renderer is invoked from ordinary smoke tests; no print, API, worker or task action here.
        $ui.MainTabs.SelectedItem=@($ui.MainTabs.Items|Where-Object Header -eq 'Musteretiketten')[0]
        $fixtureRows=@(Import-Csv -LiteralPath (Join-Path $script:bundledSampleFolder 'Formate.csv') -Delimiter ';')
        if($fixtureRows.Count -ne 44){throw 'Expected 44 preview fixtures.'}
        $tested=@()
        try{
            foreach($productName in $script:sampleProducts.Keys){
                $ui.SampleProduct.SelectedItem=[string]$productName
                foreach($formatItem in @($ui.SampleFormat.Items)){
                    $ui.SampleFormat.SelectedItem=$formatItem
                    $fixturePath=Get-SelectedSamplePath
                    if(-not $fixturePath){throw "Missing selected fixture: $productName / $($formatItem.Tag)"}
                    $fixtureName=[IO.Path]::GetFileName($fixturePath)
                    $row=@($fixtureRows|Where-Object Datei -CEQ $fixtureName)
                    if($row.Count -ne 1 -or $tested -contains $fixtureName){throw "Invalid or duplicate fixture: $fixtureName"}
                    if((Get-FileHash -LiteralPath $fixturePath -Algorithm SHA256).Hash -ine $row[0].'SHA256 PDF'){throw "Preview fixture hash mismatch: $fixtureName"}
                    $script:samplePreviewTestActive=$true
                    try{Update-SampleInfo}finally{$script:samplePreviewTestActive=$false}
                    $image=$ui.SampleImage.Source
                    if($ui.SamplePreviewStatus.Text -or -not $image -or $image.PixelWidth -lt 100 -or $image.PixelHeight -lt 100){
                        throw "Native PDF preview failed for $fixtureName : $($ui.SamplePreviewStatus.Text) $($ui.SampleInfo.Text)"
                    }
                    $culture=[Globalization.CultureInfo]::InvariantCulture
                    $expectedW=[double]::Parse($row[0].'Breite mm',$culture)
                    $expectedH=[double]::Parse($row[0].'Hoehe mm',$culture)
                    $actualW=$script:samplePageWidth*25.4/96
                    $actualH=$script:samplePageHeight*25.4/96
                    if([math]::Abs($actualW-$expectedW) -gt 0.3 -or [math]::Abs($actualH-$expectedH) -gt 0.3){throw "Preview page dimensions mismatch: $fixtureName ($actualW x $actualH mm)"}
                    # Verify actual rendered content, not merely a non-null placeholder bitmap.
                    $gray=[Windows.Media.Imaging.FormatConvertedBitmap]::new($image,[Windows.Media.PixelFormats]::Gray8,$null,0)
                    $stride=[int]$gray.PixelWidth
                    $pixels=New-Object byte[] ($stride*$gray.PixelHeight)
                    $gray.CopyPixels($pixels,$stride,0)
                    $dark=$false;$light=$false
                    for($pixel=0;$pixel -lt $pixels.Length;$pixel+=127){
                        if($pixels[$pixel] -lt 160){$dark=$true}
                        if($pixels[$pixel] -gt 230){$light=$true}
                        if($dark -and $light){break}
                    }
                    if(-not $dark -or -not $light){throw "Preview image is blank or lacks contrast: $fixtureName"}
                    $tested+=$fixtureName
                    Write-Host ("PASS native PDF preview: {0} | {1} x {2} px | {3:N2} x {4:N2} mm" -f $fixtureName,$image.PixelWidth,$image.PixelHeight,$actualW,$actualH)
                }
            }
            if($tested.Count -ne 44 -or (Compare-Object -ReferenceObject @($fixtureRows.Datei|Sort-Object) -DifferenceObject @($tested|Sort-Object))){throw 'Native preview coverage incomplete.'}
        }finally{
            $script:samplePreviewTestActive=$false
            $ui.SampleImage.Source=$null
            $image=$null;$gray=$null;$pixels=$null
            $window.Close()
            # The separate PDF helper has exited normally before each preview is accepted.
        }
        Write-Host '44/44 native Windows PDF previews passed (WPF image, page dimensions, nonblank content and SHA256). No printing.'
        return
    }
    if($VerifyInitialDraft){
        $initial=Get-GuiInitialDraft -ProgramRoot $repo
        if(-not $initial){throw 'Linked test draft missing.'}
        Set-LoadedGuiConfig $initial -PreservePrintProfiles
        foreach($key in (Get-GuiPathFields)){
            if($boxes[$key].Text -ine [string]$initial.$key){throw "Initial GUI path mismatch: $key"}
        }
        if($ui.ShippingRoot.Text -ine (Get-GuiStandardRoot -Config $initial) -or $script:config.Environment -cne 'Sandbox'){throw 'Initial GUI root mismatch.'}
        Write-Host 'Initial setup draft displayed in actual WPF controls.'
    }
    $ui.AgentAutoRefresh.IsChecked=$true
    if($agentTimer.IsEnabled){throw 'Smoke test must not start agent monitor timer.'}
    $ui.AgentAutoRefresh.IsChecked=$false
    $expectedLabels=@('JTL-Exportordner','JTL-Importordner','Versandetiketten','Verarbeitete Aufträge','Fehlerhafte Aufträge','Statusordner','Protokollordner')
    $expectedKeys=@('ExportPath','ImportPath','LabelPath','ProcessedPath','ErrorPath','StatePath','LogPath')
    if(((Get-GuiPathFields) -join '|') -cne ($expectedKeys -join '|')){throw 'Path configuration keys changed.'}
    for($i=0;$i -lt $expectedKeys.Count;$i++){
        $key=$expectedKeys[$i]
        if($pathLabels[$key].Text -cne $expectedLabels[$i] -or $pathLabels[$key].ToolTip -cne $key){throw "German path label mismatch: $key"}
    }
    if(@($ui.MainTabs.Items|Where-Object Header -eq 'Druckclients').Count -ne 1){throw 'German print client tab missing.'}
    if((Get-GuiStatusLabel 'submitted') -cne 'Übergeben (Druck nicht bestätigt)' -or (Get-GuiStatusLabel 'unknown-code') -cne 'unknown-code'){throw 'Display status mapping failed.'}
    $ui.QueueGrid.ItemsSource=@([pscustomobject]@{Id='test';Printer='Test';Status='pending';PrinterWaitReason='OFFLINE'})
    $ui.QueueGrid.UpdateLayout()
    $ui.QueueGrid.ItemsSource=$null
    $ui.GlsMethods.Text="GLS Paket`nGLS Test"
    $methods=Get-GuiGlsMethods
    if($methods.Count -ne 2 -or $methods[1] -cne 'GLS Test'){throw 'GLS methods roundtrip failed.'}
    $ui.GlsMethods.Text='Versicherter Versand DHL'
    $blocked=$false
    try{Get-GuiGlsMethods|Out-Null}catch{$blocked=$true}
    if(-not $blocked){throw 'GLS mapping accepted DHL collision.'}
    $ui.GlsMethods.Text='GLS Paket'
    $ui.HermesMethods.Text='Hermes Paket'
    if((Get-GuiHermesMethods).Count -ne 1){throw 'Hermes methods roundtrip failed.'}
    $ui.HermesMethods.Text='GLS Paket'
    $blocked=$false
    try{Get-GuiHermesMethods|Out-Null}catch{$blocked=$true}
    if(-not $blocked){throw 'Hermes mapping accepted GLS collision.'}
    $ui.HermesMethods.Text='Hermes Paket'
    $ui.CredentialCarrier.SelectedIndex=2
    if($ui.CredUser.Visibility -ne 'Collapsed'){throw 'Hermes credentials require no DHL user.'}
    $ui.CredentialCarrier.SelectedIndex=0
    foreach($r in $printRows.Values){if($r.Details.Visibility -ne 'Collapsed'){throw 'Save-only details visible.'};$r.Mode.SelectedIndex=1;if($r.Details.Visibility -ne 'Visible'){throw 'Print details hidden.'};$r.Mode.SelectedIndex=2;if($r.Details.Visibility -ne 'Visible'){throw 'Manual details hidden.'};$r.Mode.SelectedIndex=0;if($r.Details.Visibility -ne 'Collapsed'){throw 'Details not collapsed.'}};Set-GuiTheme $true;Set-GuiTheme $false;$ui.MainTabs.ApplyTemplate()|Out-Null;$nav=$ui.MainTabs.Template.FindName('NavigationScroll',$ui.MainTabs);if($null -eq $nav -or $nav.VerticalScrollBarVisibility -ne 'Auto'){throw 'Navigation scroll viewer missing.'};for($i=0;$i -lt $ui.MainTabs.Items.Count;$i++){$ui.MainTabs.SelectedIndex=$i;$window.ApplyTemplate()|Out-Null;$window.UpdateLayout()};
    if($PathScreenshot){
        $full=[IO.Path]::GetFullPath($PathScreenshot)
        if([IO.Path]::GetExtension($full) -ine '.png' -or (Test-Path -LiteralPath $full)){throw 'Neuen PNG-Zielpfad angeben.'}
        $ui.MainTabs.SelectedItem=@($ui.MainTabs.Items|Where-Object Header -eq 'JTL / Pfade')[0]
        $ui.ShippingRoot.Text='C:\JTL-Shipping'
        [void](Apply-StandardLayout)
        $ui.PathIdentity.Text='Beispielansicht – keine Verbindung zu Versanddaten.'
        $ui.PathResults.Text=''
        $ui.Message.Text='Beispielkonfiguration – keine Änderungen vorgenommen.'
        $window.Width=1200;$window.Height=1080
        $window.WindowStartupLocation='Manual';$window.Left=0;$window.Top=0
        $window.ApplyTemplate()|Out-Null
        $window.Show()
        try{
            $window.Dispatcher.Invoke([Action]{},[Windows.Threading.DispatcherPriority]::ApplicationIdle)
            $window.UpdateLayout()
            $visual=$window.Content
            $width=[int][math]::Ceiling($visual.ActualWidth)
            $height=[int][math]::Ceiling($visual.ActualHeight)
            if($width -lt 600 -or $height -lt 400){throw 'Screenshot layout invalid.'}
            $bitmap=[Windows.Media.Imaging.RenderTargetBitmap]::new($width,$height,96,96,[Windows.Media.PixelFormats]::Pbgra32)
            $bitmap.Render($visual)
            $encoder=[Windows.Media.Imaging.PngBitmapEncoder]::new()
            $encoder.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bitmap))
            $stream=[IO.File]::Open($full,[IO.FileMode]::CreateNew)
            try{$encoder.Save($stream)}finally{$stream.Dispose()}
        }finally{$window.Hide()}
        Write-Host "WPF GUI screenshot: $full"
    }
    $window.Close();Write-Host 'WPF construction and theme switch passed.';return}
Set-SampleProfile
Set-SampleDefaultFormat
try{
    $initial=Get-GuiInitialDraft -ProgramRoot $repo
    if($initial){Set-LoadedGuiConfig $initial -PreservePrintProfiles;$ui.Message.Text='Einrichtungsentwurf automatisch geladen (Testbetrieb).'}
}catch{$ui.Message.Text='Einrichtungsentwurf nicht geladen. Bitte JSON manuell prüfen: '+$_.Exception.Message}
Refresh-Summary
[void]$window.ShowDialog()
