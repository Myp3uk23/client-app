import os
from PIL import Image, ImageDraw

SIZE = 512

def make_icon():
    img = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # Тёмный скруглённый фон
    d.rounded_rectangle((0, 0, SIZE, SIZE), radius=112, fill=(15, 23, 42, 255))

    cx, cy = SIZE // 2, SIZE // 2
    r = 172

    # Голубой круг
    d.ellipse((cx - r, cy - r, cx + r, cy + r), outline=(56, 189, 248, 255), width=20)

    # Отвёртка под 45 градусов
    tools = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
    td = ImageDraw.Draw(tools)

    # Рукоятка
    td.rounded_rectangle((cx - 38, cy - 190, cx + 38, cy - 40), radius=24, fill=(248, 250, 252, 255))
    # Стержень
    td.rectangle((cx - 14, cy - 40, cx + 14, cy + 150), fill=(203, 213, 225, 255))
    # Жало
    td.polygon([(cx - 24, cy + 150), (cx + 24, cy + 150), (cx + 14, cy + 200), (cx - 14, cy + 200)], fill=(226, 232, 240, 255))
    td.line((cx - 24, cy + 150, cx - 14, cy + 200), fill=(15, 23, 42, 255), width=4)
    td.line((cx + 24, cy + 150, cx + 14, cy + 200), fill=(15, 23, 42, 255), width=4)

    tools_rot = tools.rotate(-45, resample=Image.BICUBIC, center=(cx, cy))
    img = Image.alpha_composite(img, tools_rot)

    return img

def main():
    base = make_icon()
    sizes = {
        'mipmap-mdpi': 48,
        'mipmap-hdpi': 72,
        'mipmap-xhdpi': 96,
        'mipmap-xxhdpi': 144,
        'mipmap-xxxhdpi': 192,
    }
    res_root = 'android/app/src/main/res'

    for folder, sz in sizes.items():
        target_dir = os.path.join(res_root, folder)
        os.makedirs(target_dir, exist_ok=True)
        icon = base.resize((sz, sz), Image.LANCZOS)
        icon.save(os.path.join(target_dir, 'ic_launcher.png'))
        round_path = os.path.join(target_dir, 'ic_launcher_round.png')
        if os.path.exists(round_path):
            icon.save(round_path)

    anydpi = os.path.join(res_root, 'mipmap-anydpi-v26')
    if os.path.isdir(anydpi):
        for f in os.listdir(anydpi):
            if f.startswith('ic_launcher'):
                os.remove(os.path.join(anydpi, f))

    print('Иконки сгенерированы')

if __name__ == '__main__':
    main()
