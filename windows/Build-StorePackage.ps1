# Build an unsigned MSIX for Partner Center. No certificate or credentials are used here.
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$IdentityName,
    [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$Publisher,
    [Parameter(Mandatory)][ValidateNotNullOrEmpty()][string]$PublisherDisplayName,
    [Parameter(Mandatory)][version]$PackageVersion,
    [string]$DisplayName = 'AltGlide'
)
$ErrorActionPreference = 'Stop'
if ($PackageVersion.Major -lt 1 -or $PackageVersion.Revision -ne 0 -or
    $PackageVersion.Major -gt 65535 -or $PackageVersion.Minor -gt 65535 -or $PackageVersion.Build -gt 65535) {
    throw 'Use a four-part Store version such as 1.0.0.0, with the last component set to zero.'
}
$sdk = Join-Path ([Environment]::GetFolderPath('ProgramFilesX86')) 'Windows Kits\10\bin'
$tool = Get-ChildItem -Path "$sdk\10.*\x64\makeappx.exe" -File -ErrorAction SilentlyContinue |
    Sort-Object { [version]$_.Directory.Parent.Name } -Descending | Select-Object -First 1
if (!$tool) { throw 'Install the Windows SDK with the x64 MakeAppx tool.' }
$project = Join-Path $PSScriptRoot 'AltGlide.csproj'
$work = Join-Path $PSScriptRoot ('obj\store\' + [guid]::NewGuid().ToString('N'))
$stage = Join-Path $work 'package'
$dist = Join-Path $PSScriptRoot 'dist'
$null = New-Item -ItemType Directory -Force -Path "$stage\Assets",$dist
dotnet publish $project -c Release -r win-x64 --self-contained true -o "$work\publish"
if ($LASTEXITCODE) { throw 'AltGlide publish failed.' }
Copy-Item -LiteralPath "$work\publish\AltGlide.exe" -Destination $stage
Add-Type -AssemblyName System.Drawing
foreach ($size in 44,50,150) {
    $icon = [System.Drawing.Icon]::new("$PSScriptRoot\AltGlide.ico",$size,$size)
    try {
        $source = $icon.ToBitmap()
        try {
            $logo = [System.Drawing.Bitmap]::new($source,$size,$size)
            try { $logo.Save("$stage\Assets\Logo$size.png",[System.Drawing.Imaging.ImageFormat]::Png) }
            finally { $logo.Dispose() }
        } finally { $source.Dispose() }
    } finally { $icon.Dispose() }
}
$nameXml = [Security.SecurityElement]::Escape($IdentityName)
$publisherXml = [Security.SecurityElement]::Escape($Publisher)
$publisherNameXml = [Security.SecurityElement]::Escape($PublisherDisplayName)
$displayXml = [Security.SecurityElement]::Escape($DisplayName)
@"
<?xml version="1.0" encoding="utf-8"?>
<Package xmlns="http://schemas.microsoft.com/appx/manifest/foundation/windows10"
 xmlns:uap="http://schemas.microsoft.com/appx/manifest/uap/windows10"
 xmlns:rescap="http://schemas.microsoft.com/appx/manifest/foundation/windows10/restrictedcapabilities"
 IgnorableNamespaces="uap rescap">
  <Identity Name="$nameXml" Publisher="$publisherXml" Version="$PackageVersion" ProcessorArchitecture="x64" />
  <Properties>
    <DisplayName>$displayXml</DisplayName>
    <PublisherDisplayName>$publisherNameXml</PublisherDisplayName>
    <Logo>Assets\Logo50.png</Logo>
  </Properties>
  <Dependencies>
    <TargetDeviceFamily Name="Windows.Desktop" MinVersion="10.0.19041.0" MaxVersionTested="10.0.26100.0"/>
  </Dependencies>
  <Resources><Resource Language="en-us"/></Resources>
  <Applications>
    <Application Id="AltGlide" Executable="AltGlide.exe" EntryPoint="Windows.FullTrustApplication">
      <uap:VisualElements DisplayName="$displayXml" Description="Touchpad shortcuts and media controls"
       BackgroundColor="transparent" Square150x150Logo="Assets\Logo150.png" Square44x44Logo="Assets\Logo44.png"/>
    </Application>
  </Applications>
  <Capabilities><rescap:Capability Name="runFullTrust"/></Capabilities>
</Package>
"@ | Set-Content -LiteralPath "$stage\AppxManifest.xml" -Encoding UTF8
$output = Join-Path $dist "AltGlide-$PackageVersion-x64.msix"
& $tool.FullName pack /d $stage /p $output /o
if ($LASTEXITCODE) { throw 'MSIX packaging failed.' }
Write-Output "Unsigned Partner Center package saved to $output"
