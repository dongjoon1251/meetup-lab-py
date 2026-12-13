# 메뉴 투표 결과 CSV 내려받기

## 배경

운영진이 투표 결과를 스프레드시트에 붙여 넣으려고 한다. JSON 결과를 손으로 옮기고 있다.

## 인수조건

- `GET /events/{event_id}/votes/results.csv` 가 `text/csv; charset=utf-8` 로 응답한다.
- 첫 줄은 헤더 `option_id,name,votes` 이고, 이후 줄은 기존 `GET /events/{event_id}/votes/results` 와 같은 순서다.
- 투표가 없는 메뉴도 `votes` 0 으로 포함한다.
- 메뉴 이름에 쉼표가 있어도 CSV 가 깨지지 않는다(표준 `csv` 모듈 사용).
- 없는 행사는 404 를 반환한다.
- 수정 범위는 `src/meetup_lab/api/polls.py` 와 새 테스트 파일 `tests/test_poll_csv.py` 로 한정한다.
