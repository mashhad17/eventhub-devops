"""UI tests against a running EventHub (BASE_URL). Each test saves a screenshot in /results."""
import os
import time
from pathlib import Path

import pytest
from playwright.sync_api import expect, sync_playwright

BASE_URL = os.environ.get("BASE_URL", "http://frontend:8080")
RESULTS = Path(os.environ.get("RESULTS_DIR", "/results"))


@pytest.fixture(scope="session")
def browser():
    with sync_playwright() as p:
        browser = p.chromium.launch()
        yield browser
        browser.close()


@pytest.fixture
def page(browser, request):
    page = browser.new_page(viewport={"width": 1280, "height": 900})
    page.set_default_timeout(5000)
    page.goto(BASE_URL)
    yield page
    RESULTS.mkdir(parents=True, exist_ok=True)
    page.screenshot(path=RESULTS / f"{request.node.name}.png", full_page=True)
    page.close()


def create_event(page, title, capacity="25"):
    form = page.locator("#event-form")
    form.locator("[name=title]").fill(title)
    form.locator("[name=venue]").fill("CS Auditorium")
    form.locator("[name=event_date]").fill("2027-03-15")
    form.locator("[name=capacity]").fill(capacity)
    form.locator("button[type=submit]").click()


def card(page, title):
    return page.locator("article.event", has_text=title)


def unique(name):
    return f"{name} {time.time_ns()}"


def test_home_page_loads(page):
    expect(page).to_have_title("EventHub")
    expect(page.locator("h1")).to_have_text("Event Management Portal")
    expect(page.locator("#database-status")).to_have_text("connected")


def test_created_event_shows_in_list(page):
    title = unique("Kubernetes Seminar")
    create_event(page, title)
    expect(card(page, title)).to_contain_text("25 seats left")


def test_event_is_saved_in_database(page):
    title = unique("Terraform Workshop")
    create_event(page, title)
    expect(card(page, title)).to_be_visible()
    page.reload()
    expect(card(page, title)).to_be_visible()


def test_registration_takes_a_seat(page):
    title = unique("Ansible Lab")
    create_event(page, title, capacity="2")
    card(page, title).get_by_role("button", name="Register").click()
    dialog = page.locator("#register-form")
    dialog.locator("[name=attendee_name]").fill("Test Student")
    dialog.locator("[name=email]").fill("student@example.com")
    dialog.locator("button[type=submit]").click()
    expect(card(page, title)).to_contain_text("1 / 2 registered")


def test_empty_event_is_rejected(page):
    before = page.request.get(f"{BASE_URL}/api/events").json()
    page.locator("#event-form button[type=submit]").click()
    page.wait_for_timeout(500)
    assert len(page.request.get(f"{BASE_URL}/api/events").json()) == len(before)
    assert page.request.post(f"{BASE_URL}/api/events", data={"title": ""}).status == 400
