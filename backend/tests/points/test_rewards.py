"""Rewards, vouchers, and the printable QR codes of places."""

import asyncio
import re
import uuid
from datetime import datetime, timedelta

from fastapi import HTTPException
from sqlalchemy import delete, update
from sqlalchemy.ext.asyncio import AsyncSession

from app.models import CivicAction, Reward, User
from app.services import rewards
from app.services.qr import parse_code
from tests.conftest import MODERATOR

VALIDATOR = ["vouchers:validate"]
CODE = re.compile(r"^LL-[A-HJ-NP-Z2-9]{3}-[A-HJ-NP-Z2-9]{3}$")


async def redeem(client, headers, reward_id):
    return await client.post(f"/rewards/{reward_id}/redeem", headers=headers)


async def test_list_rewards(client, db_session):
    r = await client.get("/rewards")
    assert r.status_code == 200
    items = r.json()["items"]
    assert [i["id"] for i in items] == ["r1", "r2", "r4", "r5", "r3", "r6"]  # cheapest first
    assert items[0] == {
        "id": "r1",
        "shop": "Fleca Cappont",
        "title": "Un cafè i un croissant",
        "cost": 60,
        "neighborhood": "Cappont",
        "kind": "food",
        "active": True,
    }
    await db_session.execute(update(Reward).where(Reward.id == "r6").values(active=False))
    assert "r6" not in [i["id"] for i in (await client.get("/rewards")).json()["items"]]


async def test_redeem_and_balance(client, anna, as_user, now, add_action):
    await add_action(anna, now - timedelta(days=2), total=100)  # 125 with the welcome points
    r = await redeem(client, as_user(anna), "r1")
    assert r.status_code == 201, r.text
    voucher = r.json()
    assert CODE.match(voucher["code"])
    assert voucher["reward"]["id"] == "r1" and voucher["used_at"] is None
    created = datetime.fromisoformat(voucher["created_at"])
    assert datetime.fromisoformat(voucher["expires_at"]) - created == timedelta(days=30)

    # Spending lowers the balance, never the points or the level.
    points = (await client.get("/me/points", headers=as_user(anna))).json()
    assert (points["points"], points["balance"], points["level"]) == (125, 65, 2)

    assert (await redeem(client, as_user(anna), "r1")).status_code == 201  # 65 → 5
    r = await redeem(client, as_user(anna), "r1")
    assert (r.status_code, r.json()["detail"]) == (409, "not_enough_points")

    action = await client.post("/actions", headers=as_user(anna), json={"action": "walk"})
    assert (action.json()["points"], action.json()["balance"]) == (130, 10)


async def test_history_balance_counts_vouchers_at_that_time(
    client, anna, as_user, now, add_action, clock_at
):
    await add_action(anna, now - timedelta(days=2), total=100)
    await redeem(client, as_user(anna), "r1")
    clock_at(now + timedelta(minutes=1))
    await client.post("/actions", headers=as_user(anna), json={"action": "recycle"})
    items = (await client.get("/me/actions", headers=as_user(anna))).json()["items"]
    assert [(i["points"], i["balance"]) for i in items] == [(135, 75), (125, 125)]


async def test_not_enough_points_for_a_new_user(client, anna, as_user, now):
    r = await redeem(client, as_user(anna), "r1")  # 25 welcome points, costs 60
    assert (r.status_code, r.json()["detail"]) == (409, "not_enough_points")


async def test_unknown_or_inactive_reward(client, db_session, anna, as_user, now, add_action):
    await add_action(anna, now, total=1000)
    r = await redeem(client, as_user(anna), "r99")
    assert (r.status_code, r.json()["detail"]) == (404, "reward_not_found")
    await db_session.execute(update(Reward).where(Reward.id == "r2").values(active=False))
    assert (await redeem(client, as_user(anna), "r2")).json()["detail"] == "reward_not_found"
    assert (await redeem(client, None, "r1")).status_code == 401


async def test_my_vouchers(client, anna, bernat, as_user, now, add_action, clock_at):
    await add_action(anna, now - timedelta(days=1), total=1000)
    first = (await redeem(client, as_user(anna), "r1")).json()
    clock_at(now + timedelta(minutes=1))
    second = (await redeem(client, as_user(anna), "r3")).json()

    r = await client.get("/me/vouchers", headers=as_user(anna))
    assert r.status_code == 200
    assert [v["code"] for v in r.json()["items"]] == [second["code"], first["code"]]
    assert r.json()["items"][0]["reward"]["shop"] == "Teatre de la Llotja"
    assert (await client.get("/me/vouchers", headers=as_user(bernat))).json()["items"] == []


