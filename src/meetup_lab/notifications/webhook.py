"""모임 실습용 동기 웹훅. 최초 요청 포함 최대 3회, 실패는 로그로 남긴다."""
import logging
import os

import httpx

from meetup_lab.models import Registration

logger = logging.getLogger(__name__)


def notify_promotion(registration: Registration) -> bool:
    url = os.getenv("MEETUP_WEBHOOK_URL", "").strip()
    if not url:
        return False
    payload = {"event_id": registration.event_id, "registration_id": registration.id,
               "status": registration.status.value}
    for attempt in range(1, 4):
        try:
            response = httpx.post(url, json=payload, timeout=2.0)
            response.raise_for_status()
            logger.info("promotion webhook delivered registration=%s attempt=%d", registration.id, attempt)
            return True
        except (httpx.HTTPError, httpx.InvalidURL) as error:
            logger.warning("promotion webhook failed registration=%s attempt=%d: %s", registration.id, attempt, error)
    return False
