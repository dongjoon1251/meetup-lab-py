#!/usr/bin/env bash
# meetup-lab 실습 환경 한 번에 준비하기 (mac / Linux)
#
# 저장소 루트(src · tests · setup 폴더가 함께 보이는 곳)에서 실행:
#     bash setup/setup.sh
#
# 하는 일
#   1. Git · Python 3.12 · VS Code(code 명령) · GitHub CLI(gh) 확인 — 없으면 Homebrew 로 설치
#   2. .venv 가상환경 만들고 requirements.txt 설치
#   3. scripts/check_env.py 와 pytest 로 점검
# 여러 번 실행해도 됩니다. 이미 있는 것은 건너뜁니다.

set -u

cd "$(dirname "$0")/.." || exit 1

ok()   { printf '[OK ] %s\n' "$1"; }
warn() { printf '[WARN] %s\n' "$1"; }
fail() { printf '[FAIL] %s\n' "$1"; }
step() { printf '\n== %s ==\n' "$1"; }

if [ ! -f requirements.txt ] || [ ! -d src/meetup_lab ]; then
  fail "meetup-lab 저장소 루트가 아닙니다. clone 한 meetup-lab-py 폴더에서 다시 실행하세요."
  exit 1
fi

HAS_BREW=0
if command -v brew >/dev/null 2>&1; then HAS_BREW=1; fi

brew_install() {  # $1 = 표시 이름, $2.. = brew install 인자
  local label="$1"; shift
  if [ "$HAS_BREW" -eq 1 ]; then
    echo "  → $label 설치: brew install $*"
    brew install "$@" >/dev/null 2>&1 && return 0
  fi
  return 1
}

# ---------------------------------------------------------------- 1. 도구
step "1/3 도구 확인"

# Git
if command -v git >/dev/null 2>&1; then
  ok "git $(git --version | awk '{print $3}')"
elif brew_install "Git" git; then
  ok "git 설치 완료"
else
  fail "git 이 없습니다 → 터미널에서 xcode-select --install 실행 후 다시 실행하세요."
  exit 1
fi

# Python 3.11 이상 (강의 기준 3.12)
py_ok() { "$1" -c 'import sys; sys.exit(0 if sys.version_info[:2] >= (3, 11) else 1)' >/dev/null 2>&1; }
PY=""
for cand in python3.12 python3.13 python3 python; do
  if command -v "$cand" >/dev/null 2>&1 && py_ok "$cand"; then PY="$cand"; break; fi
done
if [ -z "$PY" ] && brew_install "Python 3.12" python@3.12; then
  for cand in python3.12 "$(brew --prefix 2>/dev/null)/bin/python3.12"; do
    if command -v "$cand" >/dev/null 2>&1 && py_ok "$cand"; then PY="$cand"; break; fi
  done
fi
if [ -z "$PY" ]; then
  fail "Python 3.11 이상이 없습니다 → https://www.python.org/downloads/ 에서 3.12 설치 후 다시 실행하세요."
  exit 1
fi
ok "Python $("$PY" -c 'import platform; print(platform.python_version())') ($PY)"

# VS Code 의 code 명령
VSCODE_BIN="/Applications/Visual Studio Code.app/Contents/Resources/app/bin"
if ! command -v code >/dev/null 2>&1 && [ -x "$VSCODE_BIN/code" ]; then
  export PATH="$PATH:$VSCODE_BIN"
  warn "code 명령이 PATH 에 없어 이번 실행에만 추가했습니다 → VS Code 에서 Cmd+Shift+P → 'Shell Command: Install code command in PATH'"
fi
if command -v code >/dev/null 2>&1; then
  ok "VS Code $(code --version 2>/dev/null | head -1)"
elif brew_install "VS Code" --cask visual-studio-code && command -v code >/dev/null 2>&1; then
  ok "VS Code 설치 완료"
else
  fail "VS Code 가 없습니다 → https://code.visualstudio.com/ 에서 설치 후 다시 실행하세요."
  exit 1
fi

# GitHub CLI (선택 — PR 만들 때 사용)
if command -v gh >/dev/null 2>&1; then
  ok "gh $(gh --version | head -1 | awk '{print $3}')"
elif brew_install "GitHub CLI" gh; then
  ok "gh 설치 완료 (로그인: gh auth login)"
else
  warn "gh 가 없습니다 (선택) → 없으면 PR 은 GitHub 웹에서 만들면 됩니다."
fi

# ---------------------------------------------------------------- 2. 가상환경
step "2/3 가상환경 · 패키지 설치"

if [ -x .venv/bin/python ] && py_ok .venv/bin/python; then
  ok ".venv 있음 — 그대로 사용"
else
  [ -d .venv ] && { warn ".venv 의 Python 이 3.11 미만이라 다시 만듭니다."; rm -rf .venv; }
  "$PY" -m venv .venv || { fail "venv 생성 실패"; exit 1; }
  ok ".venv 생성"
fi

echo "  → python -m pip install -r requirements.txt (1~2분 걸릴 수 있습니다)"
if ! .venv/bin/python -m pip install --disable-pip-version-check -q -r requirements.txt; then
  fail "패키지 설치 실패 → 회사 네트워크라면 pypi.org · files.pythonhosted.org 가 막혔을 수 있습니다. 개인 네트워크에서 다시 실행하세요."
  exit 1
fi
ok "패키지 설치"

# ---------------------------------------------------------------- 3. 점검
step "3/3 환경 점검 · 테스트"

.venv/bin/python scripts/check_env.py
ENV_RC=$?

echo
TEST_OUT=$(.venv/bin/python -m pytest -q -p no:warnings 2>&1)
TEST_RC=$?
printf '%s\n' "$TEST_OUT"
KNOWN=0
if [ "$TEST_RC" -ne 0 ] && printf '%s' "$TEST_OUT" | grep -Eq '(^|[^0-9])1 failed' \
   && printf '%s' "$TEST_OUT" | grep -q 'test_day_range_includes_early_morning_kst'; then
  KNOWN=1
fi

echo
if [ "$ENV_RC" -ne 0 ]; then
  echo "환경 점검에 [FAIL] 항목이 있습니다. 위 안내대로 고친 뒤 bash setup/setup.sh 를 다시 실행하세요."
  exit 1
fi
if [ "$KNOWN" -eq 1 ]; then
  echo "준비 완료 — 실패 1건(test_day_range_includes_early_morning_kst)은 PC 시간대가 UTC 일 때의"
  echo "알려진 실패로, 섹션 5 에서 다룹니다. 그대로 진행하세요."
elif [ "$TEST_RC" -ne 0 ]; then
  echo "테스트에 실패가 있습니다. 위 출력을 확인하고 강사에게 알려 주세요."
  exit 1
else
  echo "준비 완료 — 환경 점검과 테스트가 모두 통과했습니다."
fi
echo "다음부터 터미널을 열면:  source .venv/bin/activate"
