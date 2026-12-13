"""외부로 전송하지 않고 응답을 모의하는 웹훅 인수조건."""
import httpx
import pytest
from helpers import at

from meetup_lab.notifications.webhook import notify_promotion
from meetup_lab.models import RegistrationStatus
from meetup_lab.registrations.service import RegistrationService
from meetup_lab.store import store


def waiting_registration():
    service = RegistrationService(store)
    regs = [service.register("EVT-01", f"M-{i}", now=at()) for i in range(1, 5)]
    return service, regs


def test_missing_url_sends_nothing(monkeypatch):
    monkeypatch.delenv("MEETUP_WEBHOOK_URL", raising=False)
    def unexpected(*args, **kwargs):
        pytest.fail("URL 없이는 HTTP 요청 금지")
    monkeypatch.setattr(httpx, "post", unexpected)
    _, regs = waiting_registration()
    assert notify_promotion(regs[-1]) is False


@pytest.mark.parametrize("codes,expected", [([200], 1), ([500, 200], 2), ([500, 503, 502], 3)])
def test_attempt_limit_and_payload(monkeypatch, codes, expected):
    monkeypatch.setenv("MEETUP_WEBHOOK_URL", "https://example.invalid/promoted")
    calls = []
    def post(url, **kwargs):
        calls.append((url, kwargs))
        return httpx.Response(codes[len(calls)-1], request=httpx.Request("POST", url))
    monkeypatch.setattr(httpx, "post", post)
    _, regs = waiting_registration()
    promoted = regs[-1].model_copy(update={"status": RegistrationStatus.CONFIRMED})
    assert notify_promotion(promoted) is (codes[-1] == 200)
    assert len(calls) == expected
    assert calls[0][1]["json"] == {"event_id": "EVT-01", "registration_id": promoted.id, "status": "CONFIRMED"}
    assert calls[0][1]["timeout"] > 0


def test_network_failure_retries_three_times_and_keeps_state(monkeypatch):
    monkeypatch.setenv("MEETUP_WEBHOOK_URL", "https://example.invalid/promoted")
    calls = []
    def post(*args, **kwargs):
        calls.append(1)
        raise httpx.ConnectError("mock unreachable")
    monkeypatch.setattr(httpx, "post", post)
    service, regs = waiting_registration()
    service.cancel(regs[0].id, now=at(hours=1))
    service.cancel(regs[0].id, now=at(hours=2))
    assert len(calls) == 3
    assert store.get_registration(regs[0].id).status == RegistrationStatus.CANCELLED
    assert store.get_registration(regs[-1].id).status == RegistrationStatus.CONFIRMED


def test_repeated_cancel_and_waitlist_cancel_make_no_extra_notifications(monkeypatch):
    calls = []
    monkeypatch.setattr("meetup_lab.registrations.service.notify_promotion", lambda reg: calls.append(reg.id))
    service, regs = waiting_registration()
    fifth = service.register("EVT-01", "M-5", now=at())
    service.cancel(regs[0].id, now=at(hours=1))
    service.cancel(regs[0].id, now=at(hours=1))
    service.cancel(fifth.id, now=at(hours=1))
    assert calls == [regs[-1].id]


def test_exception_in_notifier_does_not_revert_promotion(monkeypatch):
    def broken(reg):
        raise RuntimeError("mock unexpected notifier error")
    monkeypatch.setattr("meetup_lab.registrations.service.notify_promotion", broken)
    service, regs = waiting_registration()
    service.cancel(regs[0].id, now=at(hours=1))
    assert store.get_registration(regs[-1].id).status == RegistrationStatus.CONFIRMED
