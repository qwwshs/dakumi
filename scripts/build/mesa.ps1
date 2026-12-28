param([string]$Runtime)
$ErrorActionPreference = 'Stop'
Invoke-WebRequest 'https://github.com/pal1000/mesa-dist-win/releases/download/25.2.8/mesa3d-25.2.8-release-msvc.7z' -OutFile "$env:RUNNER_TEMP/mesa.7z"
if ((Get-FileHash "$env:RUNNER_TEMP/mesa.7z").Hash -ne 'e47cfe0be35f0c40c3d488c0e965d10656154ed55cfdfe4f4d79d4395672dc02') { throw 'Mesa checksum' }
7z x "$env:RUNNER_TEMP/mesa.7z" "-o$env:RUNNER_TEMP/mesa" -y 'x64/*' | Out-Null
if ($LASTEXITCODE) { exit $LASTEXITCODE }
Copy-Item "$env:RUNNER_TEMP/mesa/x64/*.dll" -Destination $Runtime -Exclude 'SDL2.dll','lua51.dll' -Force
if (!(Test-Path "$Runtime/opengl32.dll")) { throw 'Missing software OpenGL' }
"GALLIUM_DRIVER=llvmpipe" >> $env:GITHUB_ENV
"LP_NUM_THREADS=2" >> $env:GITHUB_ENV
