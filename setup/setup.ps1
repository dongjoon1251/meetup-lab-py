# meetup-lab 실습 환경 한 번에 준비하기 (Windows PowerShell 5.1 이상)
#
# 저장소 루트(src · tests · setup 폴더가 함께 보이는 곳)에서 실행:
#     powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\setup\setup.ps1
#
# 하는 일
#   1. Git · Python 3.12 · VS Code(code 명령) · GitHub CLI(gh) 확인 — 없으면 winget 으로 설치
#   2. .venv 가상환경 만들고 requirements.txt 설치
#   3. scripts\check_env.py 와 pytest 로 점검
# 여러 번 실행해도 됩니다. 이미 있는 것은 건너뜁니다.
# (이 파일은 한글 출력을 위해 UTF-8 with BOM 으로 저장되어 있습니다.)

$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}
$env:PYTHONIOENCODING = 'utf-8'

Set-Location (Join-Path $PSScriptRoot '..')

function Ok($m)   { Write-Host "[OK ] $m" }
function Warn($m) { Write-Host "[WARN] $m" -ForegroundColor Yellow }
function Fail($m) { Write-Host "[FAIL] $m" -ForegroundColor Red }
function Step($m) { Write-Host ""; Write-Host "== $m ==" -ForegroundColor Cyan }

function Refresh-Path {
    $machine = [Environment]::GetEnvironmentVariable('Path', 'Machine')
    $user = [Environment]::GetEnvironmentVariable('Path', 'User')
    $env:Path = "$machine;$user"
}

function Has($name) { return [bool](Get-Command $name -ErrorAction SilentlyContinue) }

$HasWinget = Has 'winget'

function Winget-Install($label, $id, [string[]]$extra = @()) {
    if (-not $HasWinget) { return $false }
    Write-Host "  → $label 설치: winget install --id $id $($extra -join ' ')"
    winget install --exact --id $id --scope user --silent --accept-package-agreements --accept-source-agreements @extra | Out-Null
    if ($LASTEXITCODE -ne 0) {
        # 사용자 범위 설치를 지원하지 않는 패키지는 기본 범위로 한 번 더 시도
        winget install --exact --id $id --silent --accept-package-agreements --accept-source-agreements @extra | Out-Null
    }
    Refresh-Path
    return ($LASTEXITCODE -eq 0)
}

$Restart = $false

if (-not (Test-Path 'requirements.txt') -or -not (Test-Path 'src\meetup_lab')) {
    Fail 'meetup-lab 저장소 루트가 아닙니다. clone 한 meetup-lab-py 폴더에서 다시 실행하세요.'
    exit 1
}

# ---------------------------------------------------------------- 1. 도구
Step '1/3 도구 확인'

# Git
if (Has 'git') {
    Ok ((git --version) -replace 'git version ', 'git ')
} elseif ((Winget-Install 'Git' 'Git.Git') -and (Has 'git')) {
    Ok 'git 설치 완료'
} else {
    Fail 'git 이 없습니다 → https://git-scm.com/ 에서 설치 후 터미널을 새로 열고 다시 실행하세요.'
    exit 1
}

# Python 3.11 이상 (강의 기준 3.12)
function Find-Python {
    $cands = @(
        @('py', '-3.12'), @('py', '-3.13'), @('py', '-3'),
        @('python'), @('python3')
    )
    foreach ($c in $cands) {
        if (-not (Has $c[0])) { continue }
        $exe = $c[0]
        $pre = @($c | Select-Object -Skip 1)
        & $exe @pre -c 'import sys; sys.exit(0 if sys.version_info[:2] >= (3, 11) else 1)' 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) { return , $c }
    }
    return $null
}

# Windows ARM 노트북(Snapdragon 등)은 x64 Python 이 필요하다 — ARM64 Python 에서는 mcp 의 의존성(cryptography)이 설치되지 않는다
$IsArm = ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') -or ($env:PROCESSOR_ARCHITEW6432 -eq 'ARM64')
$PyArch = @()
if ($IsArm) { $PyArch = @('--architecture', 'x64') }

$Py = Find-Python
if (-not $Py) {
    if (Winget-Install 'Python 3.12' 'Python.Python.3.12' $PyArch) { $Py = Find-Python }
}
if (-not $Py) {
    Fail 'Python 3.11 이상이 없습니다 → https://www.python.org/downloads/ 에서 3.12 설치(Add python.exe to PATH 체크) 후 터미널을 새로 열고 다시 실행하세요.'
    exit 1
}
$PyExe = $Py[0]
$PyPre = @($Py | Select-Object -Skip 1)
$PyVer = & $PyExe @PyPre -c 'import platform; print(platform.python_version())'
Ok "Python $PyVer ($($Py -join ' '))"
$PyIsArm64 = $false
if ($IsArm) {
    $PyMachine = & $PyExe @PyPre -c 'import platform; print(platform.machine())'
    $PyIsArm64 = ($PyMachine -match 'ARM64')
}

