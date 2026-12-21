---
title: emela compiler, the stages of the compiler for build tools
authors: [Alliana]
status: draft
issue:
touches: [cmd, cmd.compiler (new), cmd.test.events (new)]
requires: []
related: [doctor-command, test-reporters]
---

# emela compiler, the stages of the compiler for build tools

## Summary

ビルドツール向けのコマンド `emela compiler` を足す．`check` は検査だけをし，`emit` は出力を書いたところで止まる．どちらも結果を 1 つの JSON で標準出力に書き，C コンパイラ，JS のホスト，wasmtime は起動しない．

```sh
emela compiler check
emela compiler emit --target native --out-dir out
emela compiler emit --tests --filter parse
```

## Motivation

`emela build` と `emela test` は，コンパイルと，その後の `cc` やテストの実行までを 1 回で済ませる．人が使うにはこれでよいが，間に入りたい道具には足りない．Emela で書くビルドパイプライン Cidery が，公式のリリースだけで動くようにしたときに失ったものは次のとおり．

- C コンパイラを選ぶ，間に挟む．`EMELA_CC` で差し替えられるのは 1 つのプログラムだけで，呼び出しは 1 回と決まっている（`[target.native.cc]`）
- C の出力が同じなら `cc` を飛ばす．今はコメントを直しただけでも `cc` からやり直す
- テストを別のホストで動かす．件数，失敗した assert の位置を値で受け取る．`plain` の出力（`[cmd.test.output]`）には，プログラムが書いた文字がそのまま混ざる
- コンパイルエラーのコードと位置を値で受け取る．今は表示用の文を読み解くしかなく，その文は仕様の一部ではない（`[diag]`）
- 読んだファイルが変わったときだけビルドし直す．今は判らないので，Cidery は `src` を全部読み，`Pome.toml` の `[replace]` と C の `#include` を自分で読み取っている

今の回避策は 2 つある．

- `EMELA_CC=true emela build --target native` で，C を書かせて `cc` を空振りさせる．書かれる C のファイル名と内容は仕様にない（`[target.native.output]`）ので，何をどう `cc` に渡すかが判らない
- `emela lsp` で診断を受け取る．出力は書けない

## Proposal

### Meaning

#### 共通

- `emela compiler check [path]` と `emela compiler emit [path]`．`path` の決め方は `emela check` と同じ（`[cmd.build]`）
- JSON のオブジェクト 1 つを標準出力に書く．診断も JSON に入り，標準エラー出力には書かない
- 終了コードは `ok` が true なら 0，false なら 1．プロジェクトが見つからない，`Pome.toml` が壊れている，依存を取得できないときも，同じ形の JSON を返す

| キー | 内容 |
|---|---|
| `api` | 答えの形の版．キーを消すか意味を変えると上がる．キーを足しても上がらない |
| `emela` | `emela --version` の版 |
| `ok` | エラーの診断がない |
| `diagnostics` | 診断の配列．`severity`（`error`，`warning`），`code`（ないときは null），`message`，`location`，`labels`，`notes` |
| `rendered` | ほかのコマンドが標準エラー出力に書く文．色は付けない |
| `project` | `base`，`entry`，`library_only`，`single_file`．プロジェクトが決まらなければ null |
| `inputs` | 答えを左右するファイル `files` とディレクトリ `dirs` |
| `output` | `emit` が書いたもの．`check`，エラーがあるとき，ライブラリだけのプロジェクトでは null |

#### inputs

- `files` は，内容か有無が答えか出力を左右するファイル．`.emel`，`Pome.toml`，`Pome.lock`，出力に写すファイル，`@external` が指すファイルが入る．`[replace]` の先と，依存の Pome のファイルも入る．探して見つからなかったファイル（`Pome.lock` など）も入る
- `dirs` は，中の名前の一覧が左右するディレクトリ．`src` にファイルを足すと，どこからも import していなくても検査されるので，ファイルの一覧だけでは足りない．サブディレクトリは別の要素になる
- 引数，環境変数，コンパイラが同じで，`files` の内容と有無，`dirs` の中の名前が変わらなければ，答えも出力も変わらない．呼ぶ側は，そのときコンパイルを飛ばせる
- エラーのときも返す．直すべきファイルが変わるまで，やり直さずに済む
- コンパイラに同梱のファイルは入らない．`EMELA_LIB_DIR`（`[cmd.lib-dir]`）から読んだものは入る
- ホストの C が `#include` するファイルは入らない．コンパイラは読まず，読むのは C コンパイラなので，そちらに聞く（`-MD`）

`location` は `path`，`start`，`end`．`line` と `column` は 1 から数え，`column` は UTF-8 のバイト数．ファイルやディレクトリ全体を指すときは `start` と `end` が null．

```json
{
  "severity": "error",
  "code": "E2101",
  "message": "cannot find value `nope` in this scope",
  "location": {
    "path": "/work/app/src/main.emel",
    "start": { "line": 2, "column": 3 },
    "end": { "line": 2, "column": 7 }
  },
  "labels": [],
  "notes": []
}
```

#### emit

- `--target`，`--out-dir` とその既定は `emela build` と同じ．`--tests` を付けると `emela test` と同じ
- 書くファイルは，同じ引数の `emela build`（`--tests` なら `emela test`）が外のプログラムを起動する前に書くものと同じ
- `--require-main`: `main` のないエントリを，`emela run` と同じ E2009 にする
- `--tests`: `@test` の関数を動かすプログラムを書く．`--filter <文字列>` で名前を絞る（`[test.command]`）
- `--no-opt`: IR の最適化をしない

