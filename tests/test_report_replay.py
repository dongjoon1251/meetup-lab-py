"""실제 새벽 신청 파일 재생 후 KST 하루 집계가 5·2·1인지 확인한다."""
from pathlib import Path

from meetup_lab.registrations.service import service
from meetup_lab.replay_log import read_log
from meetup_lab.store import store


def test_waitlist_log_reports_exact_counts_after_timezone_fix(client):
    ids = {}
    root = Path(__file__).resolve().parents[1]
    for line in read_log(root / "data/samples/waitlist.log"):
        if line.action == "register":
            ids[line.member_id] = service.register(line.event_id, line.member_id, now=line.at).id
        else:
            service.cancel(ids[line.member_id], now=line.at)
    response = client.get("/reports/registrations", params={
        "event_id": "EVT-01", "from": "2026-10-26", "to": "2026-10-26"})
    assert response.status_code == 200
    assert response.json() == {"event_id": "EVT-01", "days": [
        {"date": "2026-10-26", "registered": 5, "cancelled": 2, "promoted": 1}]}
    assert len(store.list_registrations("EVT-01")) == 5
