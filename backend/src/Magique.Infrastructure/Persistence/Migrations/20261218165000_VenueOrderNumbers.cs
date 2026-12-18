using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;
namespace Magique.Infrastructure.Persistence.Migrations;

[DbContext(typeof(MagiqueDbContext))]
[Migration("20261218165000_VenueOrderNumbers")]
public sealed class VenueOrderNumbers : Migration
{
    protected override void Up(MigrationBuilder migrationBuilder) => migrationBuilder.Sql("""
        ALTER TABLE hospitality.bar_orders ADD COLUMN "ReceiptNumber" text;
        CREATE TABLE hospitality.order_counters (
          venue uuid PRIMARY KEY, trading_day date NOT NULL, last_number bigint NOT NULL DEFAULT 0
        );
        CREATE FUNCTION hospitality.allocate_order_number(v uuid) RETURNS text LANGUAGE plpgsql AS $$
        DECLARE d date; n bigint;
        BEGIN
          INSERT INTO hospitality.order_counters AS c(venue,trading_day,last_number)
          VALUES(v,(clock_timestamp() AT TIME ZONE 'Africa/Dar_es_Salaam')::date,1)
          ON CONFLICT(venue) DO UPDATE SET last_number=c.last_number+1
          RETURNING trading_day,last_number INTO d,n;
          RETURN 'MG-'||to_char(d,'DDMMYY')||'-'||lpad(n::text,greatest(3,length(n::text)),'0');
        END $$;

        CREATE FUNCTION hospitality.assign_order_number() RETURNS trigger LANGUAGE plpgsql AS $$
        BEGIN
          NEW."ReceiptNumber" := hospitality.allocate_order_number(NEW."BusinessUnitId");
          RETURN NEW;
        END $$;
        CREATE TRIGGER assign_order_number BEFORE INSERT ON hospitality.bar_orders
        FOR EACH ROW EXECUTE FUNCTION hospitality.assign_order_number();

        DO $$
        DECLARE r record;
        BEGIN
          FOR r IN SELECT "Id","BusinessUnitId" FROM hospitality.bar_orders
                   WHERE "Status"='Open' AND "PaymentStatus"<>'Paid' ORDER BY "CreatedAt","Id"
          LOOP
            UPDATE hospitality.bar_orders SET "ReceiptNumber"=hospitality.allocate_order_number(r."BusinessUnitId")
            WHERE "Id"=r."Id";
          END LOOP;
        END $$;
        CREATE UNIQUE INDEX ux_bar_receipt ON hospitality.bar_orders ("BusinessUnitId","ReceiptNumber")
          WHERE "ReceiptNumber" IS NOT NULL;

        CREATE FUNCTION hospitality.close_numbering_day() RETURNS trigger LANGUAGE plpgsql AS $$
        DECLARE today date := (clock_timestamp() AT TIME ZONE 'Africa/Dar_es_Salaam')::date;
        BEGIN
          IF (NEW."ReportDateUtc" AT TIME ZONE 'UTC')::date = (clock_timestamp() AT TIME ZONE 'UTC')::date THEN
            UPDATE hospitality.order_counters
            SET trading_day=greatest(today,trading_day+1),last_number=0
            WHERE venue=NEW."BusinessUnitId" AND last_number>0;
          END IF;
          RETURN NEW;
        END $$;
        CREATE TRIGGER close_numbering_day AFTER INSERT ON hospitality.bar_daily_report_signoffs
        FOR EACH ROW EXECUTE FUNCTION hospitality.close_numbering_day();
        """);
    protected override void Down(MigrationBuilder migrationBuilder) => migrationBuilder.Sql("""
        DROP TRIGGER close_numbering_day ON hospitality.bar_daily_report_signoffs;
        DROP FUNCTION hospitality.close_numbering_day();
        DROP TRIGGER assign_order_number ON hospitality.bar_orders;
        DROP FUNCTION hospitality.assign_order_number();
        DROP FUNCTION hospitality.allocate_order_number(uuid);
        DROP TABLE hospitality.order_counters;
        ALTER TABLE hospitality.bar_orders DROP COLUMN "ReceiptNumber";
        """);
}
