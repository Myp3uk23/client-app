for row in rows:
        name_val = None
        if name_col - 1 < len(row):
            name_val = row[name_col - 1].value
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
    print(f'Записано позиций: {len(items)}')

def main():
    version = os.environ.get('PRICE_VERSION') or datetime.utcnow().strftime('%Y%m%d%H%M%S')
    path = find_price_file()
    if not path:
        print('Excel-файл не найден. Использую существующий/демо прайс.')
        if not os.path.exists('assets/prices.json'):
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
        print('В Excel не найдено подходящих позиций — оставляю старый прайс.')
        return
    items.sort(key=lambda x: (x['category'], x['brand'].lower(), x['model'].lower()))
    write_json(items, version)

if name == 'main':
    main()
