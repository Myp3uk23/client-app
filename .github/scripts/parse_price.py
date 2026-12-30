import json
import os
import re
import glob
from datetime import datetime
import openpyxl


def to_float(v):
    if v is None:
        return None
    if isinstance(v, (int, float)):
        return float(v)
    s = str(v).replace('\xa0', '').replace(' ', '').replace(',', '.')
    s = re.sub(r'[^0-9.\-]', '', s)
    try:
        return float(s)
    except Exception:
        return None


BRANDS = [
    ('Huawei Honor', 'Honor'),
    ('Honor', 'Honor'),
    ('Huawei', 'Huawei'),
    ('Apple', 'Apple'),
    ('iPhone', 'Apple'),
    ('Samsung', 'Samsung'),
    ('Galaxy', 'Samsung'),
    ('Xiaomi', 'Xiaomi'),
    ('Redmi', 'Xiaomi'),
    ('POCO', 'Xiaomi'),
    ('Realme', 'Realme'),
    ('OPPO', 'OPPO'),
    ('Vivo', 'Vivo'),
    ('OnePlus', 'OnePlus'),
    ('Google Pixel', 'Google'),
    ('Pixel', 'Google'),
    ('Tecno', 'Tecno'),
    ('Infinix', 'Infinix'),
    ('Nokia', 'Nokia'),
    ('Motorola', 'Motorola'),
    ('Sony', 'Sony'),
    ('Meizu', 'Meizu'),
    ('ZTE', 'ZTE'),
    ('Nothing', 'Nothing'),
]

PREFIX_RE = re.compile(
    r'^(дисплейный\s+модуль|дисплей|акб|аккумуляторная\s+батарея|аккумулятор|батарея)\b[\s,:\-]*(для\s+)?',
    re.IGNORECASE
)
CUT_RE = re.compile(
    r'\b(amoled|oled|lcd|tft|inc|incell|ориг\w*|копия|сервис\w*|черн\w*|бел\w*|син\w*|золот\w*|серебр\w*|с\s+рамкой|без\s+рамки|в\s+сборе|шт)\b',
    re.IGNORECASE
)


def clean_model(s):
    s = re.sub(r'\([^)]*\)', ' ', s)
    s = s.split('+')[0]
    s = s.split(',')[0]
    s = CUT_RE.split(s)[0]
    s = re.sub(r'\s+', ' ', s).strip(' -–—')
    return s


def extract_brand_model(name):
    text = PREFIX_RE.sub('', name.strip()).strip()
    for alias, brand in BRANDS:
        m = re.search(r'(?i)(?<![a-zа-я0-9])' + re.escape(alias) + r'(?![a-zа-я0-9])', text)
        if m:
            if alias.lower() in ('iphone', 'galaxy', 'pixel'):
                model = text[m.start():]
            else:
                model = text[m.end():]
            model = clean_model(model)
            return brand, model or 'Без модели'
    return 'Другие', clean_model(text)[:60] or name[:60]


def detect_category(name):
    low = name.lower()
    if 'акб' in low or 'аккумулятор' in low:
        bad = ['плата', 'контроллер', 'bms', 'программатор', 'jcid', 'шлейф', 'разъем', 'клемм']
        if any(w in low for w in bad):
            return None
        return 'battery'
    if 'дисплей' in low:
        bad = ['пленка', 'стекло', 'шлейф', 'разъем', 'кнопка']
        if any(w in low for w in bad):
            return None
        return 'display'
    return None


def find_price_file():
    for pattern in ['price/*.xlsx', '*.xlsx']:
        for path in sorted(glob.glob(pattern)):
            base = os.path.basename(path)
            if base.startswith('~$') or base.startswith('.'):
                continue
            return path
    return None


def parse_excel(path):
    wb = openpyxl.load_workbook(path, data_only=True, read_only=True)
    sheet = wb['ЛИСТ_1'] if 'ЛИСТ_1' in wb.sheetnames else wb.active

    name_col = None
    price_col = None
    header_row = None

    max_r = min(30, sheet.max_row or 1)
    max_c = min(30, sheet.max_column or 1)

    for r in range(1, max_r + 1):
        for c in range(1, max_c + 1):
            val = str(sheet.cell(r, c).value or '').lower()
            if 'номенклатура' in val:
                name_col = c
                header_row = r
            if 'оптов' in val and 'цен' in val:
                price_col = c

    if not name_col or not price_col or not header_row:
        return []

    best = {}
    for row in sheet.iter_rows(min_row=header_row + 1, values_only=False):
        name_val = row[name_col - 1].value if name_col - 1 < len(row) else None
        if not name_val:
            for c in range(max(0, name_col - 3), min(len(row), price_col - 1)):
                v = row[c].value
                if isinstance(v, str) and len(v.strip()) > 5:
                    name_val = v
                    break
        if not isinstance(name_val, str) or len(name_val.strip()) < 3:
            continue

        price_val = row[price_col - 1].value if price_col - 1 < len(row) else None
        price = to_float(price_val)
        if price is None or price <= 0:
            continue

        name = name_val.strip()
        category = detect_category(name)
        if not category:
            continue

        brand, model = extract_brand_model(name)
        if not model:
            continue

        key = (category, brand.lower(), model.lower())
        if key not in best or price < best[key]['price']:
            best[key] = {
                'category': category,
                'brand': brand,
                'model': model,
                'price': round(price, 2),
            }

    return list(best.values())


def write_json(items, version):
    os.makedirs('assets', exist_ok=True)
    data = {'version': version, 'items': items}
    with open('assets/prices.json', 'w', encoding='utf-8') as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
    print('Записано позиций:', len(items))


def main():
    version = os.environ.get('PRICE_VERSION') or datetime.utcnow().strftime('%Y%m%d%H%M%S')
    path = find_price_file()
    if not path:
        print('Excel-файл не найден, использую демо-прайс')
        demo = [
            {'category': 'display', 'brand': 'Apple', 'model': 'iPhone 11', 'price': 4500.0},
            {'category': 'display', 'brand': 'Apple', 'model': 'iPhone 12', 'price': 7500.0},
            {'category': 'display', 'brand': 'Apple', 'model': 'iPhone 13', 'price': 9500.0},
            {'category': 'battery', 'brand': 'Apple', 'model': 'iPhone 11', 'price': 1200.0},
            {'category': 'battery', 'brand': 'Samsung', 'model': 'Galaxy A52', 'price': 1500.0},
        ]
        write_json(demo, version)
        return

    print('Парсим файл:', path)
    items = parse_excel(path)
    if not items:
        print('Подходящих позиций не найдено, оставляю демо-прайс')
        demo = [
            {'category': 'display', 'brand': 'Apple', 'model': 'iPhone 11', 'price': 4500.0},
            {'category': 'display', 'brand': 'Apple', 'model': 'iPhone 12', 'price': 7500.0},
            {'category': 'display', 'brand': 'Apple', 'model': 'iPhone 13', 'price': 9500.0},
            {'category': 'battery', 'brand': 'Apple', 'model': 'iPhone 11', 'price': 1200.0},
            {'category': 'battery', 'brand': 'Samsung', 'model': 'Galaxy A52', 'price': 1500.0},
        ]
        write_json(demo, version)
        return

    items.sort(key=lambda x: (x['category'], x['brand'].lower(), x['model'].lower()))
    write_json(items, version)


if __name__ == '__main__':
    main()
