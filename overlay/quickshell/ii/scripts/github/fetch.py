#!/usr/bin/env python3
"""Fetch a GitHub account summary for the ii-github-tab Quickshell tab.

Prints exactly one JSON object to stdout and always exits 0 for handled cases
(the QML side checks the "ok" field).

Authentication:
  1. Read-only PAT stored in the login keyring:
       secret-tool store --label="ii-github-tab GitHub token" service ii-github-tab
  2. Fallback: `gh auth token` if the GitHub CLI is installed and authenticated.
  3. Otherwise: public mode using --username (no token needed).

No token is ever passed through command-line arguments or written to disk here.
"""

import argparse
import json
import re
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from datetime import datetime, timezone

API = "https://api.github.com"
KEYRING_SERVICE = "ii-github-tab"
USER_AGENT = "ii-github-tab"
TIMEOUT = 15
REPO_LIMIT = 12
EVENT_LIMIT = 20


class ApiError(Exception):
    def __init__(self, kind, message="", status=0, rate=None):
        super().__init__(message)
        self.kind = kind
        self.message = message
        self.status = status
        self.rate = rate or {}


def rate_from_headers(headers):
    result = {}

    def as_int(name):
        try:
            raw = headers.get(name)
            return int(raw) if raw is not None else None
        except (TypeError, ValueError):
            return None

    for key, header in (
        ("limit", "x-ratelimit-limit"),
        ("remaining", "x-ratelimit-remaining"),
        ("reset", "x-ratelimit-reset"),
    ):
        value = as_int(header)
        if value is not None:
            result[key] = value
    return result


def get_token():
    token = ""
    try:
        proc = subprocess.run(
            ["secret-tool", "lookup", "service", KEYRING_SERVICE],
            capture_output=True,
            text=True,
            timeout=5,
            check=False,
        )
        if proc.returncode == 0:
            token = proc.stdout.strip()
    except (OSError, subprocess.SubprocessError):
        pass

    if not token:
        try:
            proc = subprocess.run(
                ["gh", "auth", "token"],
                capture_output=True,
                text=True,
                timeout=5,
                check=False,
            )
            if proc.returncode == 0:
                token = proc.stdout.strip()
        except (OSError, subprocess.SubprocessError):
            pass

    return token


def api_request(path, token):
    url = API + path
    headers = {
        "Accept": "application/vnd.github+json",
        "X-GitHub-Api-Version": "2022-11-28",
        "User-Agent": USER_AGENT,
    }
    if token:
        headers["Authorization"] = "Bearer " + token

    request = urllib.request.Request(url, headers=headers, method="GET")
    try:
        with urllib.request.urlopen(request, timeout=TIMEOUT) as response:
            rate = rate_from_headers(response.headers)
            raw = response.read()
            data = json.loads(raw.decode("utf-8")) if raw else None
            return data, rate
    except urllib.error.HTTPError as error:
        rate = rate_from_headers(error.headers or {})
        message = ""
        try:
            body = error.read()
            parsed = json.loads(body.decode("utf-8")) if body else {}
            message = parsed.get("message", "") if isinstance(parsed, dict) else ""
        except (ValueError, OSError, UnicodeDecodeError):
            pass

        lowered = message.lower()
        if error.code == 401:
            kind = "auth"
        elif error.code == 403 and (
            rate.get("remaining") == 0 or "rate limit" in lowered
        ):
            kind = "rate-limit"
        elif error.code == 404:
            kind = "not-found"
        elif error.code == 403:
            kind = "auth"
        else:
            kind = "http"
        raise ApiError(kind, message, error.code, rate) from error
    except (urllib.error.URLError, TimeoutError, OSError) as error:
        raise ApiError("network", str(getattr(error, "reason", error))) from error
    except (ValueError, UnicodeDecodeError) as error:
        raise ApiError("unknown", "Invalid JSON response: " + str(error)) from error


