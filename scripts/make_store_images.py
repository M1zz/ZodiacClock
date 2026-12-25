#!/usr/bin/env python3
"""스토어 그림(스크린샷 · 헤더 · 검색 결과)을 원본 캡처로 만든다: HTML → 헤드리스 Chrome.

사용법: python3 scripts/make_store_images.py [iphone|ipad|watch|creative ...]   (없으면 전부)
원본은 scripts/capture_raw.sh 가 docs/screenshots/raw/ 에 찍는다.

헤더 · 검색 결과의 글은 Apple 템플릿의 안전 영역 안에만 둔다. 밖은 기기에 따라 잘린다.
글이 자리를 넘으면 그림을 만들지 않고 멈춘다.
"""
import pathlib, subprocess, sys, tempfile, time

ROOT = pathlib.Path(__file__).resolve().parent.parent
SHOTS = ROOT / "docs" / "screenshots"
ART = ROOT / "Shared" / "Assets.xcassets"
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
STORE = {"ko": "ko", "en": "en-US"}

# 원본 이름, 배치, 어두운 바탕 여부, 언어별 (헤드라인, 보조 문장)
SLIDES = [
    ("01-now", "top", False, {
        "ko": ("지금 할 일이<br>바로 보여요", "숫자 대신 그림으로 보는 하루"),
        "en": ("See what<br>to do now", "Your day in pictures, not numbers")}),
    ("02-last-hour", "bottom", False, {
        "ko": ("남은 시간이<br>눈에 보여요", "다음 일과 한 시간 전부터 줄어드는 부채꼴"),
        "en": ("Watch the last<br>hour shrink", "A full circle is one hour")}),
    ("03-timer", "top", False, {
        "ko": ("얼마나 남았는지<br>크기로 보는 타이머", "5분부터 60분까지"),
        "en": ("A timer<br>you can see", "From 5 to 60 minutes")}),
    ("04-routines", "bottom", False, {
        "ko": ("요일마다<br>내 일과대로", "그림과 이름, 시각만 정하면 끝"),
        "en": ("Your routines,<br>day by day", "Pick a picture, a name and a time")}),
    ("05-night", "top", True, {
        "ko": ("밤에는<br>재촉하지 않아요", "잠자는 시간엔 화면이 어두워져요"),
        "en": ("Quiet<br>at night", "The screen goes dark at sleep time")}),
]
HEADER = {"ko": ("하루 일과 시계", "지금은 무엇,<br>다음은 무엇"),
          "en": ("Visual schedule", "What’s now.<br>What’s next.")}
SEARCH = {"ko": ("하루 일과 시계", "지금 할 일이<br>바로 보여요", "숫자 대신 그림으로 보는 하루"),
          "en": ("Visual schedule", "See what<br>to do now", "Your day in pictures, not numbers")}

CSS = """
* { margin:0; padding:0; box-sizing:border-box; }
html,body { width:%(W)dpx; height:%(H)dpx; overflow:hidden; }
body { position:relative; background:%(bg)s; color:%(ink)s; word-break:keep-all;
  font-family:-apple-system,"SF Pro Display","Apple SD Gothic Neo",sans-serif; }
.text { position:absolute; display:flex; flex-direction:column; justify-content:center; }
.eyebrow { font-weight:700; color:#b8402b; line-height:1.2; }
.headline { font-weight:800; letter-spacing:-.03em; line-height:1.18; }
.sub { font-weight:500; color:%(muted)s; line-height:1.35; }
.device { position:absolute; background:#171923; }
.device img { width:100%%; display:block; }
.animal { position:absolute; border-radius:50%%; display:flex; align-items:center; justify-content:center; }
.animal img { width:72%%; }
"""
LIGHT = dict(bg="#e3e7f0", ink="#171923", muted="#4a5060")
DARK = dict(bg="#1c2147", ink="#eef0f4", muted="#b9bfd2")
FIT = """<script>
document.fonts.ready.then(() => {
  const box = document.querySelector('.text'), h = document.querySelector('.headline');
  const want = h.querySelectorAll('br').length + 1;
  const bad = () => box.scrollHeight > box.clientHeight + 1 || box.scrollWidth > box.clientWidth + 1 ||
    Math.round(h.getBoundingClientRect().height / parseFloat(getComputedStyle(h).lineHeight)) > want;
  let size = +h.dataset.max;
  h.style.fontSize = size + 'px';
  while (bad() && size > +h.dataset.min) { size -= 4; h.style.fontSize = size + 'px'; }
  document.body.dataset.fit = bad() ? 'no' : 'yes';
});
</script>"""