# VS Code 의 code 명령
if (Has 'code') {
    Ok "VS Code $((code --version 2>$null | Select-Object -First 1))"
} else {
    $codeBin = Join-Path $env:LOCALAPPDATA 'Programs\Microsoft VS Code\bin'
    if (-not (Test-Path (Join-Path $codeBin 'code.cmd'))) {
        Winget-Install 'VS Code' 'Microsoft.VisualStudioCode' | Out-Null
    }
    if (-not (Has 'code') -and (Test-Path (Join-Path $codeBin 'code.cmd'))) {
        $env:Path = "$env:Path;$codeBin"
        $Restart = $true
    }
    if (Has 'code') {
        Ok 'VS Code (이번 실행에서 PATH 에 추가)'
    } else {
        Fail 'VS Code 가 없습니다 → https://code.visualstudio.com/ 에서 설치(Add to PATH 체크) 후 터미널을 새로 열고 다시 실행하세요.'
        exit 1
    }
}

# GitHub CLI (선택 — PR 만들 때 사용)
if (Has 'gh') {
    Ok ((gh --version | Select-Object -First 1) -replace ' \(.*', '')
} elseif ((Winget-Install 'GitHub CLI' 'GitHub.cli') -and (Has 'gh')) {
    Ok 'gh 설치 완료 (로그인: gh auth login)'
    $Restart = $true
} else {
    Warn 'gh 가 없습니다 (선택) → 없으면 PR 은 GitHub 웹에서 만들면 됩니다.'
}

# ---------------------------------------------------------------- 2. 가상환경
Step '2/3 가상환경 · 패키지 설치'

$VenvPy = '.venv\Scripts\python.exe'
$venvOk = $false
if (Test-Path $VenvPy) {
    & $VenvPy -c 'import sys; sys.exit(0 if sys.version_info[:2] >= (3, 11) else 1)' 2>$null | Out-Null
    $venvOk = ($LASTEXITCODE -eq 0)
}
if ($venvOk) {
    Ok '.venv 있음 — 그대로 사용'
} else {
    if (Test-Path '.venv') {
        Warn '.venv 의 Python 이 3.11 미만이라 다시 만듭니다.'
        Remove-Item -Recurse -Force '.venv'
    }
    & $PyExe @PyPre -m venv .venv
    if ($LASTEXITCODE -ne 0) { Fail 'venv 생성 실패'; exit 1 }
    Ok '.venv 생성'
}

Write-Host '  → python -m pip install -r requirements.txt (1~2분 걸릴 수 있습니다)'
& $VenvPy -m pip install --disable-pip-version-check -q -r requirements.txt
if ($LASTEXITCODE -ne 0) {
    Fail '패키지 설치 실패 → 회사 네트워크라면 pypi.org · files.pythonhosted.org 가 막혔을 수 있습니다. 개인 네트워크에서 다시 실행하세요.'
    if ($PyIsArm64) {
        Warn 'ARM64 Python 을 쓰고 있습니다 → 설치 실패가 계속되면 python.org 에서 x64 용 Python 3.12 를 설치하고 .venv 폴더를 지운 뒤 다시 실행하세요.'
    }
    exit 1
}
Ok '패키지 설치'

# ---------------------------------------------------------------- 3. 점검
Step '3/3 환경 점검 · 테스트'

& $VenvPy scripts\check_env.py
$EnvRc = $LASTEXITCODE

Write-Host ''
$TestOut = & $VenvPy -m pytest -q -p no:warnings 2>&1 | ForEach-Object { "$_" }
$TestRc = $LASTEXITCODE
$TestOut | ForEach-Object { Write-Host $_ }
$TestText = $TestOut -join "`n"
$Known = ($TestRc -ne 0) -and ($TestText -match '(^|\D)1 failed') -and ($TestText -match 'test_day_range_includes_early_morning_kst')

Write-Host ''
if ($EnvRc -ne 0) {
    Write-Host '환경 점검에 [FAIL] 항목이 있습니다. 위 안내대로 고친 뒤 setup.ps1 을 다시 실행하세요.'
    exit 1
}
if ($Known) {
    Write-Host '준비 완료 — 실패 1건(test_day_range_includes_early_morning_kst)은 PC 시간대가 UTC 일 때의' -ForegroundColor Green
    Write-Host '알려진 실패로, 섹션 5 에서 다룹니다. 그대로 진행하세요.' -ForegroundColor Green
} elseif ($TestRc -ne 0) {
    Write-Host '테스트에 실패가 있습니다. 위 출력을 확인하고 강사에게 알려 주세요.'
    exit 1
} else {
    Write-Host '준비 완료 — 환경 점검과 테스트가 모두 통과했습니다.' -ForegroundColor Green
}
if ($Restart) {
    Write-Host '새로 설치한 프로그램(code · gh)을 쓰려면 터미널(VS Code)을 완전히 닫았다가 다시 여세요.' -ForegroundColor Yellow
}
Write-Host '다음부터 터미널을 열면:  .venv\Scripts\Activate.ps1'