def pick_profile(raw):
    login = raw.get("login") or ""
    return {
        "login": login,
        "name": raw.get("name") or login,
        "avatar_url": raw.get("avatar_url") or "",
        "html_url": raw.get("html_url") or ("https://github.com/" + login if login else ""),
        "bio": raw.get("bio") or "",
        "company": raw.get("company") or "",
        "location": raw.get("location") or "",
        "blog": raw.get("blog") or "",
        "public_repos": int(raw.get("public_repos") or 0),
        "followers": int(raw.get("followers") or 0),
        "following": int(raw.get("following") or 0),
        "created_at": raw.get("created_at") or "",
    }


def pick_repo(raw):
    return {
        "name": raw.get("name") or "",
        "full_name": raw.get("full_name") or "",
        "html_url": raw.get("html_url") or "",
        "description": raw.get("description") or "",
        "language": raw.get("language") or "",
        "stargazers_count": int(raw.get("stargazers_count") or 0),
        "forks_count": int(raw.get("forks_count") or 0),
        "private": bool(raw.get("private")),
        "archived": bool(raw.get("archived")),
        "fork": bool(raw.get("fork")),
        "updated_at": raw.get("updated_at") or raw.get("pushed_at") or "",
    }



def iso_to_ms(value):
    if not value:
        return 0
    try:
        parsed = datetime.strptime(value, "%Y-%m-%dT%H:%M:%SZ").replace(tzinfo=timezone.utc)
        return int(parsed.timestamp() * 1000)
    except (TypeError, ValueError):
        return 0


def short_text(value, limit=110):
    text = " ".join(str(value or "").split())
    if len(text) > limit:
        return text[: limit - 1].rstrip() + "…"
    return text


