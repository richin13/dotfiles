#!/usr/bin/env -S uv run --script
# /// script
# requires-python = ">=3.13"
# dependencies = [
#    "boto3",
#    "httpx",
# ]
# ///
"""Send a test Responses API request to the Bedrock mantle and runtime endpoints."""

import argparse
import json
import typing as t

import boto3
import httpx
from botocore.auth import SigV4Auth
from botocore.awsrequest import AWSRequest
from botocore.credentials import ReadOnlyCredentials

ENDPOINTS: dict[str, tuple[str, str]] = {
    "mantle": ("https://bedrock-mantle.{region}.api.aws/openai/v1/responses", "bedrock-mantle"),
    "runtime": ("https://bedrock-runtime.{region}.amazonaws.com/openai/v1/responses", "bedrock"),
}
PROMPT = "Use web search: what is the latest stable Python release? Answer in one line with the source URL."


def build_body(model: str, web_search: bool) -> str:
    """Build the JSON request body."""
    body: dict[str, t.Any] = {"model": model, "input": PROMPT, "max_output_tokens": 400}
    if web_search:
        body["tools"] = [{"type": "web_search"}]
    return json.dumps(body)


def signed_post(url: str, service: str, region: str, body: str, creds: ReadOnlyCredentials) -> httpx.Response:
    """POST the body to the URL with a SigV4 signature."""
    req = AWSRequest(method="POST", url=url, data=body, headers={"Content-Type": "application/json"})
    SigV4Auth(creds, service, region).add_auth(req)
    return httpx.post(url, content=body, headers=dict(req.headers), timeout=120)


def report(name: str, service: str, resp: httpx.Response) -> None:
    """Print the status, search calls, and answer from a response."""
    print(f"== {name} [{service}] HTTP {resp.status_code}")
    try:
        data: dict[str, t.Any] = resp.json()
    except ValueError:
        print(resp.text[:800])
        return
    if resp.status_code != 200:
        print(json.dumps(data)[:800])
        return
    for item in data.get("output", []):
        if item.get("type") == "web_search_call":
            print("web_search_call:", item.get("status"), json.dumps(item.get("action"))[:200])
        elif item.get("type") == "message":
            print("answer:", " ".join(c.get("text", "") for c in item.get("content", []))[:500])
    print("error:", data.get("error"), "| usage:", data.get("usage", {}).get("total_tokens"))


def main() -> None:
    """Run the test against the selected endpoints."""
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("endpoints", nargs="*", choices=list(ENDPOINTS), default=list(ENDPOINTS))
    parser.add_argument("--model", default="openai.gpt-6.1-sol", help="runtime needs an inference profile ID")
    parser.add_argument("--web-search", action="store_true", help="enable the hosted web_search tool")
    parser.add_argument("--profile", default="ai")
    parser.add_argument("--region", default="us-east-1")
    args = parser.parse_args()

    creds = boto3.Session(profile_name=args.profile).get_credentials().get_frozen_credentials()
    body = build_body(args.model, args.web_search)
    for name in args.endpoints:
        url, service = ENDPOINTS[name]
        report(name, service, signed_post(url.format(region=args.region), service, args.region, body, creds))


if __name__ == "__main__":
    main()