async def test_concurrent_redeems_cannot_spend_twice(db_session, db_engine):
    """Two sessions really at once (committed data, removed at the end): the advisory lock
    makes the second wait, and then it sees the first voucher."""
    user_id = uuid.uuid4()
    async with AsyncSession(db_engine) as setup:
        setup.add(
            User(
                id=user_id,
                auth0_sub=f"auth0|race-{user_id.hex}",
                username=f"race{user_id.hex[:8]}",
            )
        )
        await setup.flush()
        setup.add(CivicAction(user_id=user_id, action="report", base_points=100, total=100))
        await setup.commit()
    try:

        async def attempt() -> str:
            async with AsyncSession(db_engine, expire_on_commit=False) as session:
                try:
                    await rewards.redeem(session, user_id, "r2")  # 120 of 125
                    await asyncio.sleep(0.2)  # hold the lock for a moment
                    await session.commit()
                    return "ok"
                except HTTPException as exc:
                    await session.rollback()
                    return exc.detail

        assert sorted(await asyncio.gather(attempt(), attempt())) == ["not_enough_points", "ok"]
    finally:
        async with AsyncSession(db_engine) as cleanup:
            await cleanup.execute(delete(User).where(User.id == user_id))  # cascades
            await cleanup.commit()


# --- Using vouchers ------------------------------------------------------------------------


async def test_use_voucher(client, anna, bernat, as_user, now, add_action):
    await add_action(anna, now, total=100)
    code = (await redeem(client, as_user(anna), "r1")).json()["code"]

    r = await client.post(f"/vouchers/{code}/use", headers=as_user(bernat))
    assert (r.status_code, r.json()["detail"]) == (403, "missing_permission:vouchers:validate")
    r = await client.post(f"/vouchers/{code}/use", headers=as_user(bernat, MODERATOR))
    assert r.status_code == 403  # moderating isn't validating
    assert (await client.post(f"/vouchers/{code}/use")).status_code == 401

    r = await client.post(f"/vouchers/{code}/use", headers=as_user(bernat, VALIDATOR))
    assert r.status_code == 200, r.text
    assert r.json()["code"] == code and r.json()["used_at"] is not None

    r = await client.post(f"/vouchers/{code}/use", headers=as_user(bernat, VALIDATOR))
    assert (r.status_code, r.json()["detail"]) == (409, "voucher_used")
    mine = (await client.get("/me/vouchers", headers=as_user(anna))).json()["items"][0]
    assert mine["used_at"] is not None
    # Using a voucher doesn't give the points back.
    assert (await client.get("/me/points", headers=as_user(anna))).json()["balance"] == 65


async def test_use_accepts_the_qr_text_and_lower_case(client, anna, as_user, now, add_action):
    await add_action(anna, now, total=200)
    shop = as_user(anna, VALIDATOR)  # any account with the permission; a profile isn't needed
    first = (await redeem(client, as_user(anna), "r1")).json()["code"]
    second = (await redeem(client, as_user(anna), "r1")).json()["code"]
    assert (await client.post(f"/vouchers/lleida:val:{first}/use", headers=shop)).status_code == (
        200
    )
    assert (await client.post(f"/vouchers/{second.lower()}/use", headers=shop)).status_code == 200


async def test_unknown_voucher(client, anna, as_user, now):
    r = await client.post("/vouchers/LL-AAA-BBB/use", headers=as_user(anna, VALIDATOR))
    assert (r.status_code, r.json()["detail"]) == (404, "voucher_not_found")


async def test_expired_voucher(client, anna, as_user, now, add_action, clock_at):
    await add_action(anna, now, total=100)
    code = (await redeem(client, as_user(anna), "r1")).json()["code"]
    clock_at(now + timedelta(days=30))
    r = await client.post(f"/vouchers/{code}/use", headers=as_user(anna, VALIDATOR))
    assert (r.status_code, r.json()["detail"]) == (409, "voucher_expired")
    clock_at(now + timedelta(days=29, hours=23))
    assert (
        await client.post(f"/vouchers/{code}/use", headers=as_user(anna, VALIDATOR))
    ).status_code == 200


def test_voucher_codes():
    codes = {rewards.new_voucher_code() for _ in range(500)}
    assert len(codes) == 500 and all(CODE.match(c) for c in codes)


# --- Places --------------------------------------------------------------------------------


async def test_place_qr_for_staff(client, anna, as_user):
    r = await client.get("/places/L3-12/qr", headers=as_user(anna, MODERATOR))
    assert r.status_code == 200
    body = r.json()
    assert (body["place_id"], body["kind"], body["name"]) == (
        "L3-12",
        "bus",
        "Parada Rambla Ferran",
    )
    assert parse_code(body["code"]).place_id == "L3-12"

    shop = (await client.get("/places/fleca-cappont/qr", headers=as_user(anna, MODERATOR))).json()
    assert shop["code"].startswith("lleida:comerc:fleca-cappont:")

    r = await client.get("/places/nowhere/qr", headers=as_user(anna, MODERATOR))
    assert (r.status_code, r.json()["detail"]) == (404, "place_not_found")
    assert (await client.get("/places/L3-12/qr", headers=as_user(anna))).status_code == 403
    assert (await client.get("/places/L3-12/qr")).status_code == 401
