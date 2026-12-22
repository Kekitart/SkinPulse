import XCTest
@testable import SkinPulse

final class ProviderDecodingTests: XCTestCase {
    func testProviderDisplayNameUsesPricempireSpelling() {
        XCTAssertEqual(ProviderKind.priceEmpire.displayName, "Pricempire")
    }

    func testPriceEmpireSummaryUsesMinorUnitsAndNumericStrings() throws {
        let data = Data("""
        [{
          "name": "Main Inventory",
          "slug": "main-inventory",
          "currency": "USD",
          "value": "1245080",
          "change24h": 41152,
          "change24h_percentage": "3.42",
          "items_count": 12
        }]
        """.utf8)
        let values = try ProviderDecoding.decoder.decode([PriceEmpirePortfolioSummary].self, from: data)
        XCTAssertEqual(values.count, 1)
        XCTAssertEqual(values[0].value?.value, 1_245_080)
        XCTAssertEqual(values[0].change24h?.value, 41_152)
        XCTAssertEqual(values[0].change24h_percentage?.value, 3.42)
    }

    func testPriceEmpireDetailDecodesCurrentHoldings() throws {
        let data = Data("""
        {"items":[{
          "market_hash_name":"AK-47 | Redline (Field-Tested)",
          "currentPrice":2500,
          "stats":{"holdings":2,"currentValue":5000}
        }]}
        """.utf8)
        let detail = try ProviderDecoding.decoder.decode(PriceEmpirePortfolioDetail.self, from: data)
        XCTAssertEqual(detail.items[0].stats?.holdings, 2)
        XCTAssertEqual(detail.items[0].currentPrice?.value, 2_500)
    }

    func testCSFolderHistoryPreservesDayAndUSDCents() throws {
        let data = Data("""
        {
          "data":[{"day":"2027-01-01","value_cents":1245080,"cost_cents":1000000,"price_source":"steam","currency":"USD","minor_units":2}],
          "meta":{"request_id":"r1","generated_at":"2027-01-01T01:00:00Z"}
        }
        """.utf8)
        let response = try ProviderDecoding.decoder.decode(CSFolderEnvelope<[CSFolderHistoryPoint]>.self, from: data)
        XCTAssertEqual(response.data[0].value_cents, 1_245_080)
        XCTAssertEqual(response.data[0].price_source, "steam")
        XCTAssertNil(response.meta.next_page)
    }

    func testCSFolderHoldingAndFractionalTimestamp() throws {
        let data = Data("""
        {
          "data":[{"holding_id":"h1","item_id":42,"market_hash_name":"Item","quantity":1,"unit_cost_cents":null,"cost_estimated":false,"cost_source":null,"acquired_at":"2027-01-01T01:00:00.123Z","source":"import","currency":"USD","minor_units":2}],
          "meta":{"request_id":"r1","generated_at":"2027-01-01T01:00:00Z","next_page":null}
        }
        """.utf8)
        let response = try ProviderDecoding.decoder.decode(CSFolderEnvelope<[CSFolderHolding]>.self, from: data)
        XCTAssertEqual(response.data[0].item_id, 42)
        XCTAssertEqual(response.data[0].quantity, 1)
    }
}
