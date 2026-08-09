//
//  GithubAPIClientTests.swift
//  MVVM+CleanArchitecturePracticeTests
//
//  Created by 川島真之 on 2026/08/04.
//

import XCTest
@testable import MVVM_CleanArchitecturePractice

@MainActor
final class GithubAPIClientTests: XCTestCase {


  // MARK: - LifeCycle

  override func setUpWithError() throws {
    // Put setup code here. This method is called before the invocation of each test method in the class.
  }

  override func tearDownWithError() throws {
    // Put teardown code here. This method is called after the invocation of each test method in the class.
  }

  override func tearDown() {
    // 各テスト後にモック内容をリセットする
    MockURLProtocol.requestHandler = nil
    super.tearDown()
  }

  // MARK: - HelperMethod

  // モックを登録するためのメソッド
  private func makeSession() -> URLSession {
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [MockURLProtocol.self]
    return URLSession(configuration: config)
  }


  // MARK: - TestCase
  func test_searchRepositories_成功時にDTOに変換される() async throws {

    let fullName = "apple/swift"
    let owner = "apple"
    let url = "https://github.com/apple/swift"

    let json = """
    {
      "items": [
        {
          "full_name": "\(fullName)",
          "owner": { "login": "\(owner)" },
          "html_url": "\(url)"
        }
      ]
    }
    """.data(using: .utf8)!

    MockURLProtocol.requestHandler = { request in
      let response = HTTPURLResponse(
        url: request.url!,
        statusCode: 200,
        httpVersion: nil,
        headerFields: nil
      )!
      return (response, json)
    }

    let client = GitHubAPIClient(session: makeSession())
    let result = try await client.searchRepositories(query: "swift")

    // 各アサーションで比較する実際の値を確認する
    print("items.count           => actual: \(result.items.count) / expected: 1")
    print("first.fullName        => actual: \(String(describing: result.items.first?.fullName)) / expected: \(fullName)")
    print("first.owner.login     => actual: \(String(describing: result.items.first?.owner.login)) / expected: \(owner)")
    print("first.htmlURL         => actual: \(String(describing: result.items.first?.htmlURL.absoluteString)) / expected: \(url)")

    XCTAssertEqual(result.items.count, 1)
    XCTAssertEqual(result.items.first?.fullName, fullName)
    XCTAssertEqual(result.items.first?.owner.login, owner)
    XCTAssertEqual(result.items.first?.htmlURL.absoluteString, url)
  }

  func test_searchRepositories_200番台以外が返された時にinvalidResponseが投げられる() async {

    let json = Data()

    MockURLProtocol.requestHandler = { request in
      let response = HTTPURLResponse(
        url: request.url!,
        statusCode: 300,
        httpVersion: nil,
        headerFields: nil
      )!
      return (response, json)
    }

    let client = GitHubAPIClient(session: makeSession())

    do {
      let _ = try await client.searchRepositories(query: "swift")
      XCTFail("エラーが発生するはず")
    } catch  let error as APIError {
      print("APIError発生!!!!!!!!!!!!!!")
      XCTAssertEqual(error, APIError.invalidResponse)
    } catch {
      XCTFail("APIError以外のエラーが発生")
    }
  }


  // MARK: - Mock

  final class MockURLProtocol: URLProtocol {

    static var requestHandler: ((URLRequest) throws -> (HTTPURLResponse, Data))?

    override class func canInit(with request: URLRequest) -> Bool {
      true
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest {
      request
    }

    // APIサーバーになりきり、クライアントにスタブを返すためのメソッド
    override  func startLoading() {

      guard let handler = MockURLProtocol.requestHandler else {
        fatalError("MockURLProtocol.requestHandler を設定してください")
      }

      do {
        let (response, data) = try handler(request)

        // ここからスタブの各要素をクライアントに報告していく
        // ヘッダーを報告
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        // ボディを報告
        client?.urlProtocol(self, didLoad: data)
        // 完了したことを報告
        client?.urlProtocolDidFinishLoading(self)
      } catch {
        client?.urlProtocol(self, didFailWithError: error)
      }
    }

    override func stopLoading() {}
  }
}
