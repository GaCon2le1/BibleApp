"""Build self-contained App Store privacy and support pages from the iOS copy."""
import argparse
from html import escape
import json
from pathlib import Path
import re

CONTENT = Path(__file__).resolve().parents[1] / "BibleApp/BibleApp/Resources/RibbonPrivacy.json"

TEMPLATE = """<!doctype html>
<html lang="en"><head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="referrer" content="no-referrer">
<title>{title} · Ribbon</title>
<style>
*{{box-sizing:border-box}}
body{{margin:0;background:#f6f1e8;color:#2b261e;font:1.0625rem/1.65 -apple-system,BlinkMacSystemFont,system-ui,sans-serif}}
main{{width:min(42rem,90%);margin:auto;padding-bottom:3rem}}
nav,footer{{display:flex;flex-wrap:wrap;gap:1rem;align-items:center;justify-content:space-between}}
nav{{min-height:5rem;border-bottom:1px solid #d5c7b1}}
nav strong,h1,h2{{font-family:Georgia,serif;font-weight:normal;line-height:1.18}}
nav strong{{font-size:1.6rem;color:#802e2a}}
nav strong:before{{content:"";display:inline-block;width:.75rem;height:1.3rem;background:#802e2a;clip-path:polygon(0 0,100% 0,100% 100%,50% 78%,0 100%);margin-right:.55rem}}
h1{{font-size:clamp(2.1rem,6vw,3rem);margin:2rem 0 1.5rem}}
h2{{font-size:1.45rem;margin:1.6rem 0 .3rem;color:#324e43}}
a{{overflow-wrap:anywhere;color:#802e2a;text-underline-offset:.18em}}
p{{margin:.5rem 0 1rem}}
aside{{background:#fffdf9;padding:1rem 1.3rem;border-radius:1rem;margin:1.5rem 0}}
aside h2{{margin-top:.3rem}}
footer{{border-top:1px solid #d5c7b1;margin-top:2rem;padding-top:1rem;color:#655b4c;font-size:.94rem}}
</style></head>
<body><main><nav><strong>Ribbon</strong><a href="{other_url}">{other_title}</a></nav>
<h1>{title}</h1>{body}
<footer><span>{version}</span><a href="{other_url}">{other_title}</a></footer></main></body></html>
"""


def build(output: Path) -> None:
    data = json.loads(CONTENT.read_text(encoding="utf-8"))
    email = data["supportEmail"]
    if not re.fullmatch(r"[A-Za-z0-9._+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}", email):
        raise ValueError("Invalid support email")
    support = f"""<aside><h2>Contact the Ribbon team</h2>
<p>{escape(data["supportNote"])}</p>
<p><a href="mailto:{email}">{email}</a></p></aside>"""
    policy = "".join(f'<h2>{escape(s["title"])}</h2><p>{escape(s["body"])}</p>\n'
                     for s in data["sections"])
    help_text = """<h2>How do I listen offline?</h2>
<p>Open a KJV chapter and start playback. Choose Save, or use the download button while reading. Wait for the offline checkmark. To find it later, open Bible → Downloads.</p>
<h2>Where are my saved prayers and reflections?</h2>
<p>Open My Faith and choose Favorite prayers or Journal. Tap a journal entry to edit or delete it.</p>
<h2>Can I use Ribbon without analytics?</h2>
<p>Yes. In Today, open Settings and turn off Share usage data. You can leave both switches off. Turning on crash sharing turns off analytics and takes effect at the next launch. All listening and reading features remain available.</p>"""
    output.mkdir(parents=True, exist_ok=True)
    for filename, title, other_url, other_title, text in [
        ("privacy.html", "Privacy Policy", "support.html", "Contact Support", policy + support),
        ("support.html", "Contact Support", "privacy.html", "Privacy Policy", support + help_text),
    ]:
        page = TEMPLATE.format(title=title, other_url=other_url, other_title=other_title,
                               version=escape(data["version"]), body=text)
        (output / filename).write_text(page, encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("output", type=Path, help="Output directory for the two static HTML files")
    build(parser.parse_args().output)
