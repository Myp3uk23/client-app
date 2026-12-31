import os
from PIL import Image, ImageDraw

SIZE = 512

def rounded_rect(draw, box, radius, fill):
    draw.rounded_rectangle(box, radius=radius, fill=fill)

def make_icon():
    img = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # Фон (скруглённый квадрат, тёмно-синий)
    rounded_rect(d, (0, 0, SIZE, SIZE), 96, (15, 23, 42, 255))
    rounded_rect(d, (16, 16, SIZE - 16, SIZE - 16), 84, (13, 71, 161, 255))

    green = (61, 220, 132, 255)
    dark = (15, 23, 42, 255)

    # Усики робота
    d.line((206, 118, 174, 72), fill=green, width=16)
    d.line((306, 118, 338, 72), fill=green, width=16)
    d.ellipse((164, 62, 184, 82), fill=green)
    d.ellipse((328, 62, 348, 82), fill=green)

    # Голова Android (полукруг + прямая низ)
    d.rounded_rectangle((166, 104, 346, 224), radius=56, fill=green)
    # Глаза
    d.ellipse((210, 146, 234, 170), fill=(255, 255, 255, 255))
    d.ellipse((278, 146, 302, 170), fill=(255, 255, 255, 255))

    # Туловище
    d.rounded_rectangle((154, 236, 358, 380), radius=34, fill=green)

    # Руки
    d.rounded_rectangle((108, 240, 144, 360), radius=18, fill=green)
    d.rounded_rectangle((368, 240, 404, 360), radius=18, fill=green)

    # Ноги
    d.rounded_rectangle((194, 394, 236, 464), radius=18, fill=green)
    d.rounded_rectangle((276, 394, 318, 464), radius=18, fill=green)

    # Слой с отвёрткой (по диагонали)
    tools = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
    td = ImageDraw.Draw(tools)

    # Отвёртка вертикально по центру
    # Рукоятка
    td.rounded_rectangle((230, 90, 282, 210), radius=22, fill=(249, 115, 22, 255))
    # Металлический стержень
    td.rectangle((244, 210, 268, 390), fill=(203, 213, 225, 255))
    # Жало (плоское)
    td.polygon([(236, 390), (276, 390), (268, 430), (244, 430)], fill=(226, 232, 240, 255))

    # Контур для контраста
    td.line((236, 390, 244, 430), fill=dark, width=4)
    td.line((276, 390, 268, 430), fill=dark, width=4)

    tools_rot = tools.rotate(-38, resample=Image.BICUBIC, center=(256, 256))
    img = Image.alpha_composite(img, tools_rot)

    # Вторая отвёртка/ключ крест-накрест (чуть меньше, другим цветом)
    tools2 = Image.new('RGBA', (SIZE, SIZE), (0, 0, 0, 0))
    td2 = ImageDraw.Draw(tools2)
    td2.rounded_rectangle((236, 110, 276, 200), radius=18, fill=(239, 68, 68, 255))
    td2.rectangle((246, 200, 266, 380), fill=(148, 163, 184, 255))
    td2.rectangle((234, 380, 278, 420), fill=(203, 213, 225, 255))
    td2.rectangle((246, 392, 266, 408), fill=(15, 23, 42, 255))
    tools2_rot = tools2.rotate(38, resample=Image.BICUBIC, center=(256, 256))
    img = Image.alpha_composite(img, tools2_rot)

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
        # Если есть круглая иконка — тоже заменим
        round_path = os.path.join(target_dir, 'ic_launcher_round.png')
        if os.path.exists(round_path):
            icon.save(round_path)

    # Убираем adaptive-icon XML, если вдруг появился, чтобы везде использовалась наша PNG
    anydpi = os.path.join(res_root, 'mipmap-anydpi-v26')
    if os.path.isdir(anydpi):
        for f in os.listdir(anydpi):
            if f.startswith('ic_launcher'):
                os.remove(os.path.join(anydpi, f))

    print('Иконки сгенерированы')

if __name__ == '__main__':
    main()
