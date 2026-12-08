//
//  GitHubAPIClient.swift
//  MVVM+CleanArchitecturePractice
//
//  Created by 川島真之 on 2026/07/24.
//

import Foundation

protocol GitHubAPIClientProtocol {
  func searchRepositories(query: String) async throws -> RepositorySearchResponseDTO
}

final class GitHubAPIClient: GitHubAPIClientProtocol {

  private let session: URLSession

  init(session: URLSession) {
    self.session = session
  }

  func searchRepositories(query: String) async throws -> RepositorySearchResponseDTO {

    // URL の組み立て
    var components = URLComponents(string: "https://api.github.com/search/repositories")
    components?.queryItems = [URLQueryItem(name: "q", value: query)]
    guard let url = components?.url else {
      throw APIError.invalidURL
    }

    // リクエスト実行
    let (data, response) = try await session.data(from: url)

    // ステータスコードの確認
    guard let httpResponse = response as? HTTPURLResponse,
          (200..<300).contains(httpResponse.statusCode) else {
      throw APIError.invalidResponse
    }

    // デコード
    return try JSONDecoder().decode(RepositorySearchResponseDTO.self, from: data)
  }
}
