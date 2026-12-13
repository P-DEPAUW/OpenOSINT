import asyncio
import json
import pytest
from openosint import source_finder as finder
from openosint.mcp_server import list_tools, call_tool


def test_private_query_never_sent(monkeypatch):
    monkeypatch.setattr(finder, "read_json", lambda url: pytest.fail("unexpected network"))
    with pytest.raises(ValueError):
        finder.discover("persoon@example.org")


@pytest.mark.skipif(not __import__("os").getenv("LIVE_CATALOG"), reason="live network")
def test_live_mcp_and_offline_history(tmp_path, monkeypatch):
    monkeypatch.setenv("OPENOSINT_HOME", str(tmp_path))
    assert "find_public_sources" in {t.name for t in asyncio.run(list_tools())}
    result = asyncio.run(call_tool("find_public_sources", {"topic": "geocoding"}))
    data = json.loads(result.content[0].text)
    assert not result.isError and not data["errors"], data["errors"]
    assert {r["source"] for r in data["current"]} == {"GitHub", "APIs.guru"}
    assert any(r["verified"] == "specification with operations" for r in data["current"])
    assert all(r["runtime_verified"] is False for r in data["current"])
    def offline(url):
        raise OSError()
    monkeypatch.setattr(finder, "read_json", offline)
    saved = finder.discover("geocoding")
    assert not saved["current"] and len(saved["errors"]) == 2
    assert saved["history"] == data["history"]
