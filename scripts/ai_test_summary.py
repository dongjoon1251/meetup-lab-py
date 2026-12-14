"""pytest 를 돌리고, 실패가 있으면 Copilot CLI 에게 원인 요약을 맡긴다 (섹션 9 실습).

사용: python scripts/ai_test_summary.py
- Copilot CLI(`copilot`)가 설치 · 로그인되어 있어야 한다.
- Copilot 에게는 파일 읽기만 허용한다. 파일 쓰기 · 셸 실행은 막는다.
"""
import shutil
import subprocess
import sys

PROMPT = """아래는 pytest 실패 출력이다. 저장소 코드를 읽어 원인을 찾고,
실패한 테스트마다 '테스트 이름 · 원인 한 줄 · 고칠 파일' 을 표로 정리해라.
코드는 고치지 마라.

{log}"""


def main() -> int:
    # Windows 콘솔 · 파이프 인코딩(cp949)에서도 출력이 죽지 않게 한다
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(errors="replace")
    test = subprocess.run([sys.executable, "-m", "pytest", "-q", "-x", "--no-header", "-p", "no:cacheprovider"],
                          capture_output=True, text=True, encoding="utf-8", errors="replace")
    tail = "\n".join((test.stdout + test.stderr).splitlines()[-80:])
    if test.returncode == 0:
        print("테스트 통과 — 요약할 실패가 없습니다.")
        print(tail.splitlines()[-1] if tail else "")
        return 0
    copilot = shutil.which("copilot")
    if copilot is None:
        print("copilot 명령을 찾을 수 없습니다. Copilot CLI 를 설치하세요.", file=sys.stderr)
        print(tail)
        return test.returncode
    cmd = [copilot, "-p", PROMPT.format(log=tail), "-s", "--no-ask-user",
           "--deny-tool=write", "--deny-tool=shell", "--max-ai-credits", "30"]
    return subprocess.run(cmd).returncode or test.returncode


if __name__ == "__main__":
    sys.exit(main())
