"""Configure Flutter-generated Android host; never modify the original template."""
from pathlib import Path

root = Path(__file__).resolve().parents[1] / 'football/android'
p = root / 'app/src/main/AndroidManifest.xml'
s = p.read_text().replace('android:label="futbol_takip"', 'android:label="Futbol Takip"')
s = s.replace('<application', '<uses-permission android:name="android.permission.INTERNET" />\n    <application', 1)
p.write_text(s)
p = root / 'app/build.gradle.kts'
s = p.read_text().replace('minSdk = flutter.minSdkVersion', 'minSdk = maxOf(23, flutter.minSdkVersion)')
p.write_text(s)
# A simple football launcher icon; independent of the gallery application.
res = root / 'app/src/main/res'
for density, size in [('mdpi', 48), ('hdpi', 72), ('xhdpi', 96), ('xxhdpi', 144), ('xxxhdpi', 192)]:
    # Generated with Pillow in CI; no binary design assets added to the repo.
    from PIL import Image, ImageDraw
    import math
    image = Image.new('RGB', (size, size), '#CC2424')
    draw = ImageDraw.Draw(image)
    draw.ellipse((size*.18, size*.18, size*.82, size*.82), fill='white')
    points = [(size*.5 + size*.14*math.cos(-math.pi/2+i*2*math.pi/5), size*.5+size*.14*math.sin(-math.pi/2+i*2*math.pi/5)) for i in range(5)]
    draw.polygon(points, fill='#CC2424')
    dest = res / f'mipmap-{density}/ic_launcher.png'
    dest.parent.mkdir(parents=True, exist_ok=True)
    image.save(dest)
print('Futbol Takip Android host configured')
