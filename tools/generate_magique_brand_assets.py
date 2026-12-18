"""Generate app icons from the supplied Magique Group logo. Requires Pillow."""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
logo = Image.open(ROOT / "assets/images/magique-group.png").convert("RGBA")
# The supplied 1111 x 709 artwork has the emblem above the wordmark.
if logo.size != (1111, 709):
    raise ValueError("Review the emblem crop for the new source artwork.")
mark = logo.crop((320, 0, 725, 400))
mark = mark.crop(mark.getbbox())
ui_assets = ROOT / "packages/magique_ui/assets/images"
ui_assets.mkdir(parents=True, exist_ok=True)
mark.save(ui_assets / "magique-mark.png")

def icon(size, padding, transparent=False):
    canvas = Image.new("RGBA", (size, size), (255, 255, 255, 0 if transparent else 255))
    limit = round(size * (1 - 2 * padding))
    scaled = mark.copy()
    scaled.thumbnail((limit, limit), Image.Resampling.LANCZOS)
    canvas.alpha_composite(scaled, ((size - scaled.width) // 2, (size - scaled.height) // 2))
    return canvas

for app in ("magique_portal", "magique_client", "magique_pos", "magique_ops"):
    root = ROOT / "apps" / app
    logo.save(root / "assets/images/magical_logo.png")
    web = root / "web"
    if web.is_dir():
        icons = web / "icons"
        icons.mkdir(exist_ok=True)
        for size in (192, 512):
            icon(size, .12).save(icons / f"Icon-{size}.png")
            icon(size, .20).save(icons / f"Icon-maskable-{size}.png")
        icon(32, .08).save(web / "favicon.png")
        icon(180, .12).save(web / "apple-touch-icon.png")
    res = root / "android/app/src/main/res"
    for path in res.glob("mipmap-*/ic_launcher.png"):
        icon(Image.open(path).width, .12).save(path)
    for path in res.glob("drawable-*/ic_launcher_foreground.png"):
        icon(Image.open(path).width, .20).save(path)