def device(img, left, top, width, rotate=0, tablet=False):
    pad, radius = width * .025, width * (.05 if tablet else .15)
    # 아이패드 상태 막대의 날짜는 시뮬레이터 언어를 따라가므로 위 52px 를 잘라 낸다.
    crop = "aspect-ratio:2064/2700;object-fit:cover;object-position:bottom;" if tablet else ""
    return (f'<div class="device" style="left:{left}px;top:{top}px;width:{width}px;padding:{pad}px;'
            f'border-radius:{radius}px;transform:rotate({rotate}deg);box-shadow:0 {width*.05}px {width*.12}px rgba(23,25,35,.28)">'
            f'<img src="{img.as_uri()}" style="{crop}border-radius:{radius - pad}px"></div>')


def animal(n, color, left, top, size):
    art = ART / f"z{n}.imageset" / f"z{n}.svg"
    return (f'<div class="animal" style="left:{left}px;top:{top}px;width:{size}px;height:{size}px;background:{color}">'
            f'<img src="{art.as_uri()}"></div>')


def text(box, headline, sizes, eyebrow=None, sub=None, small=0, align="center"):
    l, t, r, b = box
    parts = []
    if eyebrow:
        parts.append(f'<div class="eyebrow" style="font-size:{small}px;margin-bottom:{small*.3}px">{eyebrow}</div>')
    parts.append(f'<div class="headline" data-max="{sizes[0]}" data-min="{sizes[1]}">{headline}</div>')
    if sub:
        parts.append(f'<div class="sub" style="font-size:{small}px;margin-top:{small*.5}px">{sub}</div>')
    return f'<div class="text" style="left:{l}px;top:{t}px;width:{r-l}px;height:{b-t}px;text-align:{align}">{"".join(parts)}</div>'


def chrome(command, log, done):
    """Chrome 은 일을 끝내고도 안 닫힐 때가 있어, 결과가 나오면(done) 바로 닫는다."""
    with open(log, "w") as output:
        process = subprocess.Popen(command, stdout=output, stderr=subprocess.DEVNULL)
        for _ in range(300):
            if done() or process.poll() is not None:
                break
            time.sleep(.1)
        process.kill()
        process.wait()


def is_whole_png(path):
    return path.exists() and path.read_bytes()[-8:-4] == b"IEND"


def render(out, W, H, theme, body, lang):
    page = (f'<!doctype html><html lang="{lang}"><head><meta charset="utf-8"><style>{CSS % dict(theme, W=W, H=H)}</style>'
            f'</head><body>{body}{FIT}</body></html>')
    out.parent.mkdir(parents=True, exist_ok=True)
    out.unlink(missing_ok=True)
    with tempfile.TemporaryDirectory(ignore_cleanup_errors=True) as tmp:
        html = pathlib.Path(tmp) / "page.html"
        html.write_text(page, encoding="utf-8")
        # 임시 프로필을 써야 켜져 있는 Chrome 과 부딪히지 않는다.
        base = [CHROME, "--headless=new", f"--user-data-dir={tmp}/profile", "--no-first-run", "--use-mock-keychain",
                f"--window-size={W},{H}", "--force-device-scale-factor=1", "--hide-scrollbars", "--disable-gpu",
                "--virtual-time-budget=3000", "--allow-file-access-from-files"]
        dom = pathlib.Path(tmp) / "dom.html"
        chrome(base + ["--dump-dom", html.as_uri()], dom, lambda: "</html>" in dom.read_text())
        if 'data-fit="yes"' not in dom.read_text():
            raise SystemExit(f"글이 자리를 넘는다: {out}")
        chrome(base + [f"--screenshot={out}", html.as_uri()], "/dev/null", lambda: is_whole_png(out))
    if not is_whole_png(out):
        raise SystemExit(f"그리지 못했다: {out}")
    print(out.relative_to(ROOT))