def pick_event(raw):
    """Normalize a GitHub event into a small, display-ready object."""
    etype = raw.get("type") or ""
    payload = raw.get("payload") if isinstance(raw.get("payload"), dict) else {}
    repo = (raw.get("repo") or {}).get("name") or ""
    repo_url = ("https://github.com/" + repo) if repo else ""
    action = payload.get("action") or ""
    created_at = raw.get("created_at") or ""
    icon = "history"
    summary = ""
    detail = ""
    url = repo_url

    if etype == "PushEvent":
        icon = "commit"
        ref = payload.get("ref") or ""
        branch = ref[len("refs/heads/"):] if ref.startswith("refs/heads/") else ref
        head = payload.get("head") or ""
        if head and repo:
            url = "https://github.com/%s/commit/%s" % (repo, head)
        summary = ("Envió cambios a %s en %s" % (branch, repo)) if branch else ("Envió cambios a %s" % repo)
    elif etype == "WatchEvent":
        icon = "star"
        summary = "Marcó %s con estrella" % repo
    elif etype == "ForkEvent":
        icon = "fork_right"
        forkee = payload.get("forkee") if isinstance(payload.get("forkee"), dict) else {}
        if forkee.get("html_url"):
            url = forkee["html_url"]
        summary = "Bifurcó %s" % repo
    elif etype == "CreateEvent":
        icon = "add_circle"
        ref_type = payload.get("ref_type") or ""
        ref = payload.get("ref") or ""
        if ref_type == "repository":
            summary = "Creó el repositorio %s" % repo
        elif ref_type == "branch":
            summary = "Creó la rama %s en %s" % (ref, repo)
        elif ref_type == "tag":
            summary = "Creó la etiqueta %s en %s" % (ref, repo)
        else:
            summary = "Creó %s %s en %s" % (ref_type, ref, repo)
    elif etype == "DeleteEvent":
        icon = "delete"
        ref_type = payload.get("ref_type") or ""
        ref = payload.get("ref") or ""
        if ref_type == "branch":
            summary = "Eliminó la rama %s en %s" % (ref, repo)
        elif ref_type == "tag":
            summary = "Eliminó la etiqueta %s en %s" % (ref, repo)
        else:
            summary = "Eliminó %s %s en %s" % (ref_type, ref, repo)
    elif etype == "IssuesEvent":
        icon = "bug_report"
        issue = payload.get("issue") if isinstance(payload.get("issue"), dict) else {}
        number = issue.get("number")
        if issue.get("html_url"):
            url = issue["html_url"]
        detail = short_text(issue.get("title"))
        verbs = {"opened": "Abrió", "closed": "Cerró", "reopened": "Reabrió", "edited": "Editó"}
        summary = "%s el issue #%s en %s" % (verbs.get(action, "Actualizó"), number if number is not None else "?", repo)
    elif etype == "IssueCommentEvent":
        icon = "comment"
        issue = payload.get("issue") if isinstance(payload.get("issue"), dict) else {}
        number = issue.get("number")
        is_pr = "pull_request" in issue
        detail = short_text(issue.get("title"))
        if issue.get("html_url"):
            url = issue["html_url"]
        what = "el pull request" if is_pr else "el issue"
        num = "#%s" % (number if number is not None else "?")
        if action == "created":
            summary = "Comentó en %s %s en %s" % (what, num, repo)
        elif action == "edited":
            summary = "Editó un comentario en %s %s en %s" % (what, num, repo)
        elif action == "deleted":
            summary = "Eliminó un comentario en %s %s en %s" % (what, num, repo)
        else:
            summary = "Actividad en %s %s en %s" % (what, num, repo)
    elif etype == "PullRequestEvent":
        icon = "merge"
        pr = payload.get("pull_request") if isinstance(payload.get("pull_request"), dict) else {}
        number = payload.get("number") or pr.get("number")
        detail = short_text(pr.get("title"))
        if pr.get("html_url"):
            url = pr["html_url"]
        num = "#%s" % (number if number is not None else "?")
        if action == "opened":
            summary = "Abrió el pull request %s en %s" % (num, repo)
        elif action == "closed":
            if pr.get("merged"):
                summary = "Fusionó el pull request %s en %s" % (num, repo)
            else:
                summary = "Cerró el pull request %s en %s" % (num, repo)
        elif action == "reopened":
            summary = "Reabrió el pull request %s en %s" % (num, repo)
        elif action == "ready_for_review":
            summary = "Marcó listo para revisar el pull request %s en %s" % (num, repo)
        elif action == "converted_to_draft":
            summary = "Pasó a borrador el pull request %s en %s" % (num, repo)
        elif action:
            summary = "Actualizó (%s) el pull request %s en %s" % (action, num, repo)
        else:
            summary = "Actividad en el pull request %s en %s" % (num, repo)
    elif etype == "PullRequestReviewEvent":
        icon = "rate_review"
        pr = payload.get("pull_request") if isinstance(payload.get("pull_request"), dict) else {}
        review = payload.get("review") if isinstance(payload.get("review"), dict) else {}
        number = pr.get("number")
        detail = short_text(pr.get("title"))
        url = review.get("html_url") or pr.get("html_url") or repo_url
        num = "#%s" % (number if number is not None else "?")
        state = (review.get("state") or "").lower()
        if state == "approved":
            summary = "Aprobó el pull request %s en %s" % (num, repo)
        elif state == "changes_requested":
            summary = "Solicitó cambios en el pull request %s en %s" % (num, repo)
        elif state == "commented":
            summary = "Comentó una revisión del pull request %s en %s" % (num, repo)
        else:
            summary = "Revisó el pull request %s en %s" % (num, repo)
    elif etype == "PullRequestReviewCommentEvent":
        icon = "rate_review"
        pr = payload.get("pull_request") if isinstance(payload.get("pull_request"), dict) else {}
        comment = payload.get("comment") if isinstance(payload.get("comment"), dict) else {}
        number = pr.get("number")
        detail = short_text(pr.get("title"))
        url = comment.get("html_url") or pr.get("html_url") or repo_url
        summary = "Comentó en la revisión del pull request #%s en %s" % (number if number is not None else "?", repo)
    elif etype == "ReleaseEvent":
        icon = "rocket_launch"
        release = payload.get("release") if isinstance(payload.get("release"), dict) else {}
        tag = release.get("tag_name") or ""
        release_name = release.get("name") or ""
        if release.get("html_url"):
            url = release["html_url"]
        summary = ("Publicó la versión %s en %s" % (tag, repo)) if tag else ("Publicó una versión en %s" % repo)
        if release_name and release_name != tag:
            detail = short_text(release_name)
    elif etype == "PublicEvent":
        icon = "public"
        summary = "Hizo público %s" % repo
    elif etype == "CommitCommentEvent":
        icon = "comment"
        comment = payload.get("comment") if isinstance(payload.get("comment"), dict) else {}
        if comment.get("html_url"):
            url = comment["html_url"]
        summary = "Comentó un commit en %s" % repo
    elif etype == "GollumEvent":
        icon = "description"
        pages = payload.get("pages") if isinstance(payload.get("pages"), list) else []
        first = pages[0] if pages and isinstance(pages[0], dict) else {}
        if first.get("html_url"):
            url = first["html_url"]
        if len(pages) == 1:
            summary = "Editó la wiki de %s: %s" % (repo, first.get("title") or "página")
        elif len(pages) > 1:
            summary = "Editó %d páginas de la wiki de %s" % (len(pages), repo)
        else:
            summary = "Editó la wiki de %s" % repo
    elif etype in ("MemberEvent", "MembershipEvent"):
        icon = "group"
        member = payload.get("member") if isinstance(payload.get("member"), dict) else {}
        who = member.get("login") or ""
        if etype == "MemberEvent" and who:
            summary = "Añadió a %s a %s" % (who, repo)
        else:
            summary = "Actividad de miembros en %s" % repo
    elif etype == "DiscussionEvent":
        icon = "forum"
        discussion = payload.get("discussion") if isinstance(payload.get("discussion"), dict) else {}
        if discussion.get("html_url"):
            url = discussion["html_url"]
        detail = short_text(discussion.get("title"))
        summary = "Actividad en una discusión de %s" % repo
    else:
        icon = "history"
        summary = ("%s en %s" % (etype, repo)) if etype else ("Actividad en %s" % repo)

    return {
        "id": str(raw.get("id") or ""),
        "type": etype,
        "icon": icon,
        "summary": summary,
        "detail": detail,
        "repo": repo,
        "url": url,
        "created_at": created_at,
        "timestamp": iso_to_ms(created_at),
    }