| `output` のキー | 内容 |
|---|---|
| `target`，`dir` | ビルド対象と出力先 |
| `entry` | 最初に読まれるファイル．`dir` からの相対パス |
| `files` | 書いたファイルすべて．`dir` からの相対パス |
| `digest` | 書いたファイルのパスと内容のハッシュ．利用者のホストのファイルを使うプログラムでは null |
| `packages` | JS の出力が import するパッケージの名前．`node:` のモジュールは含まない |
| `http_service` | HTTP サービスか（`[lib.http-service]`） |
| `cc` | native だけ．`flags`，`sources`，`libs`，`executable`．ほかの対象では null |
| `tests` | `--tests` だけ．`names`（動く順），`filtered_out`，`event_prefix`．ほかでは null |

native では，`dir` をカレントディレクトリにして `<cc> <flags> -o <executable> <sources> <libs>` を実行すると，`emela build` と同じ実行ファイルになる．`EMELA_CC` と `EMELA_CC_ARGS` は読まない．使うかどうかは呼ぶ側が決める．

```json
"cc": {
  "flags": ["-std=c11", "-O2", "-fno-strict-aliasing", "-pthread", "-I."],
  "sources": ["main.c", "emela_runtime.c", "emela_core/std/console.c"],
  "libs": ["-lm"],
  "executable": "main"
}
```

#### テストの結果

`--tests` で書いたプログラムは，どの対象でも，テストが 1 つ終わるたびに標準出力へ 1 行書く．行は `event_prefix` で始まり，残りが JSON．それ以外の行は，テストが書いた文字．

```text
<event_prefix>{"event":"result","name":"adds","outcome":"ok"}
<event_prefix>{"event":"result","name":"breaks","outcome":"defect","message":"assertion failed: 1 == 2\n  left: 1\n right: 2","location":"src/main.emel:15:15"}
<event_prefix>{"event":"done"}
```

- `outcome` は `[cmd.test.outcome]` の結果の種類
- 失敗があっても，最後まで動けば終了コードは 0．成否は行から決める
- `done` がないまま終わったら，`names` のうち結果のない最初のテストの途中で終わっている（Early exit）

### `spec/` の変更

- `[cmd]`: 導入の一覧に `emela compiler` を足す
- `[cmd.compiler]`（新）: コマンド，答えのキー，`api` の規則
- `[cmd.test.events]`（新）: テストの結果の行

## Diagnostics

- [ ] 新しい診断はない．既存の診断を JSON で返す

## Compatibility

- 答えの形は，`api` を上げればどのリリースでも変えてよい．道具は `api` を見て，読めない版なら止まる
- 新しいコマンドなので，今コンパイルできるプログラムも，今あるコマンドの動きも変わらない
- 今は実装が自由に変えられるもの（C コンパイラのフラグ，テストの結果の行）の受け渡し方が仕様になる．フラグの値と C のファイル名は，今までどおり仕様にしない

## Implementation

- 試作は emela-lang/emela の `experimental/compiler-api`（未 push）．ヘルプに出ない非公開のコマンドで，`api` は 2
- emela-driver: `build` と `test` を，出力を書くまでとその後に分け，同じ処理を `emela compiler` からも使う．答えを作るのは `command/compiler.rs`
- emela-cli: サブコマンド `compiler`
- 試作は `inputs` をまだ返さない．`.emel` だけの `sources` を返すので，直しが要る
- 確かめたこと
  - 3 つの対象すべてで，`emela build` と同じファイルを書く
  - PATH を空にしても動く（外のプログラムを起動しない）
  - native の `--tests` を答えの `cc` のとおりにビルドすると動き，JS と同じ結果の行を書く
- Cidery はこの試作の上で，C コンパイラの差し替え，出力が同じときの `cc` の省略，テストの結果の表示を実装していた（今のリリース版では外してある）

## Alternatives

- 今のコマンドに足す（`emela check --format json`，`emela build --emit-only --format json`）．`emela doctor --format json` の前例に揃い，コマンドも増えない．一方で `run` を除く 3 つのコマンドに，道具だけが使うフラグと，その組み合わせの規則が増える
- 読んだ `.emel` だけを返す（試作の `sources`）．`Pome.toml` やホストのファイルの変更と，ファイルの追加に気づけない
- 答えの形を変えるのを minor release だけにする．使うのは道具だけで，`api` を見れば読めるか判る
- `emela build` が，答えと同じ内容のファイルを出力先に書く．エラーのときは書く先が決まらず，前の結果が残っていると取り違える
- `emela lsp` に出力の要求を足す．1 回のビルドのために，常駐するプロセスとの通信が要る
- Rust の crate として公開する．Emela や JS で書いた道具から使えず，コンパイラの内部の型まで約束することになる

## Prior art

- コンパイラの診断と成果物を，行ごとの JSON で返す: Cargo の `--message-format=json`
- 実行せずに，外のコンパイラに渡すコマンド行をデータで渡す: compilation database（`compile_commands.json`）
- テストの結果を，1 件ずつ機械が読む形で流す: Test Anything Protocol，`go test -json`

## Open questions

- `digest` を残すか．`files` があれば，呼ぶ側でも計算できる
- `cc` のフラグに，プロファイル用のビルド（`[cmd.profile]`）を含めるか．試作の `emit` は `--profile` を取らない
- `--no-opt` を入れるか．`emela build` の仕様には対応するフラグがない
- 下書き build-dry-run（書かず，`cc` も呼ばない `emela build --dry-run`）との関係．対象に依る診断だけが欲しいときは，`emit` で一時ディレクトリに書けば足りる

## Decision
