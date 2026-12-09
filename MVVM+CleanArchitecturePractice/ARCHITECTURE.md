# アーキテクチャ設計ドキュメント

本プロジェクトは、GitHubリポジトリ検索アプリを題材に **MVVM + クリーンアーキテクチャ** を学習・実践するためのものです。UIKit（コードベースUI）と Swift Concurrency（async/await）、Combine を用いています。

## 目次

- [全体像](#全体像)
- [レイヤー構成](#レイヤー構成)
- [依存関係の方向](#依存関係の方向)
- [データフロー（検索処理）](#データフロー検索処理)
- [各コンポーネントの責務](#各コンポーネントの責務)
- [特に注目すべき設計ポイント](#特に注目すべき設計ポイント)
- [ディレクトリ構成](#ディレクトリ構成)
- [今後の改善点](#今後の改善点)

## 全体像

内側から **Entity / Domain / Presentation・Data** の4つのレイヤーと、依存関係を組み立てる **Application** で構成されています。

| レイヤー | 役割 | 主なコンポーネント |
|----------|------|--------------------|
| Entity | アプリが扱うデータの純粋な表現（何にも依存しない最も内側） | GitHubRepository |
| Domain | ビジネスロジックと、データ取得の契約（Entity にのみ依存） | SearchRepositoriesUseCase(+Protocol) / GitHubRepositoryProtocol |
| Presentation | 画面表示・ユーザー操作・表示状態の管理 | HomeView / HomeViewController / HomeViewModel |
| Data | 外部データ源（GitHub API）との通信と型変換 | GitHubAPIClient(+Protocol) / DTO / Mapper / GitHubRepositoryImpl / APIError |
| Application | 起動処理と依存関係の組み立て（Composition Root） | SceneDelegate / AppDelegate |

## レイヤー構成

![レイヤー構成と依存関係](docs/images/architecture-layers.svg)

- 破線枠のボックスが **プロトコル（抽象）**、実線枠のボックスが **具象** です。
- 濃い実線の矢印はすべて「依存」を表し、矢印の先が依存される側（＝抽象）です。**実装（準拠）もそのプロトコルへの依存の一種**なので、線種を分けていません。
- 各プロトコルには「**使う側（上）**」と「**実装する側（下）**」の両方から依存が向きます。この「依存が抽象へ集約する」構図こそが依存性逆転（DIP）です。
- 灰色の破線矢印は、`SceneDelegate` が具象を生成して注入する関係です。図では `HomeViewController` への1本だけを描いていますが、実際には Data・Domain・Presentation の具象をすべて `SceneDelegate` が生成しています。

## 依存関係の方向

クリーンアーキテクチャの核心は **「依存は常に内側へ向かう」** ことです。

```
            Application（Composition Root）
                 │ 全層の具象を生成・注入
                 ▼
Presentation ──▶ Domain ◀── Data
      │            │          │
      └─────────▶ Entity ◀────┘
                （最も内側）
```

- **Entity は何にも依存しない**（最も安定した中心）
- **Domain は Entity にだけ依存する**（UseCase が `GitHubRepository` を返す）
- **Presentation / Data は Domain と Entity に依存する**（外側）
- Data → Domain の依存は、Data が Domain の**プロトコルを実装する**ことで成立（＝依存性逆転 / DIP）
- **Application だけが全層の具象を知っている**。具象の生成をここに集めることで、Presentation が Data の具象を知らずに済む

> ポイント：`GitHubRepositoryImpl`（Data）は `GitHubRepositoryProtocol`（Domain）に準拠する。つまり「実装（外側）が抽象（内側）に従う」ため、Domain は Data の存在を知らずに済む。

## データフロー（検索処理）

検索ボタン押下から一覧更新までの流れです。層をまたぐごとに、データの型が **DTO → Entity** と変化します。

![検索処理のデータフロー](docs/images/architecture-dataflow.svg)

## 各コンポーネントの責務

### Application 層

| コンポーネント | 責務 |
|----------------|------|
| `SceneDelegate` | `makeHomeViewController()` で Data → Domain → Presentation の順に具象を生成・注入し、ルート画面に設定する（Composition Root） |
| `AppDelegate` | アプリのライフサイクル管理（テンプレートのまま） |

### Presentation 層

| コンポーネント | 責務 |
|----------------|------|
| `HomeView` | サブビュー生成とAuto Layout（レイアウトのみ） |
| `HomeViewController` | `init(viewModel:)` で ViewModel を受け取り、UIKitの配線（delegate/dataSource接続）、ViewModelの購読、UI更新を行う |
| `HomeViewModel` | 表示状態（`repositories`）の保持、UseCase呼び出し、状態更新をメインスレッドで保証 |

### Domain 層

| コンポーネント | 責務 |
|----------------|------|
| `GitHubRepositoryProtocol` | データ取得の抽象（契約）。実装はData層 |
| `SearchRepositoriesUseCase(+Protocol)` | 検索というユースケース。Repository を組み合わせるビジネスロジック |

### Entity 層

| コンポーネント | 責務 |
|----------------|------|
| `GitHubRepository` | アプリが扱うリポジトリの純粋な表現（取得手段に非依存） |

### Data 層

| コンポーネント | 責務 |
|----------------|------|
| `GitHubAPIClient(+Protocol)` | URLSessionによる通信とJSONデコード |
| `APIError` | 通信で発生しうるエラー（URL不正・ステータスコード異常） |
| `RepositorySearchResponseDTO` 他 | APIレスポンス構造に対応する型（`Decodable`） |
| `RepositoryDTO.toEntity()` | DTO → Entity への変換（Mapper） |
| `GitHubRepositoryImpl` | `GitHubRepositoryProtocol` の実装。API取得＋変換を統合 |

## 特に注目すべき設計ポイント

### 1. 依存性逆転（DIP）とプロトコル

各層の境界にプロトコルを置き、上位が下位の**具象**でなく**抽象**に依存させています。

- `HomeViewModel` → `SearchRepositoriesUseCaseProtocol`
- `SearchRepositoriesUseCase` → `GitHubRepositoryProtocol`
- `GitHubRepositoryImpl` → `GitHubAPIClientProtocol`

これにより、各コンポーネントを**テスト時にモックへ差し替え可能**になります。

### 2. Composition Root（SceneDelegate）による依存の組み立て

具象の生成は `SceneDelegate.makeHomeViewController()` の1か所に集めています。

```swift
// Data層
let apiClient = GitHubAPIClient(session: .shared)
let repository = GitHubRepositoryImpl(apiClient: apiClient)
// Domain層
let useCase = SearchRepositoriesUseCase(repository: repository)
// Presentation層
let viewModel = HomeViewModel(useCase: useCase)
return HomeViewController(viewModel: viewModel)
```

- 各クラスは依存をイニシャライザで受け取るだけで、**自分では具象を生成しません**（デフォルト引数による暗黙の生成もなし）。
- そのため `HomeViewController` は Data 層の具象を知らず、Presentation → Data の直接依存がなくなっています。
- 差し替えたいときは、この組み立て部分だけを変えれば済みます。

### 3. DTO と Entity の分離

APIの都合（`full_name` のスネークケース、ネストした `owner` オブジェクト）は **DTO** が吸収し、**Entity** には持ち込みません。API仕様が変わってもData層の修正に留まります。

### 4. Entity の純粋性と Sendable

`GitHubRepository` は不変（`let`）な値型で、`Codable` を持たず取得手段を知りません。独立した Entity 層に置き、他のどの層にも依存しません。全プロパティが `Sendable` なため、Swift 6 の並行性チェック下でも**アクター境界を安全に越えられます**。

### 5. Swift Concurrency と @MainActor

- 通信は `URLSession` の async API が**メイン以外のスレッド**で実行（`await` 中はメインを解放）
- ViewModel の `search(query:)` は `@MainActor` で、UIに直結する `repositories` の更新を**メインスレッドで保証**

### 6. Combine によるデータバインディング

`@Published var repositories` を ViewController が購読し、変更時に自動で `reloadData()`。View と状態の同期を宣言的に実現しています。

## ディレクトリ構成

```
MVVM+CleanArchitecturePractice/
├── Application/
│   ├── AppDelegate.swift
│   ├── SceneDelegate.swift
│   └── Info.plist
├── Presentation/
│   ├── HomeView.swift
│   ├── HomeViewController.swift
│   └── HomeViewModel.swift
├── Domain/
│   ├── GitHubRepositoryProtocol.swift
│   └── SearchRepositoriesUseCase.swift
├── Entity/
│   └── GitHubRepository.swift
└── Data/
    ├── APIError.swift
    ├── GitHubAPIClient.swift
    ├── GitHubRepositoryImpl.swift
    ├── RepositoryDTO+Mapping.swift
    └── RepositorySearchResponseDTO.swift
```

## 今後の改善点

| 優先度 | 内容 |
|--------|------|
| 小 | **エラー状態のUI反映**：ViewModelがエラーを`print`のみ。`@Published` なエラー状態を持たせて表示する |
| 小 | **ローディング状態**：通信中インジケータの表示 |
| 小 | **`cell.textLabel` の置き換え**：`UIListContentConfiguration` を使用 |
