const fs = require('fs');

const API_KEY = process.env.MEMS_API_KEY;
const BASE_URL = 'https://b2b-mems.ru/api/v1/client-api';
const OUT_FILE = 'assets/mems_prices.json';

console.log('=== MEMS SYNC ===');

function writeEmpty(reason) {
  fs.mkdirSync('assets', { recursive: true });
  fs.writeFileSync(
    OUT_FILE,
    JSON.stringify({ version: String(Date.now()), synced_at: new Date().toISOString(), items: [] }, null, 2),
  );
  console.log('MEMS: empty file written (' + reason + ')');
}

if (!API_KEY) {
  console.log('MEMS_API_KEY не задан в секретах — пропускаем синхронизацию');
  writeEmpty('no api key');
  process.exit(0);
}

async function fetchPage(cursor) {
  const params = new URLSearchParams({ limit: '200' });
  if (cursor) params.set('cursor', cursor);
  const url = `${BASE_URL}/changes?${params}`;

  const res = await fetch(url, {
    headers: { 'Authorization': `Bearer ${API_KEY}` },
  });

  if (res.status === 429) {
    const retry = parseInt(res.headers.get('retry-after') || '60', 10);
    console.log(`MEMS 429: ждём ${retry} сек...`);
    await new Promise((r) => setTimeout(r, retry * 1000));
    return fetchPage(cursor);
  }

  if (!res.ok) {
    const text = await res.text();
    throw new Error(`HTTP ${res.status}: ${text.slice(0, 300)}`);
  }

  return res.json();
}

function detectCategory(name) {
  const low = name.toLowerCase();
  if (low.includes('дисплей') || low.includes('экран') || low.includes('модуль')) return 'display';
  if (low.includes('акб') || low.includes('аккумулятор')) return 'battery';
  return null;
}

function detectBrand(name) {
  if (/honor/i.test(name)) return 'Honor';
  if (/huawei/i.test(name)) return 'Huawei';
  if (/iphone|apple/i.test(name)) return 'Apple';
  if (/samsung|galaxy/i.test(name)) return 'Samsung';
  if (/xiaomi|redmi|poco/i.test(name)) return 'Xiaomi';
  if (/realme/i.test(name)) return 'Realme';
  if (/oppo/i.test(name)) return 'OPPO';
  if (/vivo/i.test(name)) return 'Vivo';
  if (/tecno/i.test(name)) return 'Tecno';
  if (/infinix/i.test(name)) return 'Infinix';
  if (/nokia/i.test(name)) return 'Nokia';
  if (/motorola/i.test(name)) return 'Motorola';
  if (/sony/i.test(name)) return 'Sony';
  if (/meizu/i.test(name)) return 'Meizu';
  if (/zte/i.test(name)) return 'ZTE';
  if (/oneplus/i.test(name)) return 'OnePlus';
  return 'Другие';
}

function isOriginal(name) {
  return /ориг|original|100%\s*(orig|or|ориг)|\bservice\b|сервис/i.test(name) && !/неориг/i.test(name);
}

function parsePrice(priceObj) {
  if (!priceObj || priceObj.amount == null) return null;
  const v = parseFloat(String(priceObj.amount).replace(',', '.'));
  return isNaN(v) ? null : v;
}

async function main() {
  let cursor = null;
  let allItems = [];
  let deletedSet = new Set();
  let page = 0;

  try {
    while (true) {
      page++;
      const data = await fetchPage(cursor);
      if (data.items) allItems.push(...data.items);
      if (data.deleted_ids) data.deleted_ids.forEach((id) => deletedSet.add(id));
      if (!data.has_more) break;
      cursor = data.next_cursor;
      await new Promise((r) => setTimeout(r, 1000));
    }
  } catch (err) {
    console.error('MEMS sync error:', err.message);
    writeEmpty('api error: ' + err.message.slice(0, 80));
    process.exit(0);
  }

  allItems = allItems.filter((it) => !deletedSet.has(it.id));
  console.log(`Всего товаров MEMS: ${allItems.length}`);

  const originals = [];
  for (const it of allItems) {
    const name = it.name || '';
    if (!isOriginal(name)) continue;

    const category = detectCategory(name);
    if (!category) continue;

    const price = parsePrice(it.price);
    if (price == null || price <= 0) continue;

    const brand = detectBrand(name);

    let warehouse = '';
    let available = '';
    if (it.stocks && it.stocks.length > 0) {
      const stock = it.stocks.find((s) => s.status === 'in_stock') || it.stocks[0];
      warehouse = stock.warehouse_name || '';
      available = stock.label || String(stock.available || 0);
    }

    originals.push({
      category,
      brand,
      name,
      sku: it.sku || '',
      price,
      warehouse,
      available,
    });
  }

  console.log(`Оригиналов (дисплеи+АКБ): ${originals.length}`);

  fs.mkdirSync('assets', { recursive: true });
  fs.writeFileSync(
    OUT_FILE,
    JSON.stringify({
      version: String(Date.now()),
      synced_at: new Date().toISOString(),
      items: originals,
    }, null, 2),
  );
  console.log('SAVED TO ' + OUT_FILE);
}

main().catch((err) => {
  console.error('MEMS fatal:', err.message);
  writeEmpty('fatal: ' + err.message.slice(0, 80));
  process.exit(0);
});
