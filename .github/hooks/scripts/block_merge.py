"""Keep merging in the human approval step of the section 7 lab."""
import json
import re
import sys

from block_dangerous import ROOT, TERMINAL, commands


def main() -> None:
    try:
        event = json.load(sys.stdin)
        if not isinstance(event, dict):
            raise ValueError('hook input must be an object')
        name = str(event.get('toolName', event.get('tool_name', '')))
        deny = bool(re.search(r'merge_pull_request|mergePullRequest', name, re.I) or
                    (TERMINAL.search(name) and any(
                        re.search(r'\b(?:gh\b[^\n;&|]*\bpr\s+merge|git\b[^\n;&|]*\bmerge)\b',
                                  command, re.I) for command in commands(event))))
    except (ValueError, TypeError):
        deny = True
    output = {'hookSpecificOutput': {'hookEventName': 'preToolUse'}}
    if deny:
        decision = {'permissionDecision': 'deny',
                    'permissionDecisionReason': 'Harness: merge는 사람이 PR·CI·리뷰를 확인하고 명시적으로 승인하여 GitHub에서 직접 수행하세요.'}
        output.update(decision)  # VS Code: 최상위 결정을 읽음 (없으면 승인 카드가 그대로 뜸)
        output['hookSpecificOutput'].update(decision)  # Copilot CLI 호환
    with (ROOT / '.github/hooks/hook.log').open('a', encoding='utf-8') as stream:
        stream.write(f'preToolUse merge-guard deny={deny}\n')
    print(json.dumps(output))  # ASCII JSON: 한글 Windows 에서도 안 깨짐


if __name__ == '__main__':
    main()
