"""GET /places/activity: community activity per local shop, for the app's shop ranking."""

from datetime import timedelta

from app.models import Place
from app.models.enums import CivicActionType as A


async def test_counts_local_shop_actions_per_place(
    client, db_session, anna, bernat, now, add_action
):
    db_session.add(Place(id="osm-node-1", kind="comerc", name="Forn de prova"))
    await db_session.flush()
    await add_action(anna, now - timedelta(days=1), A.LOCAL_SHOP, place_id="osm-node-1")
    await add_action(anna, now - timedelta(days=2), A.LOCAL_SHOP, place_id="osm-node-1")
    await add_action(bernat, now - timedelta(days=3), A.LOCAL_SHOP, place_id="osm-node-1")
    await add_action(anna, now - timedelta(days=1), A.LOCAL_SHOP, place_id="fleca-cappont")
    await add_action(anna, now - timedelta(days=40), A.LOCAL_SHOP, place_id="mercat-pla")  # too old
    await add_action(anna, now - timedelta(days=1), A.RECYCLE)  # not a shop

    r = await client.get("/places/activity", params={"days": 30})
    assert r.status_code == 200
    items = r.json()["items"]
    assert items[0] == {"place_id": "osm-node-1", "actions": 3, "people": 2}
    assert {i["place_id"] for i in items} == {"osm-node-1", "fleca-cappont"}


async def test_days_are_limited(client):
    assert (await client.get("/places/activity", params={"days": 0})).status_code == 422
    assert (await client.get("/places/activity", params={"days": 91})).status_code == 422
