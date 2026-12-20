"""Prepare an insert-only production seed from the stock workbook and its catalog."""
import argparse
import collections
import json
import re
from pathlib import Path

import openpyxl


def literal(value):
    return "'" + str(value).replace("'", "''") + "'"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", required=True)
    parser.add_argument("--commit", action="store_true")
    parser.add_argument("--menu", type=Path)
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[2]
    sheet = openpyxl.load_workbook(root / "$stocksheet.xlsx", read_only=True, data_only=True).active
    prices = {}
    for row in sheet.values:
        if isinstance(row[0], (int, float)) and row[1]:
            number = int(row[0])
            if number in prices or not isinstance(row[10], (int, float)):
                raise ValueError(f"Invalid workbook row {number}")
            prices[number] = row[10]
    source = (root / "backend/src/Magique.Api/Controllers/MagicalCatalog.cs").read_text(encoding="utf-8-sig")
    pattern = r'new\((\d+), "((?:[^"\\]|\\.)*)", "((?:[^"\\]|\\.)*)", "([^"]*)", (\d+), ([\d.]+)m, (true|false)\)'
    rows = []
    for number, name, category, unit, ml, price, service in re.findall(pattern, source):
        number = int(number)
        if number not in prices or float(price) != prices[number]:
            raise ValueError(f"Price mismatch for row {number}")
        name = json.loads('"' + name + '"')
        category = json.loads('"' + category + '"')
        rows.append((number, name, category, unit, int(ml), price, service == "true"))
    if len(rows) != len(prices) or len(rows) != len({r[0] for r in rows}):
        raise ValueError("Catalog and workbook row numbers differ")
    keys = collections.Counter(re.sub(r"[^A-Z0-9]", "", r[1].upper()) for r in rows)
    if any(n > 1 for n in keys.values()):
        raise ValueError("Catalog contains duplicate normalized names")
    values = ",\n".join(
        f"({n},{literal(name)},{literal(cat)},{literal(unit)},{ml},{price},{str(service).lower()})"
        for n, name, cat, unit, ml, price, service in rows
    )
    sql = """BEGIN;
SET LOCAL lock_timeout = '10s';
LOCK TABLE hospitality.bar_products IN SHARE ROW EXCLUSIVE MODE;
CREATE TEMP TABLE seed_catalog (n integer PRIMARY KEY, name text NOT NULL, category text NOT NULL,
  unit text NOT NULL, ml integer NOT NULL, price numeric NOT NULL, service boolean NOT NULL) ON COMMIT DROP;
INSERT INTO seed_catalog VALUES
""" + values + """;
DO $guard$
BEGIN
  IF (SELECT count(*) FROM org.business_units WHERE "Code"='MQ-MAGICA' AND "Name"='Magical Lounge' AND "IsActive") <> 1
    THEN RAISE EXCEPTION 'Target venue not uniquely identified'; END IF;
  IF (SELECT count(*) FROM hospitality.bar_stations s JOIN org.business_units b ON b."Id"=s."BusinessUnitId"
      WHERE b."Code"='MQ-MAGICA' AND s."Code" IN ('MAIN-BAR','SPIRITS-BAR','STN-479045') AND s."IsActive" AND s."TracksStock") <> 3
    THEN RAISE EXCEPTION 'Required venue counters missing'; END IF;
  IF EXISTS (SELECT 1 FROM hospitality.bar_products p JOIN org.business_units b ON b."Id"=p."BusinessUnitId"
      JOIN seed_catalog c ON p."Code"='MGL-'||lpad(c.n::text,4,'0')
      WHERE b."Code"='MQ-MAGICA' AND regexp_replace(upper(p."Name"),'[^A-Z0-9]','','g') <>
        regexp_replace(upper(c.name),'[^A-Z0-9]','','g'))
    THEN RAISE EXCEPTION 'Existing catalog code has a different name'; END IF;
END $guard$;
CREATE TEMP TABLE inserted_seed (id uuid, station uuid, business uuid, service boolean, active boolean) ON COMMIT DROP;
WITH venue AS (SELECT * FROM org.business_units WHERE "Code"='MQ-MAGICA' AND "IsActive"),
prepared AS (
  SELECT c.*, b."Id" AS business, b."Name" AS business_name, b."OfficeLocation" AS office,
    s."Id" AS station, s."LocationId" AS location
  FROM seed_catalog c CROSS JOIN venue b
  JOIN hospitality.bar_stations s ON s."BusinessUnitId"=b."Id" AND s."IsActive" AND s."TracksStock"
    AND s."Code"=CASE
      WHEN c.category IN ('BEERS LOCAL','BEERS IMPORTED','SOFT DRINKS','CIGARRETES') OR
           (c.category='JUICE ZONE' AND NOT c.service) THEN 'MAIN-BAR'
      WHEN c.service AND c.n<>46 AND c.category<>'SHOTS' THEN 'STN-479045'
      ELSE 'SPIRITS-BAR' END
  WHERE NOT EXISTS (
    SELECT 1 FROM hospitality.bar_products p WHERE p."BusinessUnitId"=b."Id" AND
      (upper(p."Code")='MGL-'||lpad(c.n::text,4,'0') OR
       regexp_replace(upper(p."Name"),'[^A-Z0-9]','','g')=regexp_replace(upper(c.name),'[^A-Z0-9]','','g')))
),
added AS (
  INSERT INTO hospitality.bar_products
   ("Id","BusinessUnitId","BusinessUnitName","OfficeLocation","LocationId","DefaultStationId",
    "Code","Name","Category","UnitType","VolumeMl","PriceTzs","CostPriceTzs",
    "MainStoreUnits","FrontBarUnits","FrontBarOpenMl","MinReorderPoint","IsActive","IsDeleted",
    "CreatedAt","UpdatedAt","AllowTotSale","AllowWholeBottleSale","RequiresEmptyBottleReturn",
    "PourToleranceTots","TotSellingPriceTzs","TotsPerBottle","UnitsPerCrate","TrackingMode","IsPopularQuickPick")
  SELECT gen_random_uuid(),business,business_name,office,location,station,
    'MGL-'||lpad(n::text,4,'0'),name,category,unit,ml,price,0,0,0,0,0,price>0,false,
    now() AT TIME ZONE 'UTC',now() AT TIME ZONE 'UTC',false,NOT service,false,
    2,0,0,1,CASE WHEN service THEN 'PortionOrService' ELSE 'CrateAndUnit' END,false
  FROM prepared
  RETURNING "Id","DefaultStationId","BusinessUnitId","TrackingMode","IsActive"
)
INSERT INTO inserted_seed SELECT "Id","DefaultStationId","BusinessUnitId","TrackingMode"='PortionOrService',"IsActive" FROM added;
INSERT INTO hospitality.station_stock_balances
  ("Id","BusinessUnitId","BarStationId","BarProductId","SealedUnits","OpenFraction","EmptyBottlesOnHand","MinReorderPoint","UpdatedAt")
SELECT gen_random_uuid(),business,station,id,0,0,0,0,now() AT TIME ZONE 'UTC'
FROM inserted_seed WHERE NOT service;
SELECT count(*) AS inserted, count(*) FILTER (WHERE NOT active) AS inactive_missing_price FROM inserted_seed;
SELECT count(*) AS catalog_rows FROM seed_catalog;
""" + ("COMMIT;\n" if args.commit else "ROLLBACK;\n")
    if args.menu:
        menu = openpyxl.load_workbook(args.menu, read_only=True, data_only=True)["Menu"]
        rows = []
        seen = set()
        for number, category, name, price in list(menu.values)[1:]:
            key = (category, re.sub(r"[^A-Z0-9]", "", name.upper()))
            if key in seen:
                continue
            seen.add(key)
            service = category != "Vinywaji"
            rows.append((int(number), name, category, "PLATE" if service else "Unit", 0, price, service))
        values = ",\n".join(
            f"({n},{literal(name)},{literal(cat)},{literal(unit)},{ml},{price},{str(service).lower()})"
            for n, name, cat, unit, ml, price, service in rows
        )
        sql = re.sub(r"(?<=INSERT INTO seed_catalog VALUES\n).*?(?=;\nDO)", lambda _: values, sql, flags=re.S)
        sql = sql.replace("MGL-", "MENU-")
        sql = sql.replace(
            """regexp_replace(upper(p."Name"),'[^A-Z0-9]','','g')=regexp_replace(upper(c.name),'[^A-Z0-9]','','g')""",
            """(regexp_replace(upper(p."Name"),'[^A-Z0-9]','','g')=regexp_replace(upper(c.name),'[^A-Z0-9]','','g')
                AND (p."Category"=c.category OR (SELECT count(*) FROM seed_catalog variant WHERE variant.name=c.name)=1))"""
        )
        start = sql.index('  IF (SELECT count(*) FROM hospitality.bar_stations')
        end = sql.index('  IF EXISTS', start)
        sql = sql[:start] + """  IF (SELECT count(*) FROM hospitality.bar_stations s JOIN org.business_units b ON b."Id"=s."BusinessUnitId"
          WHERE b."Code"='MQ-MAGICA' AND s."IsActive" AND s."StationType"='Kitchen') <> 1
      THEN RAISE EXCEPTION 'Kitchen station not uniquely identified'; END IF;
""" + sql[end:]
        start = sql.index(' AND s."TracksStock"\n    AND s."Code"=CASE')
        end = sql.index('  WHERE NOT EXISTS', start)
        sql = sql[:start] + """
    AND ((c.service AND s."StationType"='Kitchen') OR (NOT c.service AND s."Code"='MAIN-BAR'))
""" + sql[end:]
    Path(args.output).write_text(sql, encoding="utf-8")
    print(f"Prepared {len(rows)} rows ({'commit' if args.commit else 'dry run'})")


if __name__ == "__main__":
    main()
