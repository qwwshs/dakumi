param([Parameter(Mandatory=$true)][string]$Request)
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$job = Get-Content -LiteralPath $Request -Raw -Encoding UTF8 | ConvertFrom-Json
$runtime = Join-Path $job.root 'python-3.11.9'
$python = Join-Path $runtime 'python.exe'
$logPath = Join-Path $job.directory 'process.log'
function Status([string]$message) {
    [IO.File]::WriteAllText((Join-Path $job.directory 'status.txt'), $message, (New-Object Text.UTF8Encoding($false)))
}
function InvokePython {
    param([string[]]$Arguments)
    # Windows PowerShell 将原生 stderr 映射为错误记录；安装警告不能中断进程。
    $ErrorActionPreference = 'Continue'
    & $python @Arguments *>> $logPath
    if ($LASTEXITCODE -ne 0) { throw "Python 进程失败（$LASTEXITCODE），请查看 process.log" }
}
try {
    if (!(Test-Path -LiteralPath (Join-Path $runtime 'ready-v1'))) {
        Status '正在准备独立 Python 环境（首次使用需要联网）'
        New-Item -ItemType Directory -Force -Path $runtime | Out-Null
        if (!(Test-Path -LiteralPath (Join-Path $runtime 'python-ready'))) {
            $zip = Join-Path $runtime 'python.zip'
            Invoke-WebRequest 'https://www.python.org/ftp/python/3.11.9/python-3.11.9-embed-amd64.zip' -OutFile $zip -UseBasicParsing
            Expand-Archive -LiteralPath $zip -DestinationPath $runtime -Force
            [IO.File]::WriteAllText((Join-Path $runtime 'python-ready'), 'ok')
        }
        [IO.File]::WriteAllText((Join-Path $runtime 'python311._pth'), "python311.zip`n.`nLib/site-packages`nimport site`n")
        $pip = Join-Path $runtime 'get-pip.py'
        if (!(Test-Path -LiteralPath (Join-Path $runtime 'Lib/site-packages/pip'))) {
            Invoke-WebRequest 'https://bootstrap.pypa.io/get-pip.py' -OutFile $pip -UseBasicParsing
            InvokePython -Arguments @($pip, '--no-warn-script-location')
        }
        Status '正在安装 PyTorch CPU 与 Demucs（可能需要数分钟）'
        InvokePython -Arguments @('-m', 'pip', 'install', '--disable-pip-version-check', '--no-warn-script-location', 'torch==2.5.1', 'torchaudio==2.5.1', '--index-url', 'https://download.pytorch.org/whl/cpu')
        InvokePython -Arguments @('-m', 'pip', 'install', '--disable-pip-version-check', '--no-warn-script-location', 'setuptools<81', 'numpy<2', 'soundfile==0.13.1', 'demucs==4.0.1')
        InvokePython -Arguments @('-c', 'import torch, torchaudio, demucs, soundfile')
        [IO.File]::WriteAllText((Join-Path $runtime 'ready-v1'), 'ok')
    }
    $env:TORCH_HOME = Join-Path $job.root 'models'
    $env:PYTHONUTF8 = '1'
    InvokePython -Arguments @((Join-Path $job.root 'runner.py'), $Request)
    exit 0
} catch {
    Status $_.Exception.Message
    $_ | Out-String | Add-Content -LiteralPath $logPath -Encoding UTF8
    exit 1
}
