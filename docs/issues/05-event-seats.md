# 행사 남은 자리 조회 API

## 배경

신청 페이지에서 "남은 자리 3석 · 대기 2명"을 보여 주려고 한다. 지금은 신청 목록 전체를 받아 직접 세야 한다.

## 인수조건

- `GET /events/{event_id}/seats` 가 `{event_id, capacity, confirmed, remaining, waitlisted}` 를 반환한다.
- `confirmed` · `waitlisted` 는 현재 상태가 각각 `CONFIRMED` · `WAITLISTED` 인 신청 수다. `CANCELLED` 는 세지 않는다.
- `remaining` 은 `capacity - confirmed` 이고 0 보다 작아지지 않는다.
- 없는 행사는 404 를 반환한다.
- 수정 범위는 `src/meetup_lab/api/events.py` 와 새 테스트 파일 `tests/test_seats.py` 로 한정한다.
