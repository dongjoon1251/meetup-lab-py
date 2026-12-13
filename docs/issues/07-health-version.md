# 상태 확인에 버전 표시

## 배경

배포된 서버가 어느 버전인지 확인하려면 지금은 이미지 태그를 찾아봐야 한다.

## 인수조건

- `GET /health` 가 `{"status": "ok", "version": "<버전>"}` 을 반환한다.
- 버전은 설치된 패키지 메타데이터(`importlib.metadata.version("meetup-lab")`)에서 읽고, 패키지가 설치되지 않은 환경에서는 `"dev"` 를 쓴다.
- 기존 `/health` 응답의 `status` 값과 상태 코드는 바뀌지 않는다.
- 기존 `tests/test_api.py` 의 `test_health` 는 응답 전체를 비교하므로, `status` 값과 상태 코드만 확인하도록 고친다.
- 수정 범위는 `src/meetup_lab/app.py` · `tests/test_api.py` 의 `test_health` · 새 테스트 파일 `tests/test_health.py` 로 한정한다.
