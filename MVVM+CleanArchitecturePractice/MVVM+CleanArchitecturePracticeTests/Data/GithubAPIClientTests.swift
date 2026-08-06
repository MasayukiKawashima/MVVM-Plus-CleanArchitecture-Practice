//
//  GithubAPIClientTests.swift
//  MVVM+CleanArchitecturePracticeTests
//
//  Created by 川島真之 on 2026/08/04.
//

import XCTest
@testable import MVVM_CleanArchitecturePractice

final class GithubAPIClientTests: XCTestCase {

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

  func test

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

    override func stopLoading() {}
  }
}
