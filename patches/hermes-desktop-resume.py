"""Hermes 1.1.1: name the Desktop surface before a cold resume mints a runtime."""
from pathlib import Path

root = Path("apps/desktop/src")


def amend(file, old, new, count=1):
    path = root / file
    text = path.read_text()
    if text.count(old) != count:
        raise SystemExit(f"Review upstream Desktop resume changes in {file}")
    path.write_text(text.replace(old, new))


# Keep the scope to interactive chat. Never relabel bot/group sessions.
amend("app/contrib/hooks/use-session-tile-delegate.ts",
      "'session.resume', {\n                  session_id: storedSessionId,",
      "'session.resume', {\n                  source: 'desktop',\n                  session_id: storedSessionId,")
amend("api/client.ts",
      "session_id: sessionId,\n          defer_history: true,",
      "session_id: sessionId,\n          source: 'desktop',\n          defer_history: true,")
amend("api/client.ts", "'session.resume', { session_id: sessionId, profile }",
      "'session.resume', { session_id: sessionId, profile, source: 'desktop' }", 2)
amend("app/session/hooks/use-prompt-actions/slash-desktop-commands.ts",
      "session_id: out.sessionId\n", "session_id: out.sessionId, source: 'desktop'\n", 2)
amend("app/session/hooks/use-prompt-actions/slash-session-commands.ts",
      "'session.resume', { session_id: sessionId }",
      "'session.resume', { session_id: sessionId, source: 'desktop' }")
