# Build both portable entry points in an isolated folder so local settings are never packaged.
$ErrorActionPreference = 'Stop'
$stage = Join-Path $PSScriptRoot 'dist\portable'
$null = New-Item -ItemType Directory -Force -Path $stage
$publish = Join-Path $PSScriptRoot 'dist\publish'
dotnet publish "$PSScriptRoot\AltGlide.csproj" -c Release -r win-x64 --self-contained true -o $publish
if ($LASTEXITCODE) { throw 'AltGlide publish failed.' }
Copy-Item -LiteralPath "$publish\AltGlide.exe" -Destination $stage -Force
$compiler = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319\csc.exe'
& $compiler /nologo /target:winexe /platform:x64 /optimize+ /reference:System.Windows.Forms.dll "/win32icon:$PSScriptRoot\AltGlide.ico" "/out:$stage\Dashboard.exe" "$PSScriptRoot\launcher\Dashboard.cs"
if ($LASTEXITCODE) { throw 'Dashboard launcher build failed.' }
Copy-Item -LiteralPath "$PSScriptRoot\README.md","$PSScriptRoot\..\LICENSE" -Destination $stage -Force
$zip = Join-Path $PSScriptRoot 'dist\AltGlide-Windows-x64.zip'
Compress-Archive -LiteralPath "$stage\AltGlide.exe","$stage\Dashboard.exe","$stage\README.md","$stage\LICENSE" -DestinationPath $zip -Force
Write-Output "Created $zip"
