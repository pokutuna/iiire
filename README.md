<img src="Resources/AppIcon.svg" width="96" alt="iiire">

# iiire

/iːiɾe/ - 言い入れ

ホットキーを押して話すと、書き起こした文章をカーソル位置に入力する macOS 用のメニューバーアプリです。

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/hud-recording-dark.png">
  <img src="docs/images/hud-recording-light.png" width="266" alt="録音中のオーバーレイ">
</picture>

- 音声は [speech.cpp](https://github.com/nyosegawa/speech.cpp) を使って Mac の中で書き起こし、外部には送りません。
- 固有名詞や用語を登録すると、登録した表記で書き起こされやすくなります。
- 「えーと」などのフィラーや言い直しを除いて書き起こせます。
- ペーストに使うキーをアプリごとに変えられます。

語彙の登録とフィラーの除去に対応しているかは、[認識モデル](#認識モデル)によって異なります。

## インストール

### 必要な環境

- macOS 14 以降 (Apple silicon)
- Command Line Tools (または Xcode): `xcode-select --install`
- CMake (speech.cpp のビルドに使います): `brew install cmake`

### 1. ビルドしてインストール

配布バイナリはないため、ソースからビルドして `/Applications/iiire.app` に配置します。
アプリには、`make signing-identity` で各自の Mac に作る自己署名証明書で署名します。

```sh
git clone --recurse-submodules https://github.com/pokutuna/iiire.git
cd iiire
make signing-identity   # 初回のみ: 再ビルド時に権限が外れないよう自己署名証明書を作成
make install            # /Applications にインストールして起動 (管理者でなければ INSTALL_DIR=~/Applications を付ける)
```

### 2. マイクとアクセシビリティを許可する (初回のみ)

起動するとメニューバーにアイコンが表示されます。アイコンから「設定…」を開き、「一般」タブの下部にある 2 つの権限を許可してください。

- マイク: 音声の録音に必要です
- アクセシビリティ: カーソル位置へのテキスト入力や、修飾キー単独のホットキー検知に必要です

初回起動時に、音声認識モデル (約 0.68 GB) を Hugging Face からダウンロードします。保存先は speech.cpp のキャッシュディレクトリ `~/Library/Caches/speech.cpp` です。

### 更新するとき

```sh
git pull --recurse-submodules
make install
```

### アンインストール

```sh
rm -rf /Applications/iiire.app
tccutil reset All io.github.pokutuna.iiire   # 権限
defaults delete io.github.pokutuna.iiire     # 設定
```

認識モデルは `~/Library/Caches/speech.cpp`、署名用の証明書はキーチェーンの「iiire Local Signing」に残ります。

## 使い方

テキストを入力したい場所にカーソルを置き、ホットキー (初期設定は右 ⌥) を押して話します。

| 操作 | 動作 |
|---|---|
| ホットキーを短く押す | 録音を開始。もう一度押すと録音を終了して文字を入力 |
| ホットキーを長押しする | 押している間だけ録音し、離すと文字を入力 |
| Esc を押す | 録音または書き起こしをキャンセル |

録音中は、画面にオーバーレイが表示され、波形、経過時間、使用中のマイクを確認できます。書き起こしの状況やエラーも同じ場所に表示されます。オーバーレイの位置は、録音中にドラッグするか、「設定…」>「一般」の「録音オーバーレイ」で変えられます。

直近 10 件の書き起こしは、メニューバーアイコンのメニューに履歴として表示されます。クリックするとクリップボードにコピーできます。履歴はアプリを終了すると消えます。

カーソルが意図しない場所にあって入力先を間違えたときは、「最後の結果を貼り付け」のショートカットで、直近の書き起こしを今のカーソル位置に貼り付けられます。初期設定では未設定なので、「設定…」>「一般」で登録してください。出力方法が「クリップボードにコピーするだけ」のときも、このショートカットでは貼り付けます。

## 設定

メニューバーアイコンの「設定…」(`⌘,`) から変更できます。変更はすぐに保存され、次の録音から使われます。

### ホットキーとマイク

「一般」タブでは、ホットキー、最後の結果を貼り付けるショートカット、マイク、オーバーレイの位置、効果音を設定します。ホットキーには、右 ⌥、右 ⌘、Fn などの修飾キー 1 つか、`⌥Space` のようなキーの組み合わせを登録できます。「最後の結果を貼り付け」に登録できるのは、キーの組み合わせだけです。

<img src="docs/images/settings.png" width="500" alt="「一般」タブ">

### 認識モデル

「認識」タブでモデルを選びます。選んだモデルが手元になければ、Hugging Face から自動でダウンロードします。日本語で使う場合は、次の表で誤り率が最も低く、語彙の登録とフィラーの除去の両方に対応している Haas ja v1.5 (既定) をおすすめします。

<img src="docs/images/settings-recognition.png" width="500" alt="「認識」タブ">

| モデル | 言語 | サイズ | 日本語の誤り率 | 特徴 |
|---|---|---|---|---|
| [Haas ja v1.5](https://huggingface.co/sakasegawa/Haas-ja-v1.5-GGUF) (既定) | 日本語 | 0.68 GB | 5.19% | 語彙の登録、フィラーの除去 |
| [Haas ja v1.0](https://huggingface.co/sakasegawa/Haas-ja-v1.0-GGUF) | 日本語 | 0.66 GB | 6.13% | 語彙の登録 |
| [Kanaria v1.0](https://huggingface.co/sakasegawa/kanaria-GGUF) | 日本語 | 0.28 GB | 6.28% | 最も小さいモデル |
| [Haas ja v1.0 dialogue](https://huggingface.co/sakasegawa/Haas-ja-v1.0-dialogue-GGUF) | 日本語 | 0.66 GB | 6.71% | 語彙の登録。DeNA が相づちや短い返事向けに調整したモデル |
| [Parakeet TDT-CTC ja](https://huggingface.co/sakasegawa/parakeet-tdt_ctc-0.6b-ja-GGUF) | 日本語 | 0.66 GB | 7.23% | 短い発話向け |
| [ReazonSpeech v2](https://huggingface.co/sakasegawa/reazonspeech-nemo-v2-GGUF) | 日本語 | 0.66 GB | 9.85% | |
| [Cohere Transcribe 2.0](https://huggingface.co/sakasegawa/cohere-transcribe-2.0-GGUF) | 多言語 | 2.29 GB | 5.73% | フィラーの除去 |
| [Cohere Transcribe 2.0](https://huggingface.co/sakasegawa/cohere-transcribe-2.0-GGUF) Q4 | 多言語 | 1.22 GB | 5.77% | フィラーの除去。Cohere Transcribe 2.0 の軽量版 |
| [Qwen3-ASR 1.7B](https://huggingface.co/sakasegawa/Qwen3-ASR-1.7B-GGUF) | 多言語 | 2.18 GB | 7.51% | ヒントの指定 |
| [Cohere Transcribe 2.0 nano](https://huggingface.co/sakasegawa/cohere-transcribe-2.0-nano-GGUF) | 多言語 | 0.49 GB | 8.02% | フィラーの除去 |
| [Qwen3-ASR 0.6B](https://huggingface.co/sakasegawa/Qwen3-ASR-0.6B-GGUF) | 多言語 | 0.84 GB | 9.69% | ヒントの指定 |

誤り率は、speech.cpp v0.20.0 の[ドキュメント](https://github.com/nyosegawa/speech.cpp/tree/v0.20.0/docs/models)にある [asr-ja-bench](https://huggingface.co/datasets/third-intelligence/asr-ja-bench) での文字誤り率 (CER) です。値が小さいほど正確です。

多言語のモデルでは、「言語」で自動、日本語、英語のいずれかを選べます。Cohere Transcribe は、4 秒より短い音声では言語を指定したほうが正確に書き起こせます。

#### 語彙とヒント

Haas では、固有名詞や用語を「語彙」に 1 行に 1 つずつ登録します。`=` の左に入力したい表記、右に読みを書きます。読みが複数あるときは `,` で区切ります。表記の大文字と小文字だけをそろえたい語のように、読みがなくても認識される語は、表記だけを書きます。

```
PR=ぷるりく,ぴーあーる
AIモデル
```

この例では、「さっき出したプルリクを見てください。」と書き起こされていた音声が、「さっき出したPRを見てください。」になります。登録した語に引きずられて前後の文が変わることもあるため、必要な語だけを登録してください。

Qwen3-ASR では、同じ欄が「ヒント」になり、固有名詞や用語を自由な形式で書けます。欄の内容は、モデルを切り替えても引き継がれます。

#### 書き起こしモード

Haas ja v1.5 と Cohere Transcribe 2.0 では、書き起こしモードを選べます。選んだモードはモデルごとに保存されます。次の表は Haas ja v1.5 の例です。

| モード | 「えーと、明日の東京は晴れるでしょう。」と話したときの結果 |
|---|---|
| `verbatim` (既定) | えーと、明日の東京は晴れるでしょう。 |
| `intended` | 明日の東京は晴れるでしょう。 |

`intended` は、フィラーや言い直しを除くために文を書き換えます。話したとおりの記録が必要なときは `verbatim` を使ってください。

Cohere Transcribe 2.0 のモードは `verbatim` (既定) と `clean` です。`clean` は、フィラーと言葉の繰り返しを除きます。

### 出力方法

「出力」タブの「書き起こした文字列」で、書き起こした文章の渡し方を選びます。

| 選択肢 | 動作 |
|---|---|
| カーソル位置に入力 (既定) | クリップボードを使ってペーストし、元のクリップボードの内容に戻す |
| カーソル位置に入力し、クリップボードにも残す | ペーストしたあと、書き起こした文章をクリップボードに残す |
| クリップボードにコピーするだけ | ペーストせず、クリップボードにコピーする |

`⌘V` 以外のキーでペーストするアプリには、「アプリ」タブで個別のルールを追加できます。次の例では、VS Code にだけ `⌃Y` を送ります。

<img src="docs/images/settings-apps.png" width="500" alt="「アプリ」タブで VS Code に ⌃Y を送るルール">

## トラブルシューティング

- **文字が入力されない**: 「設定…」>「一般」でアクセシビリティが「許可済み」になっているか確認してください。
- **Dvorak 等のカスタム配列で `⌘V` が効かない**: 「設定…」>「出力」の「ペーストの送り方」を「AppleScript (System Events) で ⌘V」または「キーを指定」に変更してください。
- **前のクリップボードの内容が貼られてしまう**: 「設定…」>「出力」の「ペーストのタイミング」で「クリップボードを戻すまで」の時間を少し長くしてください。
- **ログの確認**: エラーの詳細は `~/Library/Logs/iiire.log` に記録されます (通常のリリースビルドでは書き起こしたテキスト自体は記録されません)。

## 開発

| コマンド | 動作 |
|---|---|
| `make app` | `build/iiire.app` をビルドする |
| `make run` | アプリをビルドして起動する |
| `make test` | テストを実行する (XCTest を使うため Xcode が必要) |
| `make update-speech` | `speech.cpp` を新しいバージョンに更新する |
| `make clean` | アプリと Swift のビルド結果を削除する |
| `make distclean` | `speech.cpp` を含むすべてのビルド結果を削除する |

- UI の文字列はソースコードに英語で記述し、日本語訳を `Resources/ja.lproj/Localizable.strings` に配置しています。
- アプリアイコンはビルド時に `Resources/AppIcon.svg` から生成し、メニューバーアイコンは同じ図形を `Sources/iiire/MenuBarGlyph.swift` で描画しています。
- デバッグビルド (`swift build`) では、動作確認のため書き起こしたテキストもログに記録されます。

### 動作確認用の CLI オプション

```sh
APP=build/iiire.app/Contents/MacOS/iiire
$APP --transcribe /tmp/sample.wav [MODEL]   # 音声ファイルを書き起こす
$APP --snapshot-settings /tmp/shots         # 設定画面の各タブを PNG に書き出す
$APP --snapshot-hud /tmp/shots              # オーバーレイの各状態を PNG に書き出す
```

### speech.cpp の更新

`speech.cpp` は `vendor/speech.cpp` に Git submodule として配置し、ビルドした `speech` バイナリをアプリに同梱しています。
次のコマンドで submodule を最新のタグ (`REF` を指定するとそのタグやコミット) に更新してステージします。続けてコミットしてください。

```sh
make update-speech              # 最新のタグに更新する
make update-speech REF=v0.10.1  # 指定したバージョンに更新する
```
