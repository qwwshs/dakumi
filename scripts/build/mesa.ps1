param([string]$Runtime)
$ErrorActionPreference = 'Stop'
Invoke-WebRequest 'https://github.com/pal1000/mesa-dist-win/releases/download/26.3.3/mesa3d-26.3.3-release-msvc.7z' -OutFile "$env:RUNNER_TEMP/mesa.7z"
if ((Get-FileHash "$env:RUNNER_TEMP/mesa.7z").Hash -ne '13e1eac06eae95235d9fc539479e76249aae620073db2a9f3724c25a4d92f48c') { throw 'Mesa checksum' }
7z x "$env:RUNNER_TEMP/mesa.7z" "-o$env:RUNNER_TEMP/mesa" -y 'x64/*' | Out-Null
if ($LASTEXITCODE) { exit $LASTEXITCODE }
Copy-Item "$env:RUNNER_TEMP/mesa/x64/*.dll" -Destination $Runtime -Exclude 'SDL2.dll','lua51.dll' -Force
if (!(Test-Path "$Runtime/opengl32.dll")) { throw 'Missing software OpenGL' }
