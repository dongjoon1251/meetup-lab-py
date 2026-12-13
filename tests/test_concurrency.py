from concurrent.futures import ThreadPoolExecutor
from threading import Barrier

from helpers import at

from meetup_lab.models import RegistrationEventType as Kind, RegistrationStatus as Status
from meetup_lab.registrations.service import RegistrationService, DuplicateRegistration
from meetup_lab.store import store


def test_concurrent_cancel_across_service_instances_promotes_once(monkeypatch):
    notifications = []
    monkeypatch.setattr("meetup_lab.registrations.service.notify_promotion", lambda reg: notifications.append(reg.id))
    first, second = RegistrationService(store), RegistrationService(store)
    regs = [first.register("EVT-01", f"M-{i}", now=at()) for i in range(5)]
    barrier = Barrier(2)
    def cancel(service):
        barrier.wait()
        return service.cancel(regs[0].id, now=at(hours=1))
    with ThreadPoolExecutor(2) as pool:
        results = list(pool.map(cancel, [first, second]))
    assert all(r.status == Status.CANCELLED for r in results)
    assert sum(r.status == Status.CONFIRMED for r in store.list_registrations("EVT-01")) == 3
    assert sum(h.type == Kind.PROMOTED for h in store.list_history("EVT-01")) == 1
    assert notifications == [regs[3].id]


def test_concurrent_registration_never_overfills_or_duplicates():
    barrier = Barrier(10)
    def register(i):
        barrier.wait()
        return RegistrationService(store).register("EVT-01", f"M-{i}", now=at())
    with ThreadPoolExecutor(10) as pool:
        regs = list(pool.map(register, range(10)))
    assert sum(r.status == Status.CONFIRMED for r in regs) == 3
    assert len({r.seq for r in regs}) == 10


def test_concurrent_same_member_has_one_registration():
    barrier = Barrier(2)
    def register(_):
        barrier.wait()
        try:
            return RegistrationService(store).register("EVT-01", "M-01", now=at()).id
        except DuplicateRegistration:
            return "duplicate"
    with ThreadPoolExecutor(2) as pool:
        result = list(pool.map(register, range(2)))
    assert result.count("duplicate") == 1
    assert len(store.list_registrations("EVT-01")) == 1
