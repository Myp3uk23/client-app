import json
import os
import re
import glob
from datetime import datetime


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
    r'^(дисплейный\s+модуль|дисплей|экран|акб|аккумуляторная\s+батарея|аккумулятор|батарея)\b[\s,:\-]*(для\s+)?',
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
    bad = [
        'плат', 'контроллер', 'bms', 'программатор', 'jcid', 'шлейф',
        'разъем', 'разъём', 'клемм', 'ламп', 'паяльн', 'стекл', 'пленк', 'плёнк',
        'рамк', 'кнопк', 'скотч', 'инструмент', 'станция', 'анализатор'
    ]
    if any(w in low for w in bad):
        return None

    if 'акб' in low or 'аккумулятор' in low or 'батаре' in low:
        return 'battery'

    if 'дисплей' in low or 'экран' in low or ('модуль' in low and ('amoled' in low or 'oled' in low or 'lcd' in low)):
        return 'display'

    return None


def find_price_file():
    patterns = [
        'price/*.xlsx', '*.xlsx',
        'price/*.xls', '*.xls',
    ]
    for pattern in patterns:
        for path in sorted(glob.glob(pattern)):
            base = os.path.basename(path)
            if base.startswith('~$') or base.startswith('.'):
                continue
            return path
    return None


def find_header(all_rows):
    name_col = None
    price_col = None
    header_row = None

    for r_idx, row in enumerate(all_rows[:40]):
        for c_idx, val in enumerate(row[:40]):
            text = str(val or '').lower()
            if 'номенклатура' in text or 'наименование' in text:
                name_col = c_idx + 1
                header_row = r_idx + 1
            if 'оптов' in text and 'цен' in text:
                price_col = c_idx + 1

    if not price_col:
        for r_idx, row in enumerate(all_rows[:40]):
            for c_idx, val in enumerate(row[:40]):
                text = str(val or '').lower()
                if 'рознич' in text and 'цен' in text:
                    price_col = c_idx + 1
                    if not header_row:
                        header_row = r_idx + 1

    return name_col, price_col, header_row
    def process_rows(all_rows):
        print('Всего строк прочитано:', len(all_rows))
        name_col, price_col, header_row = find_header(all_rows)
        print('Шапка: name_col =', name_col, ', price_col =', price_col, ', header_row =', header_row)

    if not price_col or not header_row:
        return []

    if not name_col:
        name_col = max(1, price_col - 5)

    best = {}
    accepted_samples = []
    rejected_samples = []

    for row in all_rows[header_row:]:
        name_val = row[name_col - 1] if name_col - 1 < len(row) else None

        if not name_val or not isinstance(name_val, str) or len(name_val.strip()) < 3:
            for c in range(max(0, name_col - 3), min(len(row), price_col - 1)):
                v = row[c]
                if isinstance(v, str) and len(v.strip()) > 5:
                    name_val = v
                    break

        if not isinstance(name_val, str) or len(name_val.strip()) < 3:
            continue

        price_val = row[price_col - 1] if price_col - 1 < len(row) else None
        price = to_float(price_val)
        if price is None or price <= 0:
            continue

        name = name_val.strip()
        category = detect_category(name)
        if not category:
            if len(rejected_samples) < 5 and ('диспл' in name.lower() or 'акб' in name.lower() or 'аккум' in name.lower()):
                rejected_samples.append(name[:80])
            continue

        brand, model = extract_brand_model(name)
        if not model:
            continue

        key = (category, brand.lower(), model.lower())
        if len(accepted_samples) < 5:
            accepted_samples.append(f'{category} | {brand} | {model} | {price}')

        if key not in best or price < best[key]['price']:
            best[key] = {
                'category': category,
                'brand': brand,
                'model': model,
                'price': round(price, 2),
            }

    print('Примеры отсеянных (с ключевыми словами):', rejected_samples)
    print('Примеры принятых:', accepted_samples)
    return list(best.values())


def parse_xlsx(path):
    import openpyxl
    wb = openpyxl.load_workbook(path, data_only=True, read_only=True)
    sheet = wb['ЛИСТ_1'] if 'ЛИСТ_1' in wb.sheetnames else wb.active
    all_rows = [list(r) for r in sheet.iter_rows(values_only=True)]
    return process_rows(all_rows)


def parse_xls(path):
    import xlrd
    book = xlrd.open_workbook(path, on_demand=True)
    sheet = book.sheet_by_name('ЛИСТ_1') if 'ЛИСТ_1' in book.sheet_names() else book.sheet_by_index(0)
    all_rows = []
    for r in range(sheet.nrows):
        all_rows.append([sheet.cell_value(r, c) for c in range(sheet.ncols)])
    return process_rows(all_rows)


def write_json(items, version):
    os.makedirs('assets', exist_ok=True)
    data = {'version': version, 'items': items}
    with open('assets/prices.json', 'w', encoding='utf-8') as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
    print('Записано позиций:', len(items))


def demo_items():
    return [
        {'category': 'display', 'brand': 'Apple', 'model': 'iPhone 11', 'price': 4500.0},
        {'category': 'display', 'brand': 'Apple', 'model': 'iPhone 12', 'price': 7500.0},
        {'category': 'display', 'brand': 'Apple', 'model': 'iPhone 13', 'price': 9500.0},
        {'category': 'battery', 'brand': 'Apple', 'model': 'iPhone 11', 'price': 1200.0},
        {'category': 'battery', 'brand': 'Samsung', 'model': 'Galaxy A52', 'price': 1500.0},
    ]


def main():
    version = os.environ.get('PRICE_VERSION') or datetime.utcnow().strftime('%Y%m%d%H%M%S')
    path = find_price_file()

    if not path:
        print('Excel-файл не найден, использую демо-прайс')
        write_json(demo_items(), version)
        return

    print('Парсим файл:', path)
    with open(path, 'rb') as f:
        head = f.read(8)
    print('Первые байты файла:', head)
    try:
        if path.lower().endswith('.xls'):
            items = parse_xls(path)
        else:
            items = parse_xlsx(path)
    except Exception as e:
        print('Ошибка чтения файла:', repr(e))
        items = []

    print('Найдено позиций после фильтра:', len(items))

    if not items:
        print('Подходящих позиций не найдено, оставляю демо-прайс')
        write_json(demo_items(), version)
        return

    items.sort(key=lambda x: (x['category'], x['brand'].lower(), x['model'].lower()))
    write_json(items, version)


main()