def screenshots(kind):
    tablet = kind == "ipad"
    W, H = (2064, 2752) if tablet else (1242, 2688)
    dev = 1500 if tablet else 980
    for lang, locale in STORE.items():
        for name, place, dark, words in SLIDES:
            headline, sub = words[lang]
            shot = SHOTS / "raw" / kind / lang / f"{name}.png"
            dev_h = dev * (.95 * (2700 / 2064 if tablet else 2868 / 1320) + .05)
            room = 660 if tablet else 640           # 글이 쓰는 높이
            left = (W - dev) / 2
            if place == "top":
                box, top = (80, 60, W - 80, room), room + 30
            else:
                box, top = (80, H - room, W - 80, H - 60), H - room - 30 - dev_h
            body = device(shot, left, top, dev, tablet=tablet) + text(
                box, headline, (150 if tablet else 124, 80), sub=sub, small=66 if tablet else 54)
            # 기기는 크기로 가리므로 아이폰과 아이패드 그림을 한 로케일 폴더에 둔다.
            out = SHOTS / "marketing" / locale / f"{name}{'-ipad' if tablet else ''}.png"
            render(out, W, H, DARK if dark else LIGHT, body, lang)


def watch():
    """워치는 화면 그대로 올린다. 시뮬레이터의 시계는 바꿀 수 없어, 찍은 장면의 시각으로 다시 적는다."""
    from PIL import Image, ImageDraw, ImageFont
    font = ImageFont.truetype("/System/Library/Fonts/SFCompact.ttf", 35)
    font.set_variation_by_name("Medium")
    for lang, locale in STORE.items():
        for name, time_text in (("01-now", "8:35"), ("02-last-hour", "11:35"), ("03-next", "8:35")):
            image = Image.open(SHOTS / "raw" / "watch" / lang / f"{name}.png").convert("RGB")
            draw = ImageDraw.Draw(image)
            draw.rectangle((250, 30, 400, 76), fill=image.getpixel((240, 50)))
            draw.text((385, 64), time_text, font=font, fill="white", anchor="rs")
            out = SHOTS / "watch" / locale / f"{name}.png"
            out.parent.mkdir(parents=True, exist_ok=True)
            image.save(out)
            print(out.relative_to(ROOT))


def creative():
    for lang, locale in STORE.items():
        raw = SHOTS / "raw" / "iphone" / lang
        eyebrow, headline = HEADER[lang]
        body = (device(raw / "01-now.png", 330, 250, 640, -7) + device(raw / "02-last-hour.png", 2870, 250, 640, 7)
                + animal(4, "#3FA796", 40, 90, 230) + animal(6, "#F6C833", 60, 1300, 250)
                + animal(8, "#D1553F", 3560, 80, 230) + animal(2, "#2F6FB5", 3540, 1310, 250)
                + text((1097, 493, 2743, 1154), headline, (230, 130), eyebrow=eyebrow, small=88))
        render(SHOTS / "creative" / locale / "header.png", 3840, 1646, LIGHT, body, lang)

        eyebrow, headline, sub = SEARCH[lang]
        l, t, r, b = 836, 765, 3004, 1795
        body = (device(raw / "01-now.png", 2130, 330, 860)
                + animal(4, "#3FA796", 180, 240, 330) + animal(6, "#F6C833", 420, 2010, 360)
                + animal(8, "#D1553F", 3300, 260, 330) + animal(2, "#2F6FB5", 3240, 1960, 360)
                + text((l, t, 2060, b), headline, (240, 130), eyebrow=eyebrow, sub=sub, small=82, align="left"))
        render(SHOTS / "creative" / locale / "search.png", 3840, 2560, LIGHT, body, lang)


if __name__ == "__main__":
    for kind in sys.argv[1:] or ["iphone", "ipad", "watch", "creative"]:
        {"watch": watch, "creative": creative}.get(kind, lambda: screenshots(kind))()