def parse_contributions(page_html):
    """Parse GitHub's public contributions calendar HTML into a weekly grid."""
    counts = {}
    tooltip_re = re.compile(
        r'<tool-tip\b[^>]*\bfor="(contribution-day-component-\d+-\d+)"[^>]*>([^<]*)</tool-tip>',
        re.S,
    )
    for match in tooltip_re.finditer(page_html):
        label = match.group(2)
        if "No contributions" in label:
            counts[match.group(1)] = 0
            continue
        number = re.search(r'([\d,]+)\s+contribution', label)
        if number:
            counts[match.group(1)] = int(number.group(1).replace(",", ""))

    cells = {}
    max_col = -1
    for match in re.finditer(r'<td\b[^>]*>', page_html):
        tag = match.group(0)
        if "data-date=" not in tag:
            continue
        date_match = re.search(r'data-date="(\d{4}-\d{2}-\d{2})"', tag)
        level_match = re.search(r'data-level="(\d+)"', tag)
        id_match = re.search(r'id="(contribution-day-component-(\d+)-(\d+))"', tag)
        if not (date_match and level_match and id_match):
            continue
        row = int(id_match.group(2))
        col = int(id_match.group(3))
        if row > 6:
            continue
        cells[(row, col)] = {
            "date": date_match.group(1),
            "level": max(0, min(4, int(level_match.group(1)))),
            "count": counts.get(id_match.group(1)),
        }
        if col > max_col:
            max_col = col

    if not cells:
        return None

    weeks = []
    for col in range(max_col + 1):
        weeks.append([cells.get((row, col)) for row in range(7)])

    dates = sorted(cell["date"] for cell in cells.values())
    total_match = re.search(r'([\d,]+)\s+contributions?\s+in the last year', page_html)
    if total_match:
        total = int(total_match.group(1).replace(",", ""))
    else:
        total = sum(cell["count"] or 0 for cell in cells.values())

    return {
        "total": total,
        "from": dates[0],
        "to": dates[-1],
        "weeks": weeks,
    }


