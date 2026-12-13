import pytest
from fastapi.testclient import TestClient
from helpers import T0

from meetup_lab.app import app
from meetup_lab.models import utcnow
from meetup_lab.store import store


@pytest.fixture(autouse=True)
def reset_store():
    """테스트마다 저장소를 비우고 T0 기준으로 seed 를 다시 적재한다."""
    store.reset()
    store.load_seed(now=T0)
    yield
    app.dependency_overrides.clear()


@pytest.fixture(autouse=True)
def no_webhook_url(monkeypatch):
    """셸에 MEETUP_WEBHOOK_URL 이 있어도 승격 테스트가 실제 웹훅을 보내지 않게 한다.
    웹훅 테스트는 URL 을 직접 넣고 HTTP 를 모의한다."""
    monkeypatch.delenv("MEETUP_WEBHOOK_URL", raising=False)


@pytest.fixture(autouse=True)
def no_api_key(monkeypatch):
    """앱 · CLI 의 MCP 서버용으로 셸에 MEETUP_API_KEY 를 넣어 두어도 기존 테스트가 401 로 깨지지 않게 한다.
    키 검사 테스트는 monkeypatch.setenv 로 키를 직접 넣는다."""
    monkeypatch.delenv("MEETUP_API_KEY", raising=False)


@pytest.fixture
def client():
    """API 클라이언트. 서버 시각은 T0 로 고정 — 바꾸려면 set_now(at(...))."""
    app.dependency_overrides[utcnow] = lambda: T0
    return TestClient(app)


@pytest.fixture
def set_now():
    def _set(now):
        app.dependency_overrides[utcnow] = lambda: now

    return _set
