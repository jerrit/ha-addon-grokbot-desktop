#!/usr/bin/env python3
"""The Selkies web client builds its API path from window.location.

Home Assistant Ingress strips /api/hassio_ingress/<token> before the add-on
sees the request. These checks lock the relationship that makes that work:
a page loaded under the ingress prefix asks for /api/websockets on the add-on.
"""

from __future__ import annotations


def client_base(pathname: str) -> str:
    """Same rule as the Selkies client: directory of the page, no trailing slash."""
    return pathname[: pathname.rfind("/") + 1].rstrip("/")


def upstream_path(browser_path: str, ingress_prefix: str) -> str:
    """Path the add-on receives after Ingress removes its prefix."""
    if not browser_path.startswith(ingress_prefix):
        raise AssertionError(f"{browser_path} is outside {ingress_prefix}")
    rest = browser_path[len(ingress_prefix) :]
    return rest if rest.startswith("/") else "/" + rest


def test_root_page_uses_api_websockets() -> None:
    assert client_base("/") + "/api/websockets" == "/api/websockets"


def test_ingress_page_strips_to_api_websockets() -> None:
    prefix = "/api/hassio_ingress/TOKEN"
    page = prefix + "/"
    browser_ws = client_base(page) + "/api/websockets"
    assert browser_ws == "/api/hassio_ingress/TOKEN/api/websockets"
    assert upstream_path(browser_ws, prefix) == "/api/websockets"


def test_relative_asset_strips_to_root_asset() -> None:
    prefix = "/api/hassio_ingress/TOKEN"
    # index.html references ./assets/main.js, resolved against the directory URL.
    browser_asset = prefix + "/assets/main.js"
    assert upstream_path(browser_asset, prefix) == "/assets/main.js"


def main() -> None:
    test_root_page_uses_api_websockets()
    test_ingress_page_strips_to_api_websockets()
    test_relative_asset_strips_to_root_asset()
    print("ingress prefix checks passed")


if __name__ == "__main__":
    main()
