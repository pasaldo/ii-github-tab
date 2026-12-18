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
import subprocess
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

API = "https://api.github.com"
KEYRING_SERVICE = "ii-github-tab"
USER_AGENT = "ii-github-tab"
TIMEOUT = 15
REPO_LIMIT = 12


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

        emit(
            {
                "ok": True,
                "authenticated": authenticated,
                "username": login,
                "fetchedAt": now_ms,
                "profile": profile,
                "repos": repos,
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
