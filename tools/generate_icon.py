from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
SIZE = 1024
yy, xx = np.mgrid[0:SIZE, 0:SIZE]
base = np.zeros((SIZE, SIZE, 3), dtype=np.float32)
base[:] = (5, 12, 22)
for cx, cy, radius, color, strength in [
    (850, 120, 780, (20, 135, 102), 0.72),
    (80, 940, 700, (14, 66, 82), 0.55),
]:
    distance = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
    weight = np.clip(1 - distance / radius, 0, 1) ** 2 * strength
    for channel in range(3):
        base[:, :, channel] += weight * color[channel]
base = np.clip(base, 0, 255).astype(np.uint8)
image = Image.fromarray(base, "RGB").convert("RGBA")

# Soft neon aura behind the chart.
glow = Image.new("RGBA", image.size)
gd = ImageDraw.Draw(glow)
points = [(180, 690), (330, 570), (455, 625), (610, 390), (720, 465), (860, 275)]
gd.line(points, fill=(72, 255, 179, 210), width=42, joint="curve")
glow = glow.filter(ImageFilter.GaussianBlur(42))
image = Image.alpha_composite(image, glow)

# Subtle glass disc and precision ring.
overlay = Image.new("RGBA", image.size)
d = ImageDraw.Draw(overlay)
d.ellipse((110, 110, 914, 914), fill=(255, 255, 255, 7), outline=(151, 255, 214, 32), width=3)
d.ellipse((145, 145, 879, 879), outline=(255, 255, 255, 12), width=2)
for y in (330, 500, 670):
    d.line((200, y, 824, y), fill=(255, 255, 255, 10), width=2)
image = Image.alpha_composite(image, overlay)

# Crisp portfolio pulse line.
line_layer = Image.new("RGBA", image.size)
d = ImageDraw.Draw(line_layer)
d.line(points, fill=(100, 245, 184, 255), width=24, joint="curve")
for x, y in points[1:-1]:
    d.ellipse((x - 10, y - 10, x + 10, y + 10), fill=(111, 255, 197, 255))
d.ellipse((827, 242, 893, 308), fill=(7, 28, 27, 255), outline=(139, 255, 208, 255), width=12)
d.ellipse((849, 264, 871, 286), fill=(225, 255, 242, 255))
image = Image.alpha_composite(image, line_layer)

# Quiet lower baseline gives the mark a finished, balanced silhouette.
base_layer = Image.new("RGBA", image.size)
d = ImageDraw.Draw(base_layer)
d.rounded_rectangle((180, 770, 844, 786), radius=8, fill=(127, 255, 207, 36))
d.rounded_rectangle((180, 770, 530, 786), radius=8, fill=(127, 255, 207, 110))
image = Image.alpha_composite(image, base_layer).convert("RGB")

output = ROOT / "SkinPulse" / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon.png"
image.save(output, optimize=True)
print(output)
