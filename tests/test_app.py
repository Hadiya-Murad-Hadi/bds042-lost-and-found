import time

import app as web


def test_delay_values(tmp_path):
    f = tmp_path / "RESPONSE_DELAY"
    for text, expected in [("0\n", 0), ("3", 3), ("2.5\r\n", 2.5), ("abc", 0), ("-1", 0), ("nan", 0), ("999", 30)]:
        f.write_text(text)
        assert web.read_delay(f) == expected
    assert web.read_delay(tmp_path / "missing") == 0


def test_item_is_stored_and_resolved():
    c = web.app.test_client()
    r = c.post("/items", data={"kind": "lost", "title": "<b>Blue bottle</b>", "place": "Library", "contact": "ext 12"})
    assert r.status_code == 302
    page = c.get("/").get_data(as_text=True)
    assert "&lt;b&gt;Blue bottle" in page and "Mark returned" in page
    with web.connect() as conn:
        item = conn.execute("SELECT max(id) FROM items").fetchone()[0]
    assert c.post(f"/items/{item}/resolve").status_code == 302
    assert "Returned</small>" in c.get("/").get_data(as_text=True)


def test_bad_input_is_rejected():
    c = web.app.test_client()
    assert c.post("/items", data={"kind": "other", "title": "x", "place": "y", "contact": "z"}).status_code == 400
    assert c.post("/items", data={"kind": "lost", "title": "", "place": "y", "contact": "z"}).status_code == 400


def test_delay_applies_to_home_only(monkeypatch):
    monkeypatch.setattr(web, "RESPONSE_DELAY", 1.2)
    c = web.app.test_client()
    start = time.monotonic()
    assert c.get("/").status_code == 200
    home = time.monotonic() - start
    start = time.monotonic()
    assert c.get("/healthz").status_code == 200
    assert home >= 1.1 and time.monotonic() - start < 0.5


def test_database_down_gives_503(monkeypatch):
    monkeypatch.setenv("DB_PORT", "1")
    assert web.app.test_client().get("/").status_code == 503