def fetch_contributions(login):
    url = "https://github.com/users/%s/contributions" % urllib.parse.quote(login, safe="")
    request = urllib.request.Request(
        url,
        headers={
            "User-Agent": USER_AGENT,
            "Accept": "text/html,application/xhtml+xml",
            "Accept-Language": "en-US,en;q=0.8",
        },
        method="GET",
    )
    with urllib.request.urlopen(request, timeout=TIMEOUT) as response:
        raw = response.read(4_000_000)
    page_html = raw.decode("utf-8", errors="replace")
    return parse_contributions(page_html)


def merge_rate(current, newer):
    merged = dict(current or {})
    for key, value in (newer or {}).items():
        if value is not None:
            merged[key] = value
    return merged


def emit(result):
    sys.stdout.write(json.dumps(result, ensure_ascii=False) + "\n")
    sys.stdout.flush()


def main():
    parser = argparse.ArgumentParser(description="Fetch GitHub account summary as JSON")
    parser.add_argument(
        "--username",
        default="",
        help="GitHub login for public (unauthenticated) mode",
    )
    args = parser.parse_args()
    username = args.username.strip().lstrip("@")
    now_ms = int(time.time() * 1000)
    token = get_token()

    try:
        if token:
            profile_raw, rate = api_request("/user", token)
            authenticated = True
        elif username:
            profile_raw, rate = api_request(
                "/users/" + urllib.parse.quote(username, safe=""), token
            )
            authenticated = False
        else:
            emit(
                {
                    "ok": False,
                    "error": "no-token",
                    "authenticated": False,
                    "fetchedAt": now_ms,
                    "username": "",
                    "rate": {},
                }
            )
            return

        profile = pick_profile(profile_raw or {})
        login = profile["login"] or username
        warnings = []
        repos = []

        if authenticated:
            repos_path = (
                "/user/repos?sort=updated&per_page=%d"
                "&affiliation=owner,collaborator,organization_member"
            ) % REPO_LIMIT
        else:
            repos_path = "/users/%s/repos?sort=updated&per_page=%d&type=owner" % (
                urllib.parse.quote(login, safe=""),
                REPO_LIMIT,
            )

        try:
            repos_raw, repos_rate = api_request(repos_path, token)
            rate = merge_rate(rate, repos_rate)
            if isinstance(repos_raw, list):
                repos = [pick_repo(item) for item in repos_raw]
            else:
                warnings.append("repos")
        except ApiError as error:
            warnings.append("repos")
            rate = merge_rate(rate, error.rate)

        events = []
        if authenticated:
            events_path = "/users/%s/events?per_page=%d" % (
                urllib.parse.quote(login, safe=""),
                EVENT_LIMIT,
            )
        else:
            events_path = "/users/%s/events/public?per_page=%d" % (
                urllib.parse.quote(login, safe=""),
                EVENT_LIMIT,
            )
        try:
            events_raw, events_rate = api_request(events_path, token)
            rate = merge_rate(rate, events_rate)
            if isinstance(events_raw, list):
                events = [pick_event(item) for item in events_raw if isinstance(item, dict)]
                events.sort(key=lambda item: item.get("timestamp") or 0, reverse=True)
            else:
                warnings.append("events")
        except ApiError as error:
            warnings.append("events")
            rate = merge_rate(rate, error.rate)

        contributions = None
        try:
            contributions = fetch_contributions(login)
            if contributions is None:
                warnings.append("contributions")
        except Exception:  # HTML scraping must never break the API summary
            warnings.append("contributions")

        emit(
            {
                "ok": True,
                "authenticated": authenticated,
                "username": login,
                "fetchedAt": now_ms,
                "profile": profile,
                "repos": repos,
                "events": events,
                "contributions": contributions,
                "rate": rate,
                "warnings": warnings,
            }
        )
    except ApiError as error:
        emit(
            {
                "ok": False,
                "error": error.kind,
                "status": error.status,
                "message": error.message,
                "authenticated": bool(token),
                "fetchedAt": now_ms,
                "username": username,
                "rate": error.rate or {},
            }
        )
    except Exception as error:  # Never leave QML without a JSON response
        emit(
            {
                "ok": False,
                "error": "unknown",
                "message": str(error),
                "authenticated": bool(token),
                "fetchedAt": now_ms,
                "username": username,
                "rate": {},
            }
        )


if __name__ == "__main__":
    main()
